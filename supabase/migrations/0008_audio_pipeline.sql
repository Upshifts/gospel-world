-- GOSPEL WORLD · M3 · Audio pipeline: private buckets and transcode result recording
--
-- Interim storage: Supabase Storage (free, same project) until Cloudflare R2 is
-- enabled. Both buckets are private. Clients have no policies on storage.objects,
-- so they cannot list, read or write these buckets. Only the service role,
-- through Edge Functions and the transcoder, can reach them.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('quarantine', 'quarantine', false, 209715200,
     array['audio/wav', 'audio/x-wav', 'audio/mpeg', 'audio/mp4', 'audio/x-m4a',
           'audio/aac', 'audio/flac', 'audio/ogg', 'audio/webm', 'application/octet-stream']),
  ('published', 'published', false, null, null)
on conflict (id) do nothing;

-- Record the outcome of transcoding one quarantined original.
-- Refused unless the quarantine key is the one on record for the song, so a
-- result cannot be attached to a song it was not produced for.
create or replace function public.admin_record_transcode(
  p_song_id uuid,
  p_quarantine_key text,
  p_original_sha256 text,
  p_codec text,
  p_loudness_lufs numeric,
  p_variants jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_on_record text;
  v_primary jsonb;
begin
  if jsonb_typeof(p_variants) is distinct from 'array' or jsonb_array_length(p_variants) = 0 then
    raise exception 'variants must be a non-empty array';
  end if;

  select audio_quarantine_key into v_on_record
    from public.song_media where song_id = p_song_id for update;
  if not found or v_on_record is distinct from p_quarantine_key then
    raise exception 'quarantine key does not match the song';
  end if;

  -- The highest-bitrate variant is the primary one.
  select v into v_primary
    from jsonb_array_elements(p_variants) as v
    order by (v->>'bitrate_kbps')::int desc
    limit 1;

  update public.song_media
     set sha256 = p_original_sha256,
         codec = p_codec,
         bitrate_kbps = (v_primary->>'bitrate_kbps')::int,
         loudness_lufs = p_loudness_lufs,
         audio_published_key = v_primary->>'key',
         variants = p_variants
   where song_id = p_song_id;

  insert into public.admin_audit_log (actor_id, action, entity, entity_id, after)
    values (null, 'audio.transcoded', 'song_media', p_song_id,
            jsonb_build_object('variants', jsonb_array_length(p_variants)));
end;
$$;

revoke all on function public.admin_record_transcode(uuid, text, text, text, numeric, jsonb)
  from public, anon, authenticated;
grant execute on function public.admin_record_transcode(uuid, text, text, text, numeric, jsonb)
  to service_role;
