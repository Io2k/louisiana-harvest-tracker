# Louisiana Harvest Tracker

Real, live version of the Harvest Tracker — same design as the mock-up, but
hunts save to Supabase and load from the database on every visit.

## Live

- App: https://harvest.applifyhq.com (Cloudflare Pages,
  auto-deploys from GitHub `main`)
- GitHub: Io2k/louisiana-harvest-tracker
- Supabase project: `louisiana-harvest-tracker` (ref `wmqvzljpaydydidnvvbe`)
- Supabase URL: https://wmqvzljpaydydidnvvbe.supabase.co

## Files

- `index.html` — the whole app. One static file, no build step. Supabase JS v2
  via CDN, same pattern as Mana Radar.
- `log.html` — the Log a Hunt page (create-only); `hunt.html` — one hunt's
  detail page + owner edit form; `signup.html` — account creation;
  `blinds.html` — Blinds (hunting crews): create/join by code, crew page
  with shared hunts, per-blind stats and leaderboard, member list.
- `profile.html` — Profile page: optional hunter profile (display name,
  hometown, home zone, years hunting, home blind/club, up to 3 favorite
  species, a short bio, two privacy toggles), a live "How others see you"
  preview, a My Blinds card (owned blinds show the join code + Copy /
  Regenerate, member blinds show Leave), and personal season stats.
  `supabase/007_profile_fields.sql` — the profile-fields migration (run
  after 006): adds the profile columns; no new GRANTs needed.
- `supabase/006_blinds.sql` — Blinds migration (run after 005): `blinds`,
  `blind_members`, `hunt_blinds` tables, RLS (members-only reads, joins only
  via the `join_blind(code)` SECURITY DEFINER function), a new hunts SELECT
  policy so blind members can read shared hunts, and the same admin
  exception for Ian. Each hunt has two independent visibility switches —
  the `is_public` flag and a `hunt_blinds` link — so a hunt can be Private,
  Blind-only, Public-only, or Blind + Public (default Private).
- `supabase/001_schema.sql` — the database setup: `hunts`,
  `hunt_participants`, `hunt_species`, RLS (public read + public insert,
  append-only), the public `hunt-photos` storage bucket, and the seed of
  Doug Summerlin's Nov 26 morning haul (3 BW teal, 2 GW teal, 1 wood duck,
  1 shoveler, 2 scaup).
- `supabase/002_accounts.sql` — v2 accounts migration (run after 001):
  `hunts.owner_id`, `hunt_participants.user_id`, `profiles` table; RLS
  becomes owner-only insert/edit/delete (participants/species checked
  through the parent hunt); photo uploads become authenticated-only
  (public read stays). Legacy hunts with `owner_id` NULL stay readable
  and uneditable.
- `plans/v2-accounts-export-book.md` — the v2 design plan (accounts,
  export, season book, Lulu handoff).

## How it works

- **Log a hunt:** date, shoot time, location/blind, zone, hunters (chips +
  quick-add), 12 Louisiana species tap counters, optional photo, notes.
- **Photo:** tap "Add a photo" — on a phone it offers the camera. Images only,
  under 5 MB. On save the photo uploads FIRST to the `hunt-photos` bucket at
  `hunts/<user-id>/<random-uuid>/<timestamp>-<filename>`, then the hunt row is inserted
  with the photo's public URL, then participants and species rows. No photo
  picked means `photo_url` stays null. The photo shows on the hunt's card in
  the history list.
- **Accounts (v2):** Supabase Auth email/password. Sign-up / sign-in in the
  header; the log form is disabled until signed in, the board stays public
  to read. Email confirmation stays OFF in the dashboard until Resend custom
  SMTP is configured (domain registered + verified) — with confirmation off,
  sign-up signs the user straight in; when confirmation is flipped on later,
  sign-up asks the user to confirm by email first, and the same code handles
  both. "Forgot password" calls `resetPasswordForEmail` — it only actually
  sends once Resend is live; until then Ian resets passwords by hand in the
  dashboard. First sign-in creates a `profiles` row (display name from the
  account, or asked once). The signed-in user's name is pre-added as a
  hunter chip. Owners can edit/delete their own hunts (Edit button opens
  the form prefilled; Delete asks first). Doug's seeded hunt has no owner,
  so it stays readable and uneditable.
- **Profile:** every signed-in hunter gets a profile page — display name,
  hometown, home zone, years hunting, home blind/club, up to 3 favorite
  species, a short bio, all optional; a live "How others see you" preview;
  a My Blinds card; personal season stats. Two privacy toggles, app-level
  only (not RLS — the profiles table stays public-read): "Show me on the
  public leaderboard" (on by default; opted-out hunters are left off the
  public board) and "Let blind members see my private-season totals" (off
  by default; stored now, no per-person totals view exists yet to gate).
  A blank display name falls back to the account name / email prefix, the
  same silent default the other pages use. Profile fields live in
  `supabase/007_profile_fields.sql`.
- **What's New:** a dismissible box directly under the hero on the main
  page announces new features (first up: Blinds, with the four visibility
  options). Dismissal is remembered per browser in localStorage under the
  update id (`blinds-launch`), so a future update with a new id shows again.
- **Weather:** a section directly under the hero shows Today and Tomorrow
  forecasts (low → high, sunrise + shooting light, precip chance, wind,
  a blind call, and a rain/fog/sun effect per side) for the visitor's own
  location, fetched live from Open-Meteo (free, no key, no backend). A
  "Display Weather" switch sits beside the heading, on by default; the
  site asks the browser for location on load. If the hunter says no, no
  weather is shown at all and the switch flips off; flipping it back on
  asks for location again (a browser that remembers the denial auto-denies,
  and a hint explains how to allow Location in Safari settings). If the
  forecast fetch itself fails, the whole section hides. Choice is
  remembered per browser in localStorage (`weather-display`).
- **Export (v2):** "Export CSV" / "Export JSON" in the history card header,
  built entirely in the browser (Blob + temporary download link, no server).
  CSV is one row per hunt with species as columns; JSON is the full nested
  backup (participants, species, photo URL, ids). A scope picker offers
  "Whole group log" (default) or "My hunts" (signed-in only). Export follows
  the season picker; filenames like
  `harvest-tracker-2026-27-my-hunts.csv`. Photos are URLs only, no zip.
- **Season book (v2):** "Make the season book" opens a book view built from
  the same season-filtered data — cover (season, totals, top species, best
  photo), season summary (totals, species breakdown, leaderboard, best day),
  one page per hunt in date order, closing "season's best" page. A checkbox
  "Only hunts I was in" filters to the signed-in user's hunts. "Print /
  Save as PDF" calls `window.print()` with print CSS (US Letter, one hunt
  per page). Photos load eager so they print.
- **Printed book via Lulu (v2, no API ordering):** the hunter ordering the
  book pays for it — there is no Lulu API integration, no backend, and no
  Lulu account on Ian's side. The app hands the buyer TWO print-ready
  PDFs: the **interior** ("Print / Save as PDF" in the book view) and the
  **cover** ("Save cover as PDF" — one US Letter page with the title,
  season, and the season's best photo). The buyer downloads both PDFs,
  uploads them at https://www.lulu.com, and orders with their own Lulu
  account and card.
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
