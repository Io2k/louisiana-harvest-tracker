-- Louisiana Harvest Tracker — migration 007: profile fields
-- Run in the Supabase SQL Editor AFTER 006_blinds.sql.
-- Adds the optional profile fields shown on the new /profile page.
-- Every field is optional (nullable / defaulted) — a profile works fine
-- with only display_name filled in, exactly as before.
-- Field shapes follow the approved mock-up (profile-page-mock-up):
-- home_zone and years_hunting store the select's string values
-- ('West Zone', '10+ years', ...), so both are text, not enums or ints.
-- Privacy defaults also follow the mock-up: 'Show me on the public
-- leaderboard' ON, 'Let blind members see my private-season totals' OFF.
-- No new GRANTs needed: profiles already grants select/insert/update/
-- delete to anon, authenticated from migration 002 (and the 002 GRANTs
-- were run by hand in Nov 2026). RLS on profiles is unchanged: public
-- read + own-row write. The two privacy toggles are APP-LEVEL only:
-- they gate what the app displays to other hunters (the public
-- leaderboard, blind-member totals); they are NOT per-column RLS, so the
-- raw values stay readable through the public profiles read policy.
alter table profiles add column if not exists hometown text;
alter table profiles add column if not exists home_zone text;
alter table profiles add column if not exists years_hunting text;
alter table profiles add column if not exists home_blind text;
alter table profiles add column if not exists favorite_species text[] not null default '{}';
alter table profiles add column if not exists bio text;
alter table profiles add column if not exists show_on_leaderboard boolean not null default true;
alter table profiles add column if not exists share_private_totals boolean not null default false;
