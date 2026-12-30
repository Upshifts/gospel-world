-- BARAK · Rights Phase 3 · Licence engine and territory restrictions
--
-- One function decides. Playback, publishing and the catalogue all ask it, so no
-- app or web page can disagree with it. Anything unknown is a "no".

-- ---------------------------------------------------------------------------
-- One right (master, performer or composition) in one country, for one purpose
-- ---------------------------------------------------------------------------
create or replace function private.right_decision(
  p_recording uuid, p_composition uuid, p_right text, p_country char(2), p_purpose text, p_day date
) returns text language sql stable security definer set search_path = ''
as $$
  with g as (
    select tr.share_percent as share,
           tr.status = 'verified' and a.status = 'verified' as live,
           (tr.status = 'verified' and a.status = 'expired') as lapsed,
           tr.status in ('rejected', 'terminated') or a.status in ('rejected', 'terminated') as refused,
           tr.streaming and (p_right = 'performer' or tr.reproduction)
             and (p_purpose = 'stream' or tr.offline_download) as permits,
           a.starts_on <= p_day as started,
           a.ends_on is not null and a.ends_on < p_day as ended,
           case when p_country is null
                then a.worldwide and not exists (select 1 from public.licence_territories t where t.agreement_id = a.id and not t.allowed)
                else not exists (select 1 from public.licence_territories t where t.agreement_id = a.id and t.country_code = p_country and not t.allowed)
                 and (a.worldwide or exists (select 1 from public.licence_territories t where t.agreement_id = a.id and t.country_code = p_country and t.allowed))
           end as here
    from public.track_rights tr
    join public.licence_agreements a on a.id = tr.agreement_id
    where tr.right_type = p_right
      and tr.recording_id is not distinct from p_recording
      and tr.composition_id is not distinct from p_composition
  ), s as (
    select coalesce(sum(share) filter (where live and started and not ended and permits and here), 0) as ok,
           coalesce(sum(share) filter (where live and started and not ended and permits), 0) as elsewhere,
           coalesce(sum(share) filter (where live and started and not ended), 0) as granted,
           coalesce(sum(share) filter (where permits and ((live and started) or lapsed)), 0) as once,
           count(*) as n,
           count(*) filter (where refused) as refused
    from g
  )
  select case
    when ok >= 100 then 'APPROVED'
    when elsewhere >= 100 then 'RESTRICTED_BY_TERRITORY'
    when granted >= 100 then 'REJECTED'
    when once >= 100 then 'EXPIRED'
    when n > 0 and refused = n then 'REJECTED'
    else 'PENDING_VERIFICATION'
  end from s;
$$;

-- ---------------------------------------------------------------------------
-- The whole track: every required right, with the reasons
-- ---------------------------------------------------------------------------
create or replace function public.evaluate_track(
  p_song_id uuid, p_country char(2), p_purpose text default 'stream', p_at timestamptz default now()
) returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  v_day date := (p_at at time zone 'UTC')::date;
  v_rec public.recordings;
  v_checks jsonb := '[]'::jsonb;
  v_decision text;
  v_comps integer := 0;
  c record;
begin
  if p_purpose is null or p_purpose not in ('stream', 'offline') then
    return jsonb_build_object('decision', 'REJECTED', 'reason', 'unknown purpose', 'checks', v_checks);
  end if;
  select r.* into v_rec from public.songs s join public.recordings r on r.id = s.recording_id where s.id = p_song_id;
  if not found then
    return jsonb_build_object('decision', 'PENDING_VERIFICATION', 'reason', 'no recording registered', 'checks', v_checks);
  end if;

  v_checks := v_checks || jsonb_build_object('right', 'master', 'decision',
    private.right_decision(v_rec.id, null, 'master', p_country, p_purpose, v_day));
  if v_rec.performer_permission_required then
    v_checks := v_checks || jsonb_build_object('right', 'performer', 'decision',
      private.right_decision(v_rec.id, null, 'performer', p_country, p_purpose, v_day));
  end if;
  for c in select rc.composition_id from public.recording_compositions rc where rc.recording_id = v_rec.id order by rc.position loop
    v_comps := v_comps + 1;
    v_checks := v_checks || jsonb_build_object('right', 'composition', 'composition_id', c.composition_id, 'decision',
      private.right_decision(null, c.composition_id, 'composition', p_country, p_purpose, v_day));
  end loop;
  if v_comps = 0 then
    v_checks := v_checks || jsonb_build_object('right', 'composition', 'decision', 'PENDING_VERIFICATION', 'reason', 'no composition registered');
  end if;

  if exists (
    select 1 from public.copyright_claims cc
    where cc.blocking and cc.status in ('open', 'investigating', 'counter_notice', 'upheld')
      and (cc.recording_id = v_rec.id
           or cc.composition_id in (select rc.composition_id from public.recording_compositions rc where rc.recording_id = v_rec.id))
  ) then
    v_decision := 'DISPUTED';
  else
    select d.name into v_decision
    from (values (1, 'REJECTED'), (2, 'EXPIRED'), (3, 'PENDING_VERIFICATION'), (4, 'RESTRICTED_BY_TERRITORY'), (5, 'APPROVED')) d(rank, name)
    where exists (select 1 from jsonb_array_elements(v_checks) x where x->>'decision' = d.name)
    order by d.rank limit 1;
  end if;
  return jsonb_build_object('decision', v_decision, 'country', p_country, 'purpose', p_purpose, 'on', v_day, 'checks', v_checks);
end;
$$;

-- Playback asks here. Same signature as before, so callers do not change.
create or replace function public.can_stream(p_song_id uuid, p_country char(2), p_purpose text, p_at timestamptz default now())
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.songs s where s.id = p_song_id and s.status = 'published')
     and coalesce(public.evaluate_track(p_song_id, p_country, p_purpose, p_at)->>'decision' = 'APPROVED', false);
$$;

create or replace function private.cleared_somewhere(p_song_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.countries c
                 where public.evaluate_track(p_song_id, c.iso_alpha2, 'stream')->>'decision' = 'APPROVED');
$$;

-- ---------------------------------------------------------------------------
-- Publishing: refused unless every required right is cleared in at least one country
-- ---------------------------------------------------------------------------
create or replace function public.enforce_publish_rights()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.status = 'published' and tg_op = 'INSERT' then
    raise exception 'a song cannot be created already published';
  end if;
  if new.status = 'published' and old.recording_id is distinct from new.recording_id then
    raise exception 'take the song down before changing its recording';
  end if;
  if new.status = 'published' and old.status is distinct from 'published' then
    if not private.cleared_somewhere(new.id) then
      raise exception 'song % cannot be published: %', new.id, public.evaluate_track(new.id, null, 'stream')->>'decision';
    end if;
  end if;
  return new;
end;
$$;
drop trigger songs_enforce_publish_rights on public.songs;
create trigger songs_enforce_publish_rights
  before insert or update of status, recording_id on public.songs
  for each row execute function public.enforce_publish_rights();

-- Losing the last clearance takes a song down. An open dispute only pauses it.
create or replace function public.takedown_if_unlicensed(p_song_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if exists (select 1 from public.songs where id = p_song_id and status = 'published')
     and public.evaluate_track(p_song_id, null, 'stream')->>'decision' <> 'DISPUTED'
     and not private.cleared_somewhere(p_song_id) then
    update public.songs set status = 'taken_down' where id = p_song_id;
    insert into public.takedown_actions (song_id, action, reason, actioned_by)
      values (p_song_id, 'takedown', 'no longer cleared in any country', auth.uid());
  end if;
end;
$$;

create or replace function private.recheck_agreement(p_agreement uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare r record;
begin
  for r in
    select distinct s.id from public.songs s
    join public.track_rights tr on tr.agreement_id = p_agreement
    left join public.recording_compositions rc on rc.composition_id = tr.composition_id
    where s.status = 'published' and s.recording_id in (tr.recording_id, rc.recording_id)
  loop
    perform public.takedown_if_unlicensed(r.id);
  end loop;
end;
$$;

create or replace function private.on_rights_change()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_table_name = 'licence_agreements' then perform private.recheck_agreement(new.id);
  elsif tg_op = 'DELETE' then perform private.recheck_agreement(old.agreement_id);
  else perform private.recheck_agreement(new.agreement_id); end if;
  return null;
end;
$$;
create trigger y_recheck after update on public.licence_agreements for each row execute function private.on_rights_change();
create trigger y_recheck after update on public.track_rights for each row execute function private.on_rights_change();
create trigger y_recheck after insert or update or delete on public.licence_territories for each row execute function private.on_rights_change();

-- music_licences no longer decides about audio. It still governs artwork and lyrics.
drop trigger music_licences_takedown on public.music_licences;
drop function public.licence_status_takedown();
drop function public.admin_add_licence(uuid, text, text, text, text, boolean, boolean, boolean, character(2)[], date, date, text);
comment on table public.music_licences is
  'Artwork and lyrics permissions. Audio is decided by evaluate_track() from licence_agreements and track_rights.';

create or replace function public.sweep_expired_licences()
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_count integer := 0; r record;
begin
  -- The engine already refuses on the day after ends_on. This keeps the records tidy.
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  for r in select id from public.licence_agreements where status = 'verified' and ends_on < (now() at time zone 'UTC')::date loop
    update public.licence_agreements set status = 'expired' where id = r.id;
    v_count := v_count + 1;
  end loop;
  update public.music_licences set status = 'expired'
    where status = 'verified' and valid_until < (now() at time zone 'UTC')::date;
  return v_count;
end;
$$;

create extension if not exists pg_cron;
select cron.schedule('expire-licences', '10 0 * * *', 'select public.sweep_expired_licences()');

create or replace function public.admin_publish_song(p_song_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not private.is_rights_admin() then raise exception 'rights admins only'; end if;
  if not exists (select 1 from public.song_media where song_id = p_song_id and audio_published_key is not null) then
    raise exception 'the audio has not been processed yet';
  end if;
  update public.songs set status = 'published', published_at = coalesce(published_at, now())
   where id = p_song_id and status in ('draft', 'changes_requested', 'taken_down');
  if not found then raise exception 'song is not ready to publish'; end if;
  insert into public.admin_audit_log (actor_id, action, entity, entity_id, after)
  values (auth.uid(), 'song.published', 'songs', p_song_id, public.evaluate_track(p_song_id, null, 'stream'));
end;
$$;

-- ---------------------------------------------------------------------------
-- The catalogue for one country. The Worker supplies the country it measured.
-- ---------------------------------------------------------------------------
create or replace function public.catalogue(p_country char(2))
returns setof public.songs language sql stable security definer set search_path = ''
as $$
  select s.* from public.songs s
  where s.status = 'published' and public.can_stream(s.id, p_country, 'stream');
$$;

-- Rights admins can ask "why?" for any song and country.
create or replace function public.admin_explain_track(p_song_id uuid, p_country char(2), p_purpose text default 'stream')
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
  if not private.is_rights_admin() then raise exception 'rights admins only'; end if;
  return public.evaluate_track(p_song_id, p_country, p_purpose);
end;
$$;

revoke all on function public.evaluate_track(uuid, char, text, timestamptz) from public, anon, authenticated;
revoke all on function public.can_stream(uuid, char, text, timestamptz) from public, anon, authenticated;
revoke all on function public.takedown_if_unlicensed(uuid), public.enforce_publish_rights(), public.sweep_expired_licences() from public, anon, authenticated;
revoke all on function public.admin_explain_track(uuid, char, text), public.catalogue(char) from public, anon, authenticated;
grant execute on function public.evaluate_track(uuid, char, text, timestamptz), public.can_stream(uuid, char, text, timestamptz),
  public.sweep_expired_licences(), public.takedown_if_unlicensed(uuid) to service_role;
grant execute on function public.admin_explain_track(uuid, char, text) to authenticated, service_role;
grant execute on function public.catalogue(char) to anon, authenticated, service_role;
revoke all on all functions in schema private from public, anon;
