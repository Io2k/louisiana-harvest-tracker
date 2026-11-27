# Louisiana Harvest Tracker

Real, live version of the Harvest Tracker — same design as the mock-up, but
hunts save to Supabase and load from the database on every visit.

## Live

- App: Cloudflare Pages (project to be created by the parent agent)
- Supabase project: `louisiana-harvest-tracker` (ref `wmqvzljpaydydidnvvbe`)
- Supabase URL: https://wmqvzljpaydydidnvvbe.supabase.co

## Files

- `index.html` — the whole app. One static file, no build step. Supabase JS v2
  via CDN, same pattern as Mana Radar.
- `supabase/001_schema.sql` — the database setup: `hunts`,
  `hunt_participants`, `hunt_species`, RLS (public read + public insert,
  append-only), the public `hunt-photos` storage bucket, and the seed of
  Doug Summerlin's Nov 26 morning haul (3 BW teal, 2 GW teal, 1 wood duck,
  1 shoveler, 2 scaup).

## How it works

- **Log a hunt:** date, shoot time, location/blind, zone, hunters (chips +
  quick-add), 12 Louisiana species tap counters, optional photo, notes.
- **Photo:** tap "Add a photo" — on a phone it offers the camera. Images only,
  under 5 MB. On save the photo uploads FIRST to the `hunt-photos` bucket at
  `hunts/<random-uuid>/<timestamp>-<filename>`, then the hunt row is inserted
  with the photo's public URL, then participants and species rows. No photo
  picked means `photo_url` stays null. The photo shows on the hunt's card in
  the history list.
- **Views:** everything on the page (hero stats, history, species breakdown,
  hunter leaderboard, group-limit bar) is computed from live database rows.
  Nothing is hardcoded — the seed data lives in the database, not the page.
- **Seasons:** the season picker filters all views by date range (2026–27:
  Sep 2026–Mar 2027; 2025–26: Sep 2025–Mar 2026; Teal Season 2026: Sep 2026).
- **Group limit:** 6 birds per hunter per day; the bar turns into a warning
  when the party's total goes over.

## Deploy

Static site, no build step. Pushes to `main` auto-deploy via Cloudflare Pages
once the project is linked (parent handles GitHub + Cloudflare).

## Credentials

The Supabase URL and anon (public) key are embedded in `index.html` — that is
the public client key, same as Mana Radar. The database password is NOT in
this repo; it lives in `~/workspace/projects/harvest-tracker-supabase.env`
(600 perms) alongside the keys.
