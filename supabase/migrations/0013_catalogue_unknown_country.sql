-- The Worker sends ZZ when it cannot tell where the listener is. Only music
-- cleared for the whole world, with no exclusions, is offered then.
create or replace function public.catalogue(p_country char(2))
returns setof public.songs language sql stable security definer set search_path = ''
as $$
  select s.* from public.songs s
  where s.status = 'published' and public.can_stream(s.id, nullif(p_country, 'ZZ'), 'stream');
$$;
