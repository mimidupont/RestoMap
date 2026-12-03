-- Run this once in Supabase: SQL Editor -> New query -> paste -> Run.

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

create policy "signed-in users can read"   on public.restaurants for select to authenticated using (true);
create policy "signed-in users can insert" on public.restaurants for insert to authenticated with check (true);
create policy "signed-in users can update" on public.restaurants for update to authenticated using (true) with check (true);
create policy "signed-in users can delete" on public.restaurants for delete to authenticated using (true);

-- Live updates between your two phones.
alter publication supabase_realtime add table public.restaurants;
