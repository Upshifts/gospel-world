-- BARAK · Rights Phases 2 and 3 · Registry and licence engine tests
-- Always rolls back: it ends by raising an exception that reports the result.
do $$
declare
  c_admin  constant uuid := '44444444-4444-4444-4444-444444444444';
  c_artist constant uuid := '11111111-1111-1111-1111-111111111111';
  c_other  constant uuid := '22222222-2222-2222-2222-222222222222';
  a uuid; s uuid; rec uuid; comp uuid; comp2 uuid; h1 uuid; h2 uuid; ag uuid; ag2 uuid; sp uuid; x uuid; tr uuid; cl uuid;
  passes int := 0; fails text := ''; cnt int; val text;
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, created_at, updated_at) values
    (c_admin,  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'adm@test.invalid', '{}', now(), now()),
    (c_artist, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'ar@test.invalid',  '{}', now(), now()),
    (c_other,  '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'ot@test.invalid',  '{}', now(), now());
  insert into public.user_roles (user_id, role) values (c_admin, 'admin');
  insert into public.artists (owner_profile_id, slug, stage_name, status, verified_at) values (c_artist, 'eng-artist', 'Eng', 'verified', now()) returning id into a;
  insert into public.songs (primary_artist_id, title) values (a, 'Eng Song') returning id into s;

  -- E01 nothing registered
  if public.evaluate_track(s, 'MZ')->>'decision' = 'PENDING_VERIFICATION' then passes := passes + 1; else fails := fails || 'E01; '; end if;

  insert into public.recordings (title) values ('R') returning id into rec;
  insert into public.compositions (title) values ('C') returning id into comp;
  insert into public.recording_compositions values (rec, comp, 1);
  update public.songs set recording_id = rec where id = s;
  insert into public.rights_holders (kind, legal_name) values ('label', 'Label A') returning id into h1;
  insert into public.rights_holders (kind, legal_name) values ('publisher', 'Pub B') returning id into h2;

  -- E02 ownership cannot be verified without evidence
  insert into public.ownership_splits (recording_id, right_type, rights_holder_id, share_percent) values (rec, 'master', h1, 100) returning id into sp;
  begin update public.ownership_splits set status = 'verified', verified_by = c_admin where id = sp; fails := fails || 'E02; ';
  exception when others then passes := passes + 1; end;
  insert into public.rights_evidence (ownership_split_id, kind, summary, source_url) values (sp, 'ownership_declaration', 'Declaration of ownership', 'https://example.test');
  update public.ownership_splits set status = 'verified', verified_by = c_admin where id = sp;

  -- E03 a second verified owner cannot push the total over 100%
  insert into public.ownership_splits (recording_id, right_type, rights_holder_id, share_percent, territories) values (rec, 'master', h2, 10, '{NG}') returning id into x;
  insert into public.rights_evidence (ownership_split_id, kind, summary, source_url) values (x, 'ownership_declaration', 'Competing claim', 'https://example.test');
  begin update public.ownership_splits set status = 'verified', verified_by = c_admin where id = x; fails := fails || 'E03; ';
  exception when others then passes := passes + 1; end;

  -- E04 every agreement must state a financial model
  begin insert into public.licence_agreements (reference, licensor_id, agreement_type, starts_on) values ('NOFIN', h1, 'label', current_date); fails := fails || 'E04; ';
  exception when others then passes := passes + 1; end;

  insert into public.licence_agreements (reference, licensor_id, agreement_type, financial_model, starts_on, ends_on)
    values ('ENG-1', h1, 'label', 'fixed_annual_fee', current_date - 10, current_date + 30) returning id into ag;
  insert into public.licence_territories (agreement_id, country_code) values (ag, 'MZ'), (ag, 'US');

  -- E05 agreement cannot be verified without evidence
  begin update public.licence_agreements set status = 'verified', verified_by = c_admin where id = ag; fails := fails || 'E05; ';
  exception when others then passes := passes + 1; end;
  -- E06 a permission cannot be verified under an unverified agreement
  insert into public.track_rights (agreement_id, recording_id, right_type, streaming, reproduction) values (ag, rec, 'master', true, true) returning id into tr;
  begin update public.track_rights set status = 'verified', verified_by = c_admin where id = tr; fails := fails || 'E06; ';
  exception when others then passes := passes + 1; end;
  insert into public.rights_evidence (agreement_id, kind, summary, source_url) values (ag, 'signed_agreement', 'Signed agreement copy', 'https://example.test');
  update public.licence_agreements set status = 'verified', verified_by = c_admin where id = ag;
  update public.track_rights set status = 'verified', verified_by = c_admin where id = tr;

  -- E07 master alone is not enough: the performers and the composition are still missing
  if public.evaluate_track(s, 'MZ')->>'decision' = 'PENDING_VERIFICATION' then passes := passes + 1; else fails := fails || 'E07; '; end if;
  -- E08 and it cannot be published
  begin update public.songs set status = 'published', published_at = now() where id = s; fails := fails || 'E08; ';
  exception when others then passes := passes + 1; end;
  -- E09 permission for an unverified owner is refused
  begin insert into public.track_rights (agreement_id, composition_id, right_type, streaming, reproduction, status, verified_by) values (ag, comp, 'composition', true, true, 'verified', c_admin); fails := fails || 'E09; ';
  exception when others then passes := passes + 1; end;

  update public.recordings set performer_permission_required = false, performer_waiver_reason = 'Performers signed buy-outs, on file' where id = rec;
  insert into public.ownership_splits (composition_id, right_type, rights_holder_id, share_percent) values (comp, 'composition', h1, 50), (comp, 'composition', h2, 50);
  for x in select id from public.ownership_splits where composition_id = comp loop
    insert into public.rights_evidence (ownership_split_id, kind, summary, source_url) values (x, 'registry_extract', 'Society registry extract', 'https://example.test');
    update public.ownership_splits set status = 'verified', verified_by = c_admin where id = x;
  end loop;
  insert into public.track_rights (agreement_id, composition_id, right_type, share_percent, streaming, reproduction, status, verified_by) values (ag, comp, 'composition', 50, true, true, 'verified', c_admin);
  -- E10 half the composition is not enough
  if public.evaluate_track(s, 'MZ')->>'decision' = 'PENDING_VERIFICATION' then passes := passes + 1; else fails := fails || 'E10; '; end if;

  insert into public.licence_agreements (reference, licensor_id, agreement_type, financial_model, worldwide, starts_on)
    values ('ENG-2', h2, 'publisher', 'per_usage', true, current_date - 10) returning id into ag2;
  insert into public.rights_evidence (agreement_id, kind, summary, source_url) values (ag2, 'signed_agreement', 'Publisher agreement copy', 'https://example.test');
  update public.licence_agreements set status = 'verified', verified_by = c_admin where id = ag2;
  insert into public.track_rights (agreement_id, composition_id, right_type, share_percent, streaming, reproduction, status, verified_by) values (ag2, comp, 'composition', 50, true, true, 'verified', c_admin);
  -- E11 everything cleared
  if public.evaluate_track(s, 'MZ')->>'decision' = 'APPROVED' then passes := passes + 1; else fails := fails || 'E11 ' || public.evaluate_track(s, 'MZ')::text || '; '; end if;
  update public.songs set status = 'published', published_at = now() where id = s; passes := passes + 1;
  -- E12 outside the territory, unknown country
  if public.evaluate_track(s, 'GB')->>'decision' = 'RESTRICTED_BY_TERRITORY' and not public.can_stream(s, 'GB', 'stream') then passes := passes + 1; else fails := fails || 'E12; '; end if;
  if not public.can_stream(s, null, 'stream') then passes := passes + 1; else fails := fails || 'E13 unknown country allowed; '; end if;
  -- E14 catalogue follows the country
  if (select count(*) from public.catalogue('US') c where c.id = s) = 1 and (select count(*) from public.catalogue('GB') c where c.id = s) = 0 then passes := passes + 1; else fails := fails || 'E14; '; end if;
  -- E15 streaming permission does not include downloads
  if public.evaluate_track(s, 'MZ', 'offline')->>'decision' = 'REJECTED' then passes := passes + 1; else fails := fails || 'E15; '; end if;
  if public.evaluate_track(s, 'MZ', 'export')->>'decision' = 'REJECTED' then passes := passes + 1; else fails := fails || 'E15b; '; end if;
  -- E16 dates: after the end and before the start
  if public.evaluate_track(s, 'MZ', 'stream', now() + interval '60 days')->>'decision' = 'EXPIRED' then passes := passes + 1; else fails := fails || 'E16; '; end if;
  if public.evaluate_track(s, 'MZ', 'stream', now() - interval '60 days')->>'decision' = 'PENDING_VERIFICATION' then passes := passes + 1; else fails := fails || 'E17; '; end if;

  -- E18 an open dispute pauses it; dismissing it restores it
  insert into public.copyright_claims (recording_id, claim_type, claimant_name, description) values (rec, 'ownership_dispute', 'Someone', 'Says the master is theirs') returning id into cl;
  if public.evaluate_track(s, 'MZ')->>'decision' = 'DISPUTED' and not public.can_stream(s, 'MZ', 'stream') then passes := passes + 1; else fails := fails || 'E18; '; end if;
  begin update public.copyright_claims set status = 'dismissed' where id = cl; fails := fails || 'E19 dismissed with no reason; ';
  exception when others then passes := passes + 1; end;
  update public.copyright_claims set status = 'dismissed', resolution = 'No evidence given', resolved_by = c_admin, resolved_at = now() where id = cl;
  if public.can_stream(s, 'MZ', 'stream') then passes := passes + 1; else fails := fails || 'E20; '; end if;

  -- E21 a medley needs every composition
  insert into public.compositions (title) values ('Second tune') returning id into comp2;
  insert into public.recording_compositions values (rec, comp2, 2);
  if public.evaluate_track(s, 'MZ')->>'decision' = 'PENDING_VERIFICATION' then passes := passes + 1; else fails := fails || 'E21; '; end if;
  delete from public.recording_compositions where composition_id = comp2;

  -- E22 a published song cannot be pointed at another recording
  insert into public.recordings (title) values ('Swap') returning id into x;
  begin update public.songs set recording_id = x where id = s; fails := fails || 'E22; ';
  exception when others then passes := passes + 1; end;

  -- Clients
  perform set_config('request.jwt.claims', json_build_object('sub', c_artist, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select count(*) into cnt from public.recordings where id = rec;
  if cnt = 1 then passes := passes + 1; else fails := fails || 'E23 owner cannot see own recording; '; end if;
  select count(*) into cnt from public.licence_agreements; if cnt = 0 then passes := passes + 1; else fails := fails || 'E24 agreements leaked; '; end if;
  select count(*) into cnt from public.rights_evidence; if cnt = 0 then passes := passes + 1; else fails := fails || 'E25 evidence leaked; '; end if;
  begin insert into public.track_rights (agreement_id, recording_id, right_type, streaming) values (ag, rec, 'performer', true); fails := fails || 'E26 artist granted rights; ';
  exception when others then passes := passes + 1; end;
  update public.track_rights set offline_download = true where recording_id = rec; get diagnostics cnt = row_count;
  if cnt = 0 then passes := passes + 1; else fails := fails || 'E27 artist widened rights; '; end if;
  begin update public.songs set recording_id = x where id = s; fails := fails || 'E28; '; exception when others then passes := passes + 1; end;
  begin perform public.admin_explain_track(s, 'MZ'); fails := fails || 'E29; '; exception when others then passes := passes + 1; end;
  perform set_config('request.jwt.claims', json_build_object('sub', c_other, 'role', 'authenticated')::text, true);
  select count(*) into cnt from public.recordings; if cnt = 0 then passes := passes + 1; else fails := fails || 'E30 other artist sees recordings; '; end if;
  reset role;
  perform set_config('request.jwt.claims', '{"role":"anon"}', true); set local role anon;
  begin select count(*) into cnt from public.recordings; fails := fails || 'E31 anon read; '; exception when others then passes := passes + 1; end;
  begin perform public.evaluate_track(s, 'MZ'); fails := fails || 'E32 anon engine; '; exception when others then passes := passes + 1; end;
  select count(*) into cnt from public.catalogue('MZ') c where c.id = s; if cnt = 1 then passes := passes + 1; else fails := fails || 'E33 anon catalogue; '; end if;
  reset role;
  perform set_config('request.jwt.claims', json_build_object('sub', c_admin, 'role', 'authenticated')::text, true); set local role authenticated;
  if public.admin_explain_track(s, 'MZ')->>'decision' = 'APPROVED' then passes := passes + 1; else fails := fails || 'E34; '; end if;
  -- E35 the admin who decides is the one recorded, whatever the request says
  update public.track_rights set status = 'pending' where id = tr; update public.track_rights set status = 'verified', verified_by = c_other where id = tr;
  reset role;
  select verified_by::text into val from public.track_rights where id = tr;
  if val = c_admin::text then passes := passes + 1; else fails := fails || 'E35; '; end if;
  -- E36 pausing the permission above took the song down
  select status into val from public.songs where id = s;
  if val = 'taken_down' then passes := passes + 1; else fails := fails || 'E36 ' || val || '; '; end if;

  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  update public.songs set status = 'published' where id = s;
  -- E37 sweep
  update public.licence_agreements set starts_on = current_date - 20, ends_on = current_date - 2 where id = ag;
  if public.sweep_expired_licences() >= 1 and public.evaluate_track(s, 'MZ')->>'decision' = 'EXPIRED' then passes := passes + 1; else fails := fails || 'E37; '; end if;
  -- E38 evidence is permanent, changes are audited
  begin update public.rights_evidence set summary = 'changed text here'; fails := fails || 'E38; '; exception when others then passes := passes + 1; end;
  select count(*) into cnt from public.admin_audit_log where entity = 'licence_agreements' and entity_id = ag; if cnt >= 3 then passes := passes + 1; else fails := fails || 'E39; '; end if;
  -- E40 withdrawing ownership sends the permission back to review
  update public.ownership_splits set status = 'rejected' where id = sp;
  select status into val from public.track_rights where id = tr; if val = 'pending' then passes := passes + 1; else fails := fails || 'E40; '; end if;

  raise exception 'RESULT: % passed; FAILURES: %', passes, coalesce(nullif(fails, ''), 'none');
end
$$;
