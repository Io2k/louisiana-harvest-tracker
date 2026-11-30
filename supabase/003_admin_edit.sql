-- Louisiana Harvest Tracker — migration 003: app admin can edit any hunt
-- Run in the Supabase SQL Editor AFTER 002_accounts.sql.
-- Problem: migration 002 made hunts owner-only, and legacy hunts
-- (owner_id NULL, e.g. Doug's seeded Nov 26 hunt) are editable by nobody.
-- Fix: the app admin (Ian, ianoliver2k@gmail.com) can edit/delete any hunt
-- and its participants/species rows. Ownership itself never changes —
-- the edit flow updates the hunt row and replaces its child rows in place.
-- Regular owners keep exactly the access 002 gave them.

-- ------------------------------------------------------------------ hunts
drop policy "Owners can edit their hunts" on hunts;
create policy "Owners can edit their hunts" on hunts
  for update using (owner_id = auth.uid() or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com')
  with check (owner_id = auth.uid() or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');
drop policy "Owners can delete their hunts" on hunts;
create policy "Owners can delete their hunts" on hunts
  for delete using (owner_id = auth.uid() or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');

-- ---------------------------------------------------------- participants
drop policy "Hunt owner can add participants" on hunt_participants;
create policy "Hunt owner can add participants" on hunt_participants
  for insert with check (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid())
    or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');
drop policy "Hunt owner can update participants" on hunt_participants;
create policy "Hunt owner can update participants" on hunt_participants
  for update using (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid())
    or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com')
  with check (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid())
    or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');
drop policy "Hunt owner can delete participants" on hunt_participants;
create policy "Hunt owner can delete participants" on hunt_participants
  for delete using (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid())
    or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');

-- --------------------------------------------------------------- species
drop policy "Hunt owner can add species" on hunt_species;
create policy "Hunt owner can add species" on hunt_species
  for insert with check (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid())
    or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');
drop policy "Hunt owner can update species" on hunt_species;
create policy "Hunt owner can update species" on hunt_species
  for update using (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid())
    or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com')
  with check (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid())
    or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');
drop policy "Hunt owner can delete species" on hunt_species;
create policy "Hunt owner can delete species" on hunt_species
  for delete using (exists (
    select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid())
    or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');
