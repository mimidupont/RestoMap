-- Run this in Supabase: SQL Editor -> New query -> paste -> Run.
-- Safe to run again: every step checks whether it was already done.

create table if not exists public.restaurants (
  id          text primary key,
  name        text not null,
  address     text not null default '',
  lat         double precision,
  lon         double precision,
  visited     boolean not null default false,
  want        boolean not null default false,
  rec         boolean not null default false,
  friend      boolean not null default false,
  rating      int     not null default 0 check (rating between 0 and 5),
  labels      text[]  not null default '{}',
  note        text    not null default '',
  created_at  timestamptz not null default now()
);

-- Only signed-in users may touch the table. Anonymous visitors get nothing.
alter table public.restaurants enable row level security;

drop policy if exists "signed-in users can read"   on public.restaurants;
drop policy if exists "signed-in users can insert" on public.restaurants;
drop policy if exists "signed-in users can update" on public.restaurants;
drop policy if exists "signed-in users can delete" on public.restaurants;
create policy "signed-in users can read"   on public.restaurants for select to authenticated using (true);
create policy "signed-in users can insert" on public.restaurants for insert to authenticated with check (true);
create policy "signed-in users can update" on public.restaurants for update to authenticated using (true) with check (true);
create policy "signed-in users can delete" on public.restaurants for delete to authenticated using (true);

-- Live updates between your two phones.
do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'restaurants') then
    alter publication supabase_realtime add table public.restaurants;
  end if;
end $$;

-- Keep-alive: the GitHub Action (.github/workflows/keep-alive.yml) writes one row here every day
-- so the free Supabase project is not paused for inactivity. It holds no personal data.
-- Only the single row with id = 1 can be written by anonymous visitors.
create table if not exists public.keep_alive (
  id        int primary key,
  last_ping timestamptz not null default now()
);
alter table public.keep_alive add column if not exists last_ping timestamptz not null default now();
alter table public.keep_alive enable row level security;
grant select, insert, update on public.keep_alive to anon;

drop policy if exists "keep-alive read"   on public.keep_alive;
drop policy if exists "keep-alive insert" on public.keep_alive;
drop policy if exists "keep-alive update" on public.keep_alive;
create policy "keep-alive read"   on public.keep_alive for select to anon using (id = 1);
create policy "keep-alive insert" on public.keep_alive for insert to anon with check (id = 1);
create policy "keep-alive update" on public.keep_alive for update to anon using (id = 1) with check (id = 1);
