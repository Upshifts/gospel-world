-- Registers researched public-domain recordings: assets, writers, ownership,
-- evidence, permissions and the draft song. It does not publish. Rights admins only.
-- Running it again with the same song ids changes nothing.
create or replace function public.admin_import_public_domain(p jsonb)
returns integer language plpgsql security definer set search_path = ''
as $$
declare
  v_pd uuid; v_agr uuid; v_rec uuid; v_comp uuid; v_split uuid; v_person uuid;
  v_basis text := p->>'basis'; v_basis_url text := p->>'basis_url';
  i jsonb; w jsonb; r text; n integer := 0;
begin
  if not private.is_rights_admin() or auth.uid() is null then raise exception 'rights admins only'; end if;
  if char_length(coalesce(v_basis, '')) < 40 or jsonb_array_length(p->'countries') = 0 then
    raise exception 'state the legal basis and the countries checked';
  end if;

  select id into v_pd from public.rights_holders where kind = 'public_domain';
  if v_pd is null then
    insert into public.rights_holders (kind, legal_name) values ('public_domain', 'Public domain') returning id into v_pd;
  end if;

  select id into v_agr from public.licence_agreements where reference = p->>'reference';
  if v_agr is null then
    insert into public.licence_agreements (reference, licensor_id, agreement_type, financial_model, starts_on, notes, created_by)
      values (p->>'reference', v_pd, 'public_domain', 'none', (p->>'starts_on')::date, p->>'notes', auth.uid()) returning id into v_agr;
    insert into public.licence_territories (agreement_id, country_code) select v_agr, jsonb_array_elements_text(p->'countries');
    insert into public.rights_evidence (agreement_id, kind, summary, source_url, added_by)
      values (v_agr, 'public_domain_research', v_basis, v_basis_url, auth.uid());
    update public.licence_agreements set status = 'verified' where id = v_agr;
  end if;

  insert into public.artists (id, slug, stage_name, country_code, status, verified_at)
    select (x->>'id')::uuid, x->>'slug', x->>'name', x->>'country', 'verified', now() from jsonb_array_elements(p->'artists') x
    on conflict (id) do nothing;
  insert into public.albums (id, primary_artist_id, slug, title, release_type, status)
    select (x->>'id')::uuid, (x->>'artist')::uuid, x->>'slug', x->>'title', 'compilation', 'published' from jsonb_array_elements(p->'albums') x
    on conflict (id) do nothing;

  for i in select * from jsonb_array_elements(p->'items') loop
    if exists (select 1 from public.songs where id = (i->>'song')::uuid) then continue; end if;

    v_comp := (i->>'comp_id')::uuid;
    if not exists (select 1 from public.compositions where id = v_comp) then
      insert into public.compositions (id, title, traditional, notes)
        values (v_comp, i->>'comp_title', (i->>'traditional')::boolean, i->>'comp_note');
      for w in select * from jsonb_array_elements(i->'writers') loop
        select id into v_person from public.rights_holders
          where kind = 'person' and legal_name = w->>'name' and death_year = (w->>'died')::int limit 1;
        if v_person is null then
          insert into public.rights_holders (kind, legal_name, death_year, notes)
            values ('person', w->>'name', (w->>'died')::int, 'Died ' || (w->>'died') || ', per ' || (w->>'url')) returning id into v_person;
        end if;
        insert into public.contributors (composition_id, rights_holder_id, role) values (v_comp, v_person, w->>'role') on conflict do nothing;
      end loop;
      insert into public.ownership_splits (composition_id, right_type, rights_holder_id, share_percent, created_by)
        values (v_comp, 'composition', v_pd, 100, auth.uid()) returning id into v_split;
      insert into public.rights_evidence (ownership_split_id, kind, summary, source_url, added_by)
        values (v_split, 'public_domain_research', i->>'comp_evidence', i->>'comp_url', auth.uid());
      update public.ownership_splits set status = 'verified' where id = v_split;
      insert into public.track_rights (agreement_id, composition_id, right_type, streaming, reproduction, offline_download, status)
        values (v_agr, v_comp, 'composition', true, true, true, 'verified');
    end if;

    insert into public.recordings (title, recorded_year, recorded_country, original_release, source_name, source_url)
      values (i->>'title', (i->>'year')::int, i->>'country', i->>'release', i->>'source_name', i->>'source_url') returning id into v_rec;
    insert into public.recording_compositions (recording_id, composition_id) values (v_rec, v_comp);
    foreach r in array array['master', 'performer'] loop
      insert into public.ownership_splits (recording_id, right_type, rights_holder_id, share_percent, created_by)
        values (v_rec, r, v_pd, 100, auth.uid()) returning id into v_split;
      insert into public.rights_evidence (ownership_split_id, kind, summary, source_url, added_by)
        values (v_split, 'archive_record', i->>'rec_evidence', i->>'source_url', auth.uid());
      update public.ownership_splits set status = 'verified' where id = v_split;
      insert into public.track_rights (agreement_id, recording_id, right_type, streaming, reproduction, offline_download, status)
        values (v_agr, v_rec, r, true, true, true, 'verified');
    end loop;

    insert into public.songs (id, album_id, primary_artist_id, track_no, title, duration_ms, language_iso_639_3, recording_id)
      values ((i->>'song')::uuid, (i->>'album')::uuid, (i->>'artist')::uuid, (i->>'track')::int, i->>'title', (i->>'ms')::int, i->>'language', v_rec);
    insert into public.song_media (song_id, audio_quarantine_key, sha256, audio_published_key, codec, bitrate_kbps, loudness_lufs, variants)
      values ((i->>'song')::uuid, 'source:' || (i->>'source_url'), i->>'src_sha', i->>'key', 'aac', 96, -16,
              jsonb_build_array(jsonb_build_object('name', 'aac_96', 'key', i->>'key', 'codec', 'aac', 'bitrate_kbps', 96, 'size_bytes', (i->>'size')::int, 'sha256', i->>'sha')));
    insert into public.song_genres (song_id, genre_id) select (i->>'song')::uuid, g.id from public.genres g where g.slug = i->>'genre';
    n := n + 1;
  end loop;
  return n;
end;
$$;
revoke all on function public.admin_import_public_domain(jsonb) from public, anon;
grant execute on function public.admin_import_public_domain(jsonb) to authenticated;
