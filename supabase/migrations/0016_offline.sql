-- BARAK · Rights Phase 5 · Offline listening
--
-- A song may be kept on a phone only under an offline permission, by a signed-in
-- listener, on a limited number of phones, for a limited time, and only while the
-- phone keeps checking in. Keeping a song is never a play. A play made offline
-- counts only if it arrives as a believable event under a licence that covered it.

create table public.offline_settings (
  only_row            boolean primary key default true check (only_row),
  expires_after_days  integer not null default 30 check (expires_after_days between 1 and 365),
  recheck_every_days  integer not null default 7 check (recheck_every_days between 1 and 30),
  max_devices         integer not null default 2 check (max_devices between 1 and 10),
  max_phones          integer not null default 3 check (max_phones between 1 and 20),
  max_songs           integer not null default 500 check (max_songs between 1 and 5000),
  updated_at          timestamptz not null default now()
);
insert into public.offline_settings default values;

create table public.listener_devices (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references auth.users(id) on delete cascade,
  name         text not null check (char_length(name) between 1 and 80),
  secret_hash  text not null unique check (secret_hash ~ '^[a-f0-9]{64}$'),
  created_at   timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  revoked_at   timestamptz
);
create index listener_devices_user_idx on public.listener_devices (user_id) where revoked_at is null;

alter table public.downloads
  add column device_id uuid not null references public.listener_devices(id) on delete cascade,
  add column recheck_by timestamptz not null,
  add column country_code char(2) references public.countries(iso_alpha2),
  add column fee_applies boolean not null default false,
  add column revoked_reason text;
create unique index downloads_one_per_phone on public.downloads (device_id, song_id) where revoked_at is null;
create index downloads_song_idx on public.downloads (song_id);
revoke all on public.downloads from anon, authenticated;

create table public.offline_plays (
  id            uuid primary key,
  download_id   uuid references public.downloads(id) on delete set null,
  device_id     uuid references public.listener_devices(id) on delete set null,
  song_id       uuid not null references public.songs(id) on delete cascade,
  country_code  char(2) references public.countries(iso_alpha2),
  started_at    timestamptz not null,
  listened_ms   integer not null check (listened_ms >= 0),
  valid         boolean not null,
  reason        text,
  received_at   timestamptz not null default now()
);
create index offline_plays_song_idx on public.offline_plays (song_id, started_at) where valid;
create index offline_plays_device_idx on public.offline_plays (device_id, started_at);
create index offline_plays_download_idx on public.offline_plays (download_id);

-- Slows down password guessing and mass sign-ups. Holds no addresses, only hashes.
create table public.account_attempts (
  id          bigint generated always as identity primary key,
  key_hash    text not null,
  kind        text not null check (kind in ('signup', 'login')),
  created_at  timestamptz not null default now()
);
create index account_attempts_idx on public.account_attempts (key_hash, kind, created_at);

do $$
declare t text;
begin
  foreach t in array array['offline_settings', 'listener_devices', 'offline_plays', 'account_attempts'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant all on public.%I to service_role', t);
  end loop;
end
$$;
grant select, update on public.offline_settings to authenticated;
grant select on public.offline_plays to authenticated;
create policy rights_admin_all on public.offline_settings for all to authenticated using ((select private.is_rights_admin())) with check ((select private.is_rights_admin()));
create policy rights_admin_read on public.offline_plays for select to authenticated using ((select private.is_rights_admin()));

-- ---------------------------------------------------------------------------
-- The decision, and the strictest rules among all the permissions it rests on
-- ---------------------------------------------------------------------------
create or replace function private.offline_rules(p_song uuid, p_country char(2))
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_decision text; v_rec uuid; r record; d public.offline_settings;
begin
  if not exists (select 1 from public.songs where id = p_song and status = 'published') then return jsonb_build_object('decision', 'REJECTED'); end if;
  v_decision := public.evaluate_track(p_song, p_country, 'offline')->>'decision';
  if v_decision <> 'APPROVED' then return jsonb_build_object('decision', v_decision); end if;
  select recording_id into v_rec from public.songs where id = p_song;
  select * into d from public.offline_settings;
  select min(coalesce(o.expires_after_days, d.expires_after_days)) days, min(coalesce(o.recheck_every_days, d.recheck_every_days)) recheck,
         min(coalesce(o.max_devices, d.max_devices)) devices, bool_or(coalesce(o.separate_fee, false)) fee, min(a.ends_on) ends_on
    into r
    from public.track_rights tr join public.licence_agreements a on a.id = tr.agreement_id
    left join public.offline_download_permissions o on o.track_right_id = tr.id
   where tr.status = 'verified' and a.status = 'verified' and tr.offline_download
     and (tr.recording_id = v_rec or tr.composition_id in (select composition_id from public.recording_compositions where recording_id = v_rec));
  return jsonb_build_object('decision', 'APPROVED', 'devices', r.devices, 'fee', r.fee,
    'expires', least(now() + make_interval(days => r.days), (r.ends_on + 1)::timestamp at time zone 'UTC'),
    'recheck', least(now() + make_interval(days => r.recheck), now() + make_interval(days => r.days), (r.ends_on + 1)::timestamp at time zone 'UTC'));
end;
$$;

create or replace function private.stop_download(p_id uuid, p_reason text)
returns void language sql security definer set search_path = ''
as $$ update public.downloads set revoked_at = now(), revoked_reason = p_reason where id = p_id and revoked_at is null; $$;

create or replace function public.offline_issue(p_device uuid, p_song uuid, p_country char(2))
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_user uuid; r jsonb; v_id uuid; m public.song_media; n integer;
begin
  select user_id into v_user from public.listener_devices where id = p_device and revoked_at is null;
  if v_user is null then return jsonb_build_object('error', 'signin'); end if;
  perform pg_advisory_xact_lock(hashtextextended('offline' || v_user::text, 0));
  r := private.offline_rules(p_song, p_country);
  if r->>'decision' <> 'APPROVED' then return jsonb_build_object('error', case when r->>'decision' = 'RESTRICTED_BY_TERRITORY' then 'territory' else 'not_allowed' end); end if;
  select count(distinct device_id) into n from public.downloads where user_id = v_user and song_id = p_song and device_id <> p_device and revoked_at is null and licence_expires_at > now();
  if n >= (r->>'devices')::int then return jsonb_build_object('error', 'phones'); end if;
  select count(*) into n from public.downloads where device_id = p_device and song_id <> p_song and revoked_at is null and licence_expires_at > now();
  if n >= (select max_songs from public.offline_settings) then return jsonb_build_object('error', 'full'); end if;
  select * into m from public.song_media where song_id = p_song;
  if m.audio_published_key is null then return jsonb_build_object('error', 'not_allowed'); end if;
  select id into v_id from public.downloads where device_id = p_device and song_id = p_song and revoked_at is null;
  if v_id is null then
    insert into public.downloads (user_id, song_id, device_id, licence_expires_at, recheck_by, last_verified_at, country_code, fee_applies)
      values (v_user, p_song, p_device, (r->>'expires')::timestamptz, (r->>'recheck')::timestamptz, now(), (select iso_alpha2 from public.countries where iso_alpha2 = p_country), (r->>'fee')::boolean) returning id into v_id;
  else update public.downloads set licence_expires_at = (r->>'expires')::timestamptz, recheck_by = (r->>'recheck')::timestamptz, last_verified_at = now() where id = v_id; end if;
  return jsonb_build_object('licence', v_id, 'expires', r->'expires', 'recheck', r->'recheck',
    'size', (m.variants->0->>'size_bytes')::bigint, 'sha256', m.variants->0->>'sha256');
end;
$$;

-- The phone says which songs it holds. The answer renews, pauses or withdraws each one.
create or replace function public.offline_check(p_device uuid, p_country char(2), p_songs uuid[])
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare d record; r jsonb; out_ jsonb := '[]';
begin
  if not exists (select 1 from public.listener_devices where id = p_device and revoked_at is null) then return jsonb_build_object('error', 'signin'); end if;
  update public.listener_devices set last_seen_at = now() where id = p_device;
  for d in select * from public.downloads where device_id = p_device and revoked_at is null loop
    if not d.song_id = any (p_songs) then perform private.stop_download(d.id, 'removed'); continue; end if;
    r := private.offline_rules(d.song_id, p_country);
    if r->>'decision' = 'APPROVED' then
      update public.downloads set licence_expires_at = (r->>'expires')::timestamptz, recheck_by = (r->>'recheck')::timestamptz, last_verified_at = now(),
        country_code = (select iso_alpha2 from public.countries where iso_alpha2 = p_country) where id = d.id;
      out_ := out_ || jsonb_build_object('song', d.song_id, 'state', 'keep', 'expires', r->'expires', 'recheck', r->'recheck');
    elsif r->>'decision' in ('RESTRICTED_BY_TERRITORY', 'DISPUTED') then
      out_ := out_ || jsonb_build_object('song', d.song_id, 'state', 'pause'); -- travelling, or being checked: it can come back
    else
      perform private.stop_download(d.id, lower(r->>'decision'));
      out_ := out_ || jsonb_build_object('song', d.song_id, 'state', 'remove');
    end if;
  end loop;
  -- Anything the phone holds without a licence has to go.
  select out_ || coalesce(jsonb_agg(jsonb_build_object('song', s, 'state', 'remove')), '[]') into out_
    from unnest(p_songs) s where not exists (select 1 from jsonb_array_elements(out_) o where (o->>'song')::uuid = s);
  return jsonb_build_object('songs', out_, 'now', now());
end;
$$;

-- Listening that happened without internet. Everything is kept; only what holds up is valid.
create or replace function public.offline_record(p_device uuid, p_events jsonb)
returns integer language plpgsql security definer set search_path = ''
as $$
declare e jsonb; d public.downloads; v_at timestamptz; v_ms integer; v_len integer; why text; n integer := 0;
begin
  if not exists (select 1 from public.listener_devices where id = p_device) or jsonb_typeof(p_events) <> 'array' then return 0; end if;
  perform pg_advisory_xact_lock(hashtextextended('plays' || p_device::text, 0));
  for e in select x from jsonb_array_elements(p_events) x order by x->>'started' limit 500 loop
    if (e->>'id') !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' or (e->>'song') !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
       or (e->>'started') !~ '^[0-9]{12,14}$' or (e->>'ms') !~ '^[0-9]{1,9}$' then continue; end if;
    if exists (select 1 from public.offline_plays where id = (e->>'id')::uuid) or not exists (select 1 from public.songs where id = (e->>'song')::uuid) then continue; end if;
    v_at := to_timestamp((e->>'started')::bigint / 1000.0); v_ms := (e->>'ms')::int; why := null;
    select * into d from public.downloads where device_id = p_device and song_id = (e->>'song')::uuid and licence_issued_at <= v_at + interval '2 minutes' order by licence_issued_at desc limit 1;
    select duration_ms into v_len from public.songs where id = (e->>'song')::uuid;
    if d.id is null then why := 'no licence';
    elsif v_at > d.licence_expires_at or v_at > d.recheck_by or (d.revoked_at is not null and v_at > d.revoked_at) then why := 'licence had ended';
    elsif v_at + make_interval(secs => v_ms / 1000.0) > now() + interval '5 minutes' then why := 'in the future';
    elsif v_ms < 30000 then why := 'too short';
    elsif v_ms > coalesce(v_len, 0) + 15000 then why := 'longer than the song';
    elsif exists (select 1 from public.offline_plays o where o.device_id = p_device and o.valid
                  and o.started_at < v_at + make_interval(secs => v_ms / 1000.0 - 5) and o.started_at + make_interval(secs => o.listened_ms / 1000.0 - 5) > v_at) then why := 'overlaps another play';
    end if;
    insert into public.offline_plays (id, download_id, device_id, song_id, country_code, started_at, listened_ms, valid, reason)
      values ((e->>'id')::uuid, d.id, p_device, (e->>'song')::uuid, d.country_code, v_at, v_ms, why is null, why);
    n := n + 1;
  end loop;
  return n;
end;
$$;

create or replace function public.offline_attempt(p_key text, p_kind text, p_max integer)
returns boolean language plpgsql security definer set search_path = ''
as $$
begin
  delete from public.account_attempts where created_at < now() - interval '2 days';
  if (select count(*) from public.account_attempts where key_hash = p_key and kind = p_kind and created_at > now() - case p_kind when 'login' then interval '15 minutes' else interval '1 day' end) >= p_max then return false; end if;
  insert into public.account_attempts (key_hash, kind) values (p_key, p_kind);
  return true;
end;
$$;

create or replace function public.offline_add_phone(p_user uuid, p_name text, p_hash text)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_id uuid;
begin
  perform pg_advisory_xact_lock(hashtextextended('offline' || p_user::text, 0));
  -- The phone unused for longest makes room for a new one, and its songs stop at its next check.
  update public.downloads set revoked_at = now(), revoked_reason = 'phone replaced' where revoked_at is null and device_id in (
    select id from public.listener_devices where user_id = p_user and revoked_at is null order by last_seen_at desc offset (select max_phones - 1 from public.offline_settings));
  update public.listener_devices set revoked_at = now() where id in (
    select id from public.listener_devices where user_id = p_user and revoked_at is null order by last_seen_at desc offset (select max_phones - 1 from public.offline_settings));
  insert into public.listener_devices (user_id, name, secret_hash) values (p_user, coalesce(nullif(left(btrim(p_name), 80), ''), 'Phone'), p_hash) returning id into v_id;
  return v_id;
end;
$$;

create or replace function public.offline_drop_phone(p_user uuid, p_device uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  update public.downloads set revoked_at = now(), revoked_reason = 'phone removed' where user_id = p_user and (p_device is null or device_id = p_device) and revoked_at is null;
  update public.listener_devices set revoked_at = now() where user_id = p_user and (p_device is null or id = p_device) and revoked_at is null;
end;
$$;

-- Shown in the catalogue, so the app offers "keep offline" only where an owner has allowed it.
create or replace function public.keepable(s public.songs)
returns boolean language sql stable security definer set search_path = ''
as $$ select coalesce(public.evaluate_track(s.id, null, 'offline')->>'decision' in ('APPROVED', 'RESTRICTED_BY_TERRITORY'), false); $$;

-- ---------------------------------------------------------------------------
-- Rights admins: help a listener, or stop every phone they have
-- ---------------------------------------------------------------------------
create or replace function public.admin_find_listener(p_email text)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
  if not private.is_rights_admin() then raise exception 'rights admins only'; end if;
  return (select jsonb_build_object('id', u.id, 'email', u.email, 'name', p.display_name, 'admin', private.has_role(u.id, 'admin'),
      'phones', (select count(*) from public.listener_devices where user_id = u.id and revoked_at is null), 'songs', (select count(*) from public.downloads where user_id = u.id and revoked_at is null))
    from auth.users u join public.profiles p on p.id = u.id where lower(u.email) = lower(btrim(p_email)));
end;
$$;
create or replace function public.admin_stop_phones(p_user uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not private.is_rights_admin() or auth.uid() is null then raise exception 'rights admins only'; end if;
  perform public.offline_drop_phone(p_user, null);
  insert into public.admin_audit_log (actor_id, action, entity, entity_id) values (auth.uid(), 'listener.phones_stopped', 'profiles', p_user);
end;
$$;

-- A listener who is later invited as an artist keeps their account. Using the invite
-- sets a new password, because only the invited person has the link.
alter table public.portal_invites add column upgrade_kind text check (upgrade_kind in ('artist', 'label', 'distributor'));
create or replace function private.on_upgrade_invite()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  -- A new password also signs out every phone, in case someone else was using the account.
  perform public.offline_drop_phone(new.user_id, null);
  delete from auth.sessions where user_id = new.user_id;
  if new.upgrade_kind is null or private.has_role(new.user_id, 'artist') then return null; end if;
  perform public.portal_finish_invite(new.id, new.user_id);
  return null;
end;
$$;
create trigger upgrade_listener after update of used_at on public.portal_invites
  for each row when (new.used_at is not null and new.kind = 'password') execute function private.on_upgrade_invite();

create or replace function public.portal_finish_invite(p_invite uuid, p_user uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare i public.portal_invites; v_kind text;
begin
  select * into i from public.portal_invites where id = p_invite; v_kind := coalesce(i.upgrade_kind, i.kind);
  update public.profiles set display_name = left(i.name, 80), country_code = i.country_code where id = p_user;
  insert into public.user_roles (user_id, role, granted_by) values (p_user, 'artist', i.created_by) on conflict do nothing;
  if v_kind = 'artist' then
    insert into public.artists (owner_profile_id, slug, stage_name, country_code) values (p_user, private.make_slug(i.name), i.name, i.country_code);
  elsif v_kind = 'label' then insert into public.labels (name, country_code, owner_profile_id) values (i.name, i.country_code, p_user);
  else insert into public.distributors (name, country_code, owner_profile_id) values (i.name, i.country_code, p_user); end if;
  insert into public.admin_audit_log (actor_id, action, entity, entity_id, after)
    values (p_user, 'portal.joined', 'portal_invites', i.id, jsonb_build_object('kind', v_kind, 'name', i.name));
end;
$$;

create or replace function public.admin_create_invite(p_hash text, p_kind text, p_email text, p_name text, p_country text, p_request uuid default null, p_user uuid default null)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_id uuid; v_email text := lower(btrim(p_email)); v_user uuid := p_user; v_up text;
begin
  if not private.is_rights_admin() or auth.uid() is null then raise exception 'rights admins only'; end if;
  if p_kind = 'password' then
    if private.has_role(p_user, 'admin') then raise exception 'not for admin accounts'; end if;
    select lower(email) into v_email from auth.users where id = p_user;
    if v_email is null then raise exception 'no such account'; end if;
  else
    select id into v_user from auth.users where lower(email) = v_email;
    if v_user is not null then
      if private.has_role(v_user, 'artist') or private.has_role(v_user, 'admin') or private.has_role(v_user, 'moderator') then raise exception 'account exists'; end if;
      v_up := p_kind;
    end if;
  end if;
  -- A new link always replaces the old ones for the same person.
  update public.portal_invites set expires_at = now() where email = v_email and used_at is null and expires_at > now();
  insert into public.portal_invites (code_hash, kind, email, name, country_code, request_id, user_id, upgrade_kind, created_by)
    values (p_hash, case when v_user is null then p_kind else 'password' end, v_email, case when p_kind <> 'password' then left(btrim(p_name), 120) end, nullif(p_country, ''), p_request, v_user, v_up, auth.uid()) returning id into v_id;
  update public.join_requests set status = 'invited' where id = p_request;
  insert into public.admin_audit_log (actor_id, action, entity, entity_id, after) values (auth.uid(), 'portal.invited', 'portal_invites', v_id, jsonb_build_object('kind', p_kind, 'email', v_email));
  return v_id;
end;
$$;

revoke all on all functions in schema private from public, anon;
do $$
declare f text;
begin
  for f in select p.oid::regprocedure::text from pg_proc p where p.pronamespace = 'public'::regnamespace
    and p.proname in ('offline_issue', 'offline_check', 'offline_record', 'offline_attempt', 'offline_add_phone', 'offline_drop_phone', 'keepable', 'admin_find_listener', 'admin_stop_phones') loop
    execute 'revoke all on function ' || f || ' from public, anon, authenticated';
    execute 'grant execute on function ' || f || ' to service_role' || case when f like '%keepable%' then ', anon, authenticated' when f like '%admin_%' then ', authenticated' else '' end;
  end loop;
end
$$;
