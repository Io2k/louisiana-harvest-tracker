-- Louisiana Harvest Tracker — migration 004: up to 3 photos per hunt
-- Run in the Supabase SQL Editor AFTER 003_admin_edit.sql.
-- Photos move from a single photo_url column to a photo_urls text array
-- (max 3, enforced by the app). The old photo_url column stays in place
-- for history; the app stops writing it and reads photo_urls instead,
-- falling back to photo_url for any row this backfill misses.
-- No RLS changes: the existing hunts row policies (owner/admin update,
-- public read) already cover the new column.

alter table hunts add column photo_urls text[] not null default '{}';

update hunts
  set photo_urls = array[photo_url]
  where photo_url is not null and photo_url <> '';
