-- Louisiana Harvest Tracker — migration 002: user accounts (email/password)
-- Run in the Supabase SQL Editor AFTER 001_schema.sql.
-- Auth: Supabase Auth email/password. Email confirmation stays OFF until
-- Resend custom SMTP is configured (domain registered + verified); the app
-- works with confirmation off and keeps working when confirmation is
-- flipped on later. Password reset also only sends once Resend is live —
-- until then Ian resets forgotten passwords by hand in the dashboard.
-- Board stays public-read; sign-in only gates adding hunts. Owners can
-- edit/delete their own hunts. Legacy hunts (owner_id NULL, e.g. Doug's
-- seeded Nov 26 hunt) are readable by everyone and editable by nobody.

-- ------------------------------------------------------------------ owners
-- Who logged the hunt
alter table hunts add column owner_id uuid references auth.users(id);
create index hunts_owner_idx on hunts (owner_id);

-- Soft link from a participant to an account (nullable: guests stay free-text)
alter table hunt_participants add column user_id uuid references auth.users(id);
create index hunt_participants_user_idx on hunt_participants (user_id);

-- ------------------------------------------------- display-name profiles
create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  created_at timestamptz default now() not null
);
alter table profiles enable row level security;

create policy "Public read profiles" on profiles
  for select using (true);
create policy "Users can create their own profile" on profiles
  for insert with check (id = auth.uid());
create policy "Users can update their own profile" on profiles
  for update using (id = auth.uid()) with check (id = auth.uid());

-- ------------------------------------------------------------------ hunts
-- Public read stays; insert/update/delete become owner-only
drop policy "Public insert" on hunts;
create policy "Signed-in users can log hunts" on hunts
  for insert with check (auth.uid() is not null and owner_id = auth.uid());
create policy "Owners can edit their hunts" on hunts
  for update using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy "Owners can delete their hunts" on hunts
  for delete using (owner_id = auth.uid());

-- ---------------------------------------------------------- participants
-- Ownership checked through the parent hunt
drop policy "Public insert" on hunt_participants;
create policy "Hunt owner can add participants" on hunt_participants
  for insert with check (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid()));
create policy "Hunt owner can update participants" on hunt_participants
  for update using (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid()))
  with check (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid()));
create policy "Hunt owner can delete participants" on hunt_participants
  for delete using (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid()));

-- --------------------------------------------------------------- species
-- Same shape as participants
drop policy "Public insert" on hunt_species;
create policy "Hunt owner can add species" on hunt_species
  for insert with check (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid()));
create policy "Hunt owner can update species" on hunt_species
  for update using (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid()))
  with check (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid()));
create policy "Hunt owner can delete species" on hunt_species
  for delete using (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid()));

-- ------------------------------------------------------- photo storage
-- Uploads become authenticated-only; public read of photos stays so the
-- board and the book can show them.
drop policy "Public upload photos" on storage.objects;
create policy "Signed-in users can upload photos" on storage.objects
  for insert with check (bucket_id = 'hunt-photos' and auth.role() = 'authenticated');
