-- Louisiana Harvest Tracker — migration 005: Public / Private hunts
-- Run in the Supabase SQL Editor AFTER 004_multi_photo.sql.
-- Every hunt gets is_public (default false = private). The column default
-- makes ALL existing hunts private the moment this runs — that is the
-- required switch; no separate UPDATE is needed.
-- The main page becomes the public board: it only ever shows public hunts.
-- Owners still see their own private hunts; the app admin sees everything.
-- RLS: the old "Public read" policies leaked private hunts, so they are
-- replaced with visibility-aware select policies (multiple permissive
-- SELECT policies on one table combine with OR). Write policies from
-- 002/003 are untouched.
-- Note: the hunt-photos storage bucket stays public-read. Photo URLs
-- contain unguessable UUIDs, so a private hunt's photos are only reachable
-- by someone who already has the URL; that is accepted.

alter table hunts add column is_public boolean not null default false;
create index hunts_is_public_idx on hunts (is_public);

-- ------------------------------------------------------------------ hunts
drop policy "Public read" on hunts;
create policy "Public hunts readable by everyone" on hunts
  for select using (is_public = true);
create policy "Owners can read their own hunts" on hunts
  for select using (owner_id = auth.uid());
create policy "Admin can read all hunts" on hunts
  for select using ((auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');

-- ---------------------------------------------------------- participants
drop policy "Public read" on hunt_participants;
create policy "Participants of visible hunts readable" on hunt_participants
  for select using (exists (
    select 1 from hunts where hunts.id = hunt_id and (hunts.is_public = true or hunts.owner_id = auth.uid() or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com')));

-- --------------------------------------------------------------- species
drop policy "Public read" on hunt_species;
create policy "Species of visible hunts readable" on hunt_species
  for select using (exists (
    select 1 from hunts where hunts.id = hunt_id and (hunts.is_public = true or hunts.owner_id = auth.uid() or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com')));
