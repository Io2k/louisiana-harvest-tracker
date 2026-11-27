-- Louisiana Harvest Tracker — Supabase schema
-- Run in the Supabase SQL Editor (project: louisiana-harvest-tracker).
-- Tables are public read + public insert (append-only), same pattern as Mana Radar.
-- Photos live in the public "hunt-photos" storage bucket; the app uploads the
-- photo first, then inserts the hunt row with the photo's public URL.

-- ---------------------------------------------------------------- hunts
create table hunts (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz default now() not null,
  hunt_date date not null,
  location text,
  time_of_day text,              -- Morning / Evening
  zone text,
  notes text,
  photo_url text                 -- public URL of the hunt photo (nullable)
);

-- ------------------------------------------------------- participants
create table hunt_participants (
  id uuid primary key default gen_random_uuid(),
  hunt_id uuid not null references hunts (id) on delete cascade,
  hunter_name text not null
);

-- ------------------------------------------------------- species counts
-- species is one of the 12 ids from the app:
-- mallard, wood, bwteal, gwteal, gadwall, wigeon, pintail, shoveler,
-- mottled, scaup, ringneck, other
create table hunt_species (
  id uuid primary key default gen_random_uuid(),
  hunt_id uuid not null references hunts (id) on delete cascade,
  species text not null,
  count int not null default 0 check (count >= 0)
);

create index hunt_participants_hunt_idx on hunt_participants (hunt_id);
create index hunt_species_hunt_idx on hunt_species (hunt_id);
create index hunts_date_idx on hunts (hunt_date desc);

-- ------------------------------------------------------------------ RLS
alter table hunts enable row level security;
alter table hunt_participants enable row level security;
alter table hunt_species enable row level security;

create policy "Public read" on hunts
  for select using (true);
create policy "Public insert" on hunts
  for insert with check (true);

create policy "Public read" on hunt_participants
  for select using (true);
create policy "Public insert" on hunt_participants
  for insert with check (true);

create policy "Public read" on hunt_species
  for select using (true);
create policy "Public insert" on hunt_species
  for insert with check (true);

-- ------------------------------------------------- photo storage bucket
insert into storage.buckets (id, name, public)
values ('hunt-photos', 'hunt-photos', true);

create policy "Public read photos" on storage.objects
  for select using (bucket_id = 'hunt-photos');
create policy "Public upload photos" on storage.objects
  for insert with check (bucket_id = 'hunt-photos');

-- --------------------------------------- seed: Doug's Nov 26 morning haul
-- Real history from the group chat: 3 blue-winged teal, 2 green-winged teal,
-- 1 wood duck, 1 shoveler, 2 scaup. No location was stated, so it stays blank.
do $$
declare
  hunt_uuid uuid := 'a1111111-1111-4111-8111-111111111111';
begin
  insert into hunts (id, hunt_date, time_of_day, notes)
  values (hunt_uuid, '2026-11-26', 'Morning', 'Seeded from the group chat.');
  insert into hunt_participants (hunt_id, hunter_name)
  values (hunt_uuid, 'Doug Summerlin');
  insert into hunt_species (hunt_id, species, count) values
    (hunt_uuid, 'bwteal', 3),
    (hunt_uuid, 'gwteal', 2),
    (hunt_uuid, 'wood', 1),
    (hunt_uuid, 'shoveler', 1),
    (hunt_uuid, 'scaup', 2);
end $$;
