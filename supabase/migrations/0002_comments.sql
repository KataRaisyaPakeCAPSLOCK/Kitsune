-- Kitsune · Anime comments table
-- Run this file once in Supabase Dashboard → SQL Editor.

create table if not exists public.anime_comments (
  id         uuid primary key default gen_random_uuid(),
  anime_id   text not null,
  user_id    uuid not null references auth.users (id) on delete cascade,
  username   text not null,
  body       text not null check (char_length(trim(body)) between 1 and 500),
  created_at timestamptz not null default now()
);

create index if not exists anime_comments_anime_created_idx
  on public.anime_comments (anime_id, created_at desc);

alter table public.anime_comments enable row level security;

drop policy if exists "anime_comments_select_authenticated" on public.anime_comments;
create policy "anime_comments_select_authenticated"
  on public.anime_comments for select
  to authenticated
  using (true);

drop policy if exists "anime_comments_insert_own" on public.anime_comments;
create policy "anime_comments_insert_own"
  on public.anime_comments for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "anime_comments_delete_own" on public.anime_comments;
create policy "anime_comments_delete_own"
  on public.anime_comments for delete
  to authenticated
  using (auth.uid() = user_id);

grant select, insert, delete on public.anime_comments to authenticated;
