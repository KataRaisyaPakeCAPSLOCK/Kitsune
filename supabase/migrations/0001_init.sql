-- Kitsune · Supabase schema
-- Run this file once in Supabase Dashboard → SQL Editor.
--
-- Tables:
--   profiles       : public username for every auth user
--   favorites      : one row per saved anime per user
--   watch_history  : one row per anime per user (latest episode wins)
--
-- Before using username/password login, turn off email confirmation:
--   Authentication → Providers → Email → Confirm email = OFF
-- Kitsune maps usernames to internal emails like "raisa@kitsune.app", so
-- those addresses cannot receive confirmation emails.

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

create table if not exists public.profiles (
  id         uuid primary key references auth.users (id) on delete cascade,
  username   text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists profiles_username_lower_idx
  on public.profiles (lower(username));

create table if not exists public.favorites (
  user_id    uuid not null references auth.users (id) on delete cascade,
  anime_id   text not null,
  title      text not null,
  poster     text,
  type       text,
  score      text,
  genres     text[] not null default '{}',
  created_at timestamptz not null default now(),
  primary key (user_id, anime_id)
);

create index if not exists favorites_user_created_idx
  on public.favorites (user_id, created_at desc);

create table if not exists public.watch_history (
  user_id        uuid not null references auth.users (id) on delete cascade,
  anime_id       text not null,
  title          text not null,
  poster         text,
  type           text,
  episode_number integer not null default 1 check (episode_number > 0),
  episode_title  text,
  watched_at     timestamptz not null default now(),
  primary key (user_id, anime_id)
);

create index if not exists watch_history_user_watched_idx
  on public.watch_history (user_id, watched_at desc);

-- ---------------------------------------------------------------------------
-- Profile row created automatically for every new auth user
-- ---------------------------------------------------------------------------

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  display_name text;
begin
  display_name := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'username'), ''),
    split_part(new.email, '@', 1)
  );

  insert into public.profiles (id, username)
  values (new.id, display_name)
  on conflict (id) do update
    set username = excluded.username,
        updated_at = now();

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Keep profiles.updated_at fresh.
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists profiles_touch_updated_at on public.profiles;
create trigger profiles_touch_updated_at
  before update on public.profiles
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.favorites enable row level security;
alter table public.watch_history enable row level security;

-- profiles ------------------------------------------------------------------
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own"
  on public.profiles for select
  using (auth.uid() = id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
  on public.profiles for insert
  with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles for update
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- favorites -----------------------------------------------------------------
drop policy if exists "favorites_select_own" on public.favorites;
create policy "favorites_select_own"
  on public.favorites for select
  using (auth.uid() = user_id);

drop policy if exists "favorites_insert_own" on public.favorites;
create policy "favorites_insert_own"
  on public.favorites for insert
  with check (auth.uid() = user_id);

drop policy if exists "favorites_update_own" on public.favorites;
create policy "favorites_update_own"
  on public.favorites for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "favorites_delete_own" on public.favorites;
create policy "favorites_delete_own"
  on public.favorites for delete
  using (auth.uid() = user_id);

-- watch history -------------------------------------------------------------
drop policy if exists "watch_history_select_own" on public.watch_history;
create policy "watch_history_select_own"
  on public.watch_history for select
  using (auth.uid() = user_id);

drop policy if exists "watch_history_insert_own" on public.watch_history;
create policy "watch_history_insert_own"
  on public.watch_history for insert
  with check (auth.uid() = user_id);

drop policy if exists "watch_history_update_own" on public.watch_history;
create policy "watch_history_update_own"
  on public.watch_history for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "watch_history_delete_own" on public.watch_history;
create policy "watch_history_delete_own"
  on public.watch_history for delete
  using (auth.uid() = user_id);

-- ---------------------------------------------------------------------------
-- Grants (RLS still restricts every row)
-- ---------------------------------------------------------------------------

grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.profiles to authenticated;
grant select, insert, update, delete on public.favorites to authenticated;
grant select, insert, update, delete on public.watch_history to authenticated;
