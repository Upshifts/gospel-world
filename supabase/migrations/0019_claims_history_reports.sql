-- BARAK · Rights Phase 8 · Copyright cases, history and reports
--
-- Every complaint is a numbered case with a history nobody can edit. Anyone may open one. A complaint
-- does not stop a song by itself: a rights admin pauses it while a serious dispute is looked into.

alter table public.copyright_claims drop constraint copyright_claims_claim_type_check;
alter table public.copyright_claims add constraint copyright_claims_claim_type_check check (claim_type in
  ('ownership_dispute', 'unauthorised_upload', 'sample_clearance', 'licence_terminated', 'rights_expired', 'takedown_request', 'other'));
alter table public.copyright_claims
  add column number integer unique check (number > 0),
  add column source text not null default 'barak' check (source in ('public', 'portal', 'barak')),
  add column claimant_role text check (claimant_role in ('owner', 'agent', 'other')),
  add column work_link text check (work_link is null or (work_link ~ '^https?://' and char_length(work_link) <= 300)),
  add column reply_by date;

create or replace function private.number_claim()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(hashtextextended('claims', 0));
  new.number := (select coalesce(max(number), 0) + 1 from public.copyright_claims);
  return new;
end;
$$;
create trigger a_number before insert on public.copyright_claims for each row execute function private.number_claim();

-- How to reach the person. Kept apart so it never enters the permanent history and can be removed.
create table public.claim_contacts (
  claim_id     uuid primary key references public.copyright_claims(id) on delete cascade,
  email        text check (email is null or (email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' and char_length(email) <= 254)),
  phone        text check (phone is null or phone ~ '^\+?[0-9 ()-]{6,24}$'),
  code_hash    text unique check (code_hash ~ '^[a-f0-9]{64}$'),
  sender_hash  text,
  created_at   timestamptz not null default now()
);
create index claim_contacts_sender_idx on public.claim_contacts (sender_hash, created_at);

create table public.claim_events (
  id          bigint generated always as identity primary key,
  claim_id    uuid not null references public.copyright_claims(id) on delete restrict,
  at          timestamptz not null default now(),
  actor       text not null check (actor in ('claimant', 'artist', 'barak')),
  actor_id    uuid,
  kind        text not null check (kind in ('opened', 'message', 'note', 'paused', 'unpaused', 'counter_notice', 'upheld', 'dismissed', 'withdrawn', 'reinstated')),
  body        text check (char_length(body) between 1 and 5000),
  signed      text check (char_length(signed) between 2 and 160),
  visible_to  text not null check (visible_to in ('all', 'claimant', 'artist', 'barak'))
);
create index claim_events_claim_idx on public.claim_events (claim_id, id);
create trigger claim_events_append_only before update or delete on public.claim_events for each row execute function public.forbid_mutation();
create trigger claim_events_keep_all before truncate on public.claim_events execute function private.keep_books();

do $$
declare t text;
begin
  foreach t in array array['claim_contacts', 'claim_events'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant all on public.%I to service_role', t);
    execute format('grant select on public.%I to authenticated', t);
    execute format('create policy rights_admin_read on public.%I for select to authenticated using ((select private.is_rights_admin()))', t);
  end loop;
end
$$;

create or replace function private.claim_event(p_claim uuid, p_actor text, p_kind text, p_body text, p_visible text, p_signed text default null)
returns void language sql security definer set search_path = ''
as $$ insert into public.claim_events (claim_id, actor, actor_id, kind, body, visible_to, signed) values (p_claim, p_actor, auth.uid(), p_kind, nullif(left(btrim(p_body), 5000), ''), p_visible, p_signed); $$;

create or replace function private.claim_songs(p_claim uuid)
returns setof public.songs language sql stable security definer set search_path = ''
as $$
  select s.* from public.copyright_claims c join public.songs s
    on s.recording_id = c.recording_id or s.recording_id in (select rc.recording_id from public.recording_compositions rc where rc.composition_id = c.composition_id)
   where c.id = p_claim;
$$;
create or replace function private.claim_open(p_status text)
returns boolean language sql immutable set search_path = ''
as $$ select p_status in ('open', 'investigating', 'counter_notice'); $$;

-- ---------------------------------------------------------------------------
-- The person who complains (through the claims service only)
-- ---------------------------------------------------------------------------
create or replace function public.claim_file(p jsonb, p_sender text, p_code text)
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_rec uuid; v_id uuid; v_n integer; v_link text := private.text_of(p, 'link', 290);
begin
  if (select count(*) from public.claim_contacts where sender_hash = p_sender and created_at > now() - interval '1 day') >= 5
    or (select count(*) from public.claim_contacts where sender_hash is not null and created_at > now() - interval '1 day') >= 200 then raise exception 'busy'; end if;
  if (p->>'song') !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then raise exception 'song'; end if;
  select recording_id into v_rec from public.songs where id = (p->>'song')::uuid and status = 'published';
  if v_rec is null then raise exception 'song'; end if;
  if (p->>'honest') is distinct from 'true' then raise exception 'honest'; end if;
  if char_length(btrim(coalesce(p->>'text', ''))) < 30 then raise exception 'text'; end if;
  insert into public.copyright_claims (recording_id, claim_type, claimant_name, claimant_role, description, work_link, blocking, source)
    values (v_rec, p->>'type', private.text_of(p, 'name', 200), p->>'role', left(btrim(p->>'text'), 5000), case when v_link ~ '^https?://' then v_link when v_link is not null then 'https://' || v_link end, false, 'public')
    returning id, number into v_id, v_n;
  insert into public.claim_contacts (claim_id, email, phone, code_hash, sender_hash) values (v_id, lower(private.text_of(p, 'email', 254)), private.text_of(p, 'phone', 24), p_code, p_sender);
  if (select email from public.claim_contacts where claim_id = v_id) is null then raise exception 'email'; end if;
  perform private.claim_event(v_id, 'claimant', 'opened', null, 'all');
  return v_n;
end;
$$;

create or replace function public.claim_case(p_code text)
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object('number', c.number, 'status', c.status, 'type', c.claim_type, 'paused', c.blocking and private.claim_open(c.status), 'text', c.description, 'reply_by', c.reply_by, 'at', c.created_at,
    'song', (select jsonb_build_object('title', s.title, 'artist', a.stage_name) from private.claim_songs(c.id) s join public.artists a on a.id = s.primary_artist_id limit 1),
    'events', (select jsonb_agg(jsonb_build_object('at', e.at, 'actor', e.actor, 'kind', e.kind, 'body', e.body, 'signed', e.signed) order by e.id) from public.claim_events e where e.claim_id = c.id and (e.visible_to in ('all', 'claimant') or e.actor = 'claimant')))
  from public.claim_contacts k join public.copyright_claims c on c.id = k.claim_id where k.code_hash = p_code;
$$;

create or replace function public.claim_say(p_code text, p_text text, p_withdraw boolean)
returns void language plpgsql security definer set search_path = ''
as $$
declare c public.copyright_claims;
begin
  select x.* into c from public.claim_contacts k join public.copyright_claims x on x.id = k.claim_id where k.code_hash = p_code for update of x;
  if c.id is null then raise exception 'link'; end if;
  if not private.claim_open(c.status) then raise exception 'closed'; end if;
  if (select count(*) from public.claim_events where claim_id = c.id and actor = 'claimant' and at > now() - interval '1 day') >= 20 then raise exception 'busy'; end if;
  if p_withdraw then
    update public.copyright_claims set status = 'withdrawn', blocking = false, resolution = 'Withdrawn by the person who opened it', resolved_at = now(), resolved_by = coalesce(c.created_by, c.id) where id = c.id;
    perform private.claim_event(c.id, 'claimant', 'withdrawn', p_text, 'all');
  else
    if char_length(btrim(coalesce(p_text, ''))) < 2 then raise exception 'text'; end if;
    perform private.claim_event(c.id, 'claimant', 'message', p_text, 'barak');
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Artists and labels
-- ---------------------------------------------------------------------------
create or replace function private.claim_side(p_claim uuid)
returns text language sql stable security definer set search_path = ''
as $$
  select case when auth.uid() is null then null when exists (select 1 from public.copyright_claims where id = p_claim and created_by = auth.uid() and source = 'portal') then 'claimant'
    when exists (select 1 from private.claim_songs(p_claim) s where private.owns_song(s.id)) then 'artist' end;
$$;

create or replace function public.portal_report(p_song uuid, p_type text, p_text text)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_rec uuid; v_name text; v_id uuid;
begin
  if not private.is_portal_user() then raise exception 'artist account needed'; end if;
  select recording_id into v_rec from public.songs where id = p_song and (status = 'published' or private.owns_song(id));
  if v_rec is null then raise exception 'song not found'; end if;
  if (select count(*) from public.copyright_claims where created_by = auth.uid() and created_at > now() - interval '1 day') >= 10 then raise exception 'too many reports today'; end if;
  select coalesce(display_name, 'Artist') into v_name from public.profiles where id = auth.uid();
  insert into public.copyright_claims (recording_id, claim_type, claimant_name, description, blocking, created_by, source)
    values (v_rec, p_type, v_name, left(btrim(p_text), 5000), false, auth.uid(), 'portal') returning id into v_id;
  perform private.claim_event(v_id, 'claimant', 'opened', null, 'all');
end;
$$;

create or replace function public.portal_claims()
returns jsonb language sql stable security definer set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'number', c.number, 'side', x.side, 'type', c.claim_type, 'status', c.status, 'paused', c.blocking and private.claim_open(c.status), 'who', c.claimant_name, 'text', c.description, 'reply_by', c.reply_by, 'at', c.created_at,
      'song', (select s.title from private.claim_songs(c.id) s order by private.owns_song(s.id) desc limit 1), 'songs', (select jsonb_agg(s.id) from private.claim_songs(c.id) s),
      'events', (select jsonb_agg(jsonb_build_object('at', e.at, 'actor', e.actor, 'kind', e.kind, 'body', e.body, 'signed', e.signed) order by e.id) from public.claim_events e where e.claim_id = c.id and (e.visible_to in ('all', x.side) or e.actor_id = auth.uid()))) order by c.number desc), '[]')
    from public.copyright_claims c cross join lateral (select private.claim_side(c.id) side) x where auth.uid() is not null and private.is_portal_user() and x.side is not null;
$$;

create or replace function public.portal_claim_say(p_claim uuid, p_text text, p_counter boolean default false, p_name text default null, p_honest boolean default false)
returns void language plpgsql security definer set search_path = ''
as $$
declare c public.copyright_claims; v_side text := private.claim_side(p_claim);
begin
  select * into c from public.copyright_claims where id = p_claim for update;
  if v_side is null or not private.is_portal_user() then raise exception 'not found'; end if;
  if (select count(*) from public.claim_events where claim_id = p_claim and actor_id = auth.uid() and at > now() - interval '1 day') >= 20 then raise exception 'busy'; end if;
  if p_counter then
    -- A song that was taken down can be contested too.
    if v_side <> 'artist' or c.status not in ('open', 'investigating', 'upheld') then raise exception 'closed'; end if;
    if not p_honest then raise exception 'honest'; end if;
    if char_length(btrim(coalesce(p_name, ''))) < 2 or char_length(btrim(coalesce(p_text, ''))) < 30 then raise exception 'text'; end if;
    update public.copyright_claims set status = 'counter_notice', blocking = blocking or c.status = 'upheld' where id = p_claim;
    perform private.claim_event(p_claim, 'artist', 'counter_notice', p_text, 'all', left(btrim(p_name), 160));
  else
    if not private.claim_open(c.status) then raise exception 'closed'; end if;
    if char_length(btrim(coalesce(p_text, ''))) < 2 then raise exception 'text'; end if;
    perform private.claim_event(p_claim, v_side, 'message', p_text, 'barak');
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Rights admins
-- ---------------------------------------------------------------------------
create or replace function public.admin_settle_claim(p_claim uuid, p_action text, p_note text)
returns void language plpgsql security definer set search_path = ''
as $$
declare c public.copyright_claims; v_note text := left(btrim(coalesce(p_note, '')), 2000); s record; v_case text;
begin
  if not private.is_rights_admin() or auth.uid() is null then raise exception 'rights admins only'; end if;
  select * into c from public.copyright_claims where id = p_claim for update;
  if c.id is null then raise exception 'claim not found'; end if;
  v_case := 'copyright case ' || c.number;
  if p_action not in ('pause', 'unpause', 'uphold', 'dismiss', 'reinstate') then raise exception 'unknown action'; end if;
  if p_action = 'reinstate' then
    if c.status not in ('upheld', 'counter_notice') then raise exception 'closed'; end if;
  elsif not private.claim_open(c.status) then raise exception 'closed'; end if;
  if p_action in ('unpause', 'dismiss', 'reinstate') and char_length(v_note) < 5 then raise exception 'say why'; end if;
  if p_action = 'pause' then
    update public.copyright_claims set blocking = true, status = case when status = 'open' then 'investigating' else status end where id = p_claim;
    perform private.claim_event(p_claim, 'barak', 'paused', v_note, 'all');
  elsif p_action = 'unpause' then
    update public.copyright_claims set blocking = false where id = p_claim;
    perform private.claim_event(p_claim, 'barak', 'unpaused', v_note, 'all');
  elsif p_action = 'uphold' then
    update public.copyright_claims set blocking = true, status = 'upheld', resolution = nullif(v_note, ''), resolved_by = auth.uid(), resolved_at = now(), reply_by = null where id = p_claim;
    for s in select id from private.claim_songs(p_claim) where status = 'published' loop
      update public.songs set status = 'taken_down' where id = s.id;
      insert into public.takedown_actions (song_id, action, reason, actioned_by) values (s.id, 'takedown', v_case, auth.uid());
    end loop;
    perform private.claim_event(p_claim, 'barak', 'upheld', v_note, 'all');
  else
    update public.copyright_claims set blocking = false, status = 'dismissed', resolution = v_note, resolved_by = auth.uid(), resolved_at = now(), reply_by = null where id = p_claim;
    -- Songs this case took down come back, but only if every permission still holds.
    for s in select x.id from private.claim_songs(p_claim) x where x.status = 'taken_down'
        and (select t.reason from public.takedown_actions t where t.song_id = x.id order by t.created_at desc, t.id limit 1) = v_case loop
      if private.cleared_somewhere(s.id) then
        update public.songs set status = 'published' where id = s.id;
        insert into public.takedown_actions (song_id, action, reason, actioned_by) values (s.id, 'reinstate', v_case, auth.uid());
      end if;
    end loop;
    perform private.claim_event(p_claim, 'barak', case when p_action = 'reinstate' then 'reinstated' else 'dismissed' end, v_note, 'all');
  end if;
end;
$$;

create or replace function public.admin_claim_say(p_claim uuid, p_to text, p_text text, p_reply_by date default null)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  perform private.royalty_admin();
  if p_to not in ('claimant', 'artist', 'all', 'barak') or char_length(btrim(coalesce(p_text, ''))) < 2 then raise exception 'text'; end if;
  if p_reply_by < (now() at time zone 'UTC')::date then raise exception 'check the date'; end if;
  if not exists (select 1 from public.copyright_claims where id = p_claim) then raise exception 'claim not found'; end if;
  if p_to <> 'barak' and p_reply_by is not null then update public.copyright_claims set reply_by = p_reply_by where id = p_claim; end if;
  perform private.claim_event(p_claim, 'barak', case when p_to = 'barak' then 'note' else 'message' end, p_text, p_to);
end;
$$;

-- For a letter, an email or something Barak found itself.
create or replace function public.admin_claim_open(p jsonb)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_me uuid := private.royalty_admin(); v_rec uuid; v_id uuid; v_pause boolean := coalesce((p->>'pause')::boolean, false);
begin
  select recording_id into v_rec from public.songs where id = (p->>'song')::uuid;
  if v_rec is null then raise exception 'song'; end if;
  insert into public.copyright_claims (recording_id, claim_type, claimant_name, description, blocking, status, created_by, source)
    values (v_rec, p->>'type', private.text_of(p, 'name', 200), left(btrim(p->>'text'), 5000), v_pause, case when v_pause then 'investigating' else 'open' end, v_me, 'barak') returning id into v_id;
  insert into public.claim_contacts (claim_id, email, phone) values (v_id, lower(private.text_of(p, 'email', 254)), private.text_of(p, 'phone', 24));
  perform private.claim_event(v_id, 'barak', 'opened', null, 'all');
  if v_pause then perform private.claim_event(v_id, 'barak', 'paused', null, 'all'); end if;
  return v_id;
end;
$$;

create or replace function public.admin_claims()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
  perform private.royalty_admin();
  return coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'number', c.number, 'type', c.claim_type, 'status', c.status, 'paused', c.blocking and private.claim_open(c.status), 'who', c.claimant_name, 'at', c.created_at, 'reply_by', c.reply_by, 'resolved_at', c.resolved_at,
      'song', (select s.title from private.claim_songs(c.id) s limit 1),
      -- The last word came from outside, so it is Barak's turn.
      'waiting', private.claim_open(c.status) and coalesce((select e.actor <> 'barak' from public.claim_events e where e.claim_id = c.id and e.kind <> 'note' order by e.id desc limit 1), true)) order by private.claim_open(c.status) desc, c.number desc)
    from public.copyright_claims c), '[]');
end;
$$;

create or replace function public.admin_claim(p_id uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
  perform private.royalty_admin();
  return (select to_jsonb(c) || jsonb_build_object('email', k.email, 'phone', k.phone, 'open', private.claim_open(c.status),
      'songs', (select jsonb_agg(jsonb_build_object('id', s.id, 'title', s.title, 'artist', a.stage_name, 'status', s.status, 'has_account', a.owner_profile_id is not null or a.manager_profile_id is not null)) from private.claim_songs(c.id) s join public.artists a on a.id = s.primary_artist_id),
      'rights', (select jsonb_agg(distinct jsonb_build_object('id', l.id, 'reference', l.reference, 'who', h.legal_name, 'type', l.agreement_type, 'status', l.status, 'ends', l.ends_on)) from public.track_rights tr join public.licence_agreements l on l.id = tr.agreement_id join public.rights_holders h on h.id = l.licensor_id
        where tr.recording_id in (select recording_id from private.claim_songs(c.id)) or tr.composition_id in (select rc.composition_id from public.recording_compositions rc where rc.recording_id in (select recording_id from private.claim_songs(c.id)))),
      'others', (select jsonb_agg(jsonb_build_object('id', o.id, 'number', o.number, 'status', o.status)) from public.copyright_claims o where o.id <> c.id and o.recording_id = c.recording_id),
      'events', (select jsonb_agg(jsonb_build_object('at', e.at, 'actor', e.actor, 'by', (select p.display_name from public.profiles p where p.id = e.actor_id), 'kind', e.kind, 'body', e.body, 'signed', e.signed, 'to', e.visible_to) order by e.id) from public.claim_events e where e.claim_id = c.id))
    from public.copyright_claims c left join public.claim_contacts k on k.claim_id = c.id where c.id = p_id);
end;
$$;

-- A contract that ends early. From that day its songs stop wherever nothing else covers them.
create or replace function public.admin_end_agreement(p_agreement uuid, p_day date, p_why text)
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_me uuid := private.royalty_admin(); a public.licence_agreements; v_today date := (now() at time zone 'UTC')::date; n integer;
begin
  if char_length(btrim(coalesce(p_why, ''))) < 5 then raise exception 'say why'; end if;
  select * into a from public.licence_agreements where id = p_agreement for update;
  if a.id is null or a.status <> 'verified' then raise exception 'not active'; end if;
  if p_day is null or p_day < v_today or p_day < a.starts_on or p_day > coalesce(a.ends_on, 'infinity'::date) then raise exception 'check the date'; end if;
  select count(*) into n from public.songs where status = 'published';
  -- The last day is still covered; the nightly sweep and every play check the date.
  update public.licence_agreements set ends_on = p_day, notes = concat_ws(E'\n', notes, 'Ended early (' || p_day || '): ' || btrim(p_why)) where id = a.id;
  if p_day = v_today then update public.licence_agreements set status = 'terminated' where id = a.id; end if;
  perform private.royalty_log('agreement.ended', 'licence_agreements', a.id, jsonb_build_object('day', p_day, 'why', btrim(p_why)));
  return n - (select count(*) from public.songs where status = 'published');
end;
$$;

-- ---------------------------------------------------------------------------
-- History: who did what
-- ---------------------------------------------------------------------------
create or replace function public.admin_history(p_area text default 'all', p_search text default null, p_before bigint default null)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_find text := nullif(btrim(p_search), '');
begin
  perform private.royalty_admin();
  return coalesce((select jsonb_agg(x.o order by x.id desc) from (
    select l.id, jsonb_build_object('id', l.id, 'at', l.created_at, 'who', coalesce(p.display_name, case when l.actor_id is null then 'Barak (automatic)' else 'Removed account' end), 'action', l.action, 'entity', l.entity,
        'label', coalesce(v.r->>'title', v.r->>'reference', v.r->>'legal_name', v.r->>'name', v.r->>'number', v.r->>'summary', (select s.title from public.songs s where s.id = l.entity_id)),
        'changes', case when l.before is not null and l.after is not null then (select jsonb_object_agg(k, jsonb_build_array(l.before->k, l.after->k)) from jsonb_object_keys(l.after) k where l.before->k is distinct from l.after->k and k <> 'updated_at')
          else (select jsonb_object_agg(e.key, e.value) from jsonb_each(coalesce(l.after, l.before)) e where jsonb_typeof(e.value) <> 'null' and e.key not in ('id', 'created_at', 'updated_at', 'checks')) end) o
      from public.admin_audit_log l left join public.profiles p on p.id = l.actor_id cross join lateral (select coalesce(l.after, l.before) r) v
     where (p_before is null or l.id < p_before)
       and case p_area when 'songs' then l.action ~ '^(song|audio|submission|recordings|compositions|recording_compositions|contributors)' when 'rights' then l.action ~ '^(ownership|licence|track_rights|rights_|offline_|agreement|distributors)'
             when 'cases' then l.action ~ '^copyright' when 'money' then l.action ~ '^(royalty|fund)' when 'accounts' then l.action ~ '^(portal|role|account|listener|artist|label)' else true end
       and (v_find is null or l.action ilike '%' || v_find || '%' or p.display_name ilike '%' || v_find || '%' or v.r::text ilike '%' || v_find || '%')
     order by l.id desc limit 50) x), '[]');
end;
$$;

-- ---------------------------------------------------------------------------
-- Reports
-- ---------------------------------------------------------------------------
create or replace function public.admin_reports(p_year integer)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare a timestamptz := make_timestamptz(p_year, 1, 1, 0, 0, 0, 'UTC'); b timestamptz := make_timestamptz(p_year + 1, 1, 1, 0, 0, 0, 'UTC'); v_today date := (now() at time zone 'UTC')::date; v_places jsonb; v_rest char(2);
begin
  perform private.royalty_admin();
  -- Countries that no contract names all behave alike, so one of them stands for the rest.
  select iso_alpha2 into v_rest from public.countries where iso_alpha2 not in (select country_code from public.licence_territories) order by 1 limit 1;
  with c as (select distinct country_code code from public.licence_territories union select v_rest where v_rest is not null)
  select jsonb_agg(jsonb_build_object('country', nullif(c.code, v_rest), 'songs', n.k, 'offline', n.o) order by (c.code = v_rest), n.k desc, c.code) into v_places
    from c cross join lateral (select count(*) filter (where public.evaluate_track(s.id, c.code, 'stream')->>'decision' = 'APPROVED') k, count(*) filter (where public.evaluate_track(s.id, c.code, 'offline')->>'decision' = 'APPROVED') o
      from public.songs s where s.status = 'published') n;
  return jsonb_build_object('year', p_year, 'places', coalesce(v_places, '[]'),
    'songs', (select jsonb_build_object('total', count(*), 'live', count(*) filter (where s.status = 'published'), 'taken_down', count(*) filter (where s.status = 'taken_down'), 'withdrawn', count(*) filter (where s.status = 'withdrawn'),
        'disputed', count(*) filter (where s.status = 'published' and d.x = 'DISPUTED'), 'cleared', count(*) filter (where s.status = 'published' and d.x <> 'DISPUTED' and private.cleared_somewhere(s.id)),
        'pending', (select count(*) from public.submissions where status in ('submitted', 'in_review')), 'unfinished', (select count(*) from public.submissions where status in ('draft', 'changes_requested')))
      from public.songs s cross join lateral (select case when s.status = 'published' then public.evaluate_track(s.id, null, 'stream')->>'decision' end x) d),
    'agreements', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'reference', l.reference, 'who', h.legal_name, 'type', l.agreement_type, 'status', l.status, 'starts', l.starts_on, 'ends', l.ends_on, 'worldwide', l.worldwide,
        'places', (select count(*) from public.licence_territories t where t.agreement_id = l.id and t.allowed), 'songs', (select count(distinct s.id) from public.track_rights tr left join public.recording_compositions rc on rc.composition_id = tr.composition_id join public.songs s on s.recording_id in (tr.recording_id, rc.recording_id) where tr.agreement_id = l.id and s.status = 'published'),
        'soon', l.status = 'verified' and l.ends_on is not null and l.ends_on <= v_today + 90) order by (l.status = 'verified') desc, l.ends_on nulls last, l.reference) from public.licence_agreements l join public.rights_holders h on h.id = l.licensor_id where l.status in ('verified', 'expired', 'terminated')), '[]'),
    'cases', (select jsonb_build_object('open', count(*) filter (where private.claim_open(status)), 'paused', count(*) filter (where private.claim_open(status) and blocking), 'opened', count(*) filter (where created_at >= a and created_at < b),
        'upheld', count(*) filter (where status = 'upheld' and resolved_at >= a and resolved_at < b), 'dismissed', count(*) filter (where status = 'dismissed' and resolved_at >= a and resolved_at < b), 'withdrawn', count(*) filter (where status = 'withdrawn' and resolved_at >= a and resolved_at < b),
        'days', round(avg(extract(epoch from resolved_at - created_at) / 86400) filter (where resolved_at >= a and resolved_at < b), 1)) from public.copyright_claims),
    'plays', coalesce((select jsonb_agg(to_jsonb(x) order by x.month) from (select to_char(e.t at time zone 'UTC', 'YYYY-MM') "month", count(*) filter (where e.ok and not e.off) "online", count(*) filter (where e.ok and e.off) "offline", count(*) filter (where not e.ok) refused
      from (select started_at t, qualified ok, false off from public.stream_events union all select started_at, valid, true from public.offline_plays) e where e.t >= a and e.t < b group by 1) x), '[]'),
    'play_places', coalesce((select jsonb_agg(to_jsonb(x)) from (select e.c country, count(*) plays from (select country_code c, started_at t from public.stream_events where qualified union all select country_code, started_at from public.offline_plays where valid) e where e.t >= a and e.t < b group by 1 order by 2 desc, 1 limit 30) x), '[]'),
    'top', coalesce((select jsonb_agg(to_jsonb(x)) from (select s.title song, ar.stage_name artist, count(*) plays from (select song_id, started_at t from public.stream_events where qualified union all select song_id, started_at from public.offline_plays where valid) e
      join public.songs s on s.id = e.song_id join public.artists ar on ar.id = s.primary_artist_id where e.t >= a and e.t < b group by s.id, 1, 2 order by 3 desc, 1 limit 30) x), '[]'),
    'owed', coalesce((select jsonb_agg(to_jsonb(x)) from (select to_char(month, 'YYYY-MM') "month", currency, sum(amount) amount from public.royalty_line_items where month >= a::date and month < b::date group by 1, 2 order by 1, 2) x), '[]'),
    'earners', coalesce((select jsonb_agg(to_jsonb(x)) from (select h.legal_name who, h.kind, l.currency, sum(l.amount) earned, coalesce((select sum(y.gross) from public.royalty_payments y where y.rights_holder_id = h.id and y.paid_on >= a::date and y.paid_on < b::date), 0) paid
      from public.royalty_line_items l join public.rights_holders h on h.id = l.rights_holder_id where l.month >= a::date and l.month < b::date group by h.id, 1, 2, 3 order by 4 desc) x), '[]'),
    'funds', public.admin_funds(p_year) - 'donations' - 'expenses' - 'moves' - 'purposes' - 'guarantees');
end;
$$;

revoke all on all functions in schema private from public, anon;
do $$
declare f text;
begin
  for f in select p.oid::regprocedure::text from pg_proc p where p.pronamespace = 'public'::regnamespace
    and p.proname in ('claim_file', 'claim_case', 'claim_say', 'portal_report', 'portal_claims', 'portal_claim_say', 'admin_settle_claim', 'admin_claim_say', 'admin_claim_open', 'admin_claims', 'admin_claim', 'admin_end_agreement', 'admin_history', 'admin_reports') loop
    execute 'revoke all on function ' || f || ' from public, anon, authenticated';
    execute 'grant execute on function ' || f || ' to service_role' || case when f ~ '^claim_' then '' else ', authenticated' end;
  end loop;
end
$$;
