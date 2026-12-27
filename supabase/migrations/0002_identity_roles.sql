-- GOSPEL WORLD · M1 · Identity, profiles and roles
-- Roles live only in user_roles. Clients can never write to it.

-- ---------------------------------------------------------------------------
-- Profiles: one row per auth user. Created automatically on sign-up.
-- ---------------------------------------------------------------------------
create table public.profiles (
  id                 uuid primary key references auth.users(id) on delete cascade,
  username           text unique check (username ~ '^[a-z0-9_]{3,30}$'),
  display_name       text check (char_length(display_name) between 1 and 80),
  avatar_key         text,
  country_code       char(2) references public.countries(iso_alpha2),
  preferred_language char(3) references public.languages(iso_639_3),
  deleted_at         timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
create index profiles_country_code_idx on public.profiles (country_code);

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Roles. Admin and moderator checks read this table only.
-- ---------------------------------------------------------------------------
create table public.user_roles (
  user_id     uuid not null references auth.users(id) on delete cascade,
  role        text not null check (role in ('listener', 'artist', 'moderator', 'admin')),
  granted_by  uuid references auth.users(id),
  granted_at  timestamptz not null default now(),
  primary key (user_id, role)
);

-- Every user is a listener by default.
create or replace function public.has_role(_user_id uuid, _role text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.user_roles
    where user_id = _user_id and role = _role
  );
$$;

-- ---------------------------------------------------------------------------
-- Sign-up: create the profile and the default listener role.
-- ---------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'display_name', 'Listener'));

  insert into public.user_roles (user_id, role)
  values (new.id, 'listener');

  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Protect reserved profile columns from client writes (enforced by grants in 0006).
create or replace function public.protect_profile_reserved_columns()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.deleted_at is distinct from old.deleted_at and not public.has_role(auth.uid(), 'admin') then
    raise exception 'deleted_at is reserved for the account deletion process';
  end if;
  return new;
end;
$$;

create trigger profiles_protect_reserved
  before update on public.profiles
  for each row execute function public.protect_profile_reserved_columns();
