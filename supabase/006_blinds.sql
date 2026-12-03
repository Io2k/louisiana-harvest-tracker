-- Louisiana Harvest Tracker — migration 006: Blinds (hunting crews)
-- Run in the Supabase SQL Editor AFTER 005_public_private.sql.
-- A Blind is a named, invite-only crew. Members join with a short code
-- (via the join_blind() function — never by writing blind_members
-- directly, so nobody can list blinds they don't belong to).
-- Each hunt has two independent visibility switches: the existing
-- is_public flag (public board) and a hunt_blinds link (shared with a
-- blind). Both off = Private. Both on = Blind + Public.
-- RLS note: policies must not reference each other in a cycle (Postgres
-- raises "infinite recursion detected in policy" for that). The
-- is_blind_member() SECURITY DEFINER helper does the membership check
-- without RLS, so no policy ever queries blind_members directly, and no
-- hunt_blinds policy ever queries hunts for reads. The policy graph is
-- a DAG: hunts -> hunt_blinds -> is_blind_member(), and blind_members
-- policies only ever query blinds.
-- GRANTs are included here (migrations 001/002 omitted them and the
-- tables were unreachable until the grants were run by hand).

-- ------------------------------------------------------------------ tables
create table blinds (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz default now() not null,
  name text not null,                       -- "Saturday Crew"
  code text not null unique,                -- short join code, e.g. 'DUCK-7Q2'
  description text,                         -- optional, one line
  owner_id uuid not null references auth.users(id)
);
create index blinds_code_idx on blinds (code);
create index blinds_owner_idx on blinds (owner_id);

-- Membership: who belongs to which blind
create table blind_members (
  id uuid primary key default gen_random_uuid(),
  blind_id uuid not null references blinds (id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member',      -- 'owner' or 'member'
  joined_at timestamptz default now() not null,
  unique (blind_id, user_id)
);
create index blind_members_blind_idx on blind_members (blind_id);
create index blind_members_user_idx on blind_members (user_id);

-- Which hunts are shared to which blinds (many-to-many).
-- One hunt can be shared to several blinds; one blind holds many hunts.
create table hunt_blinds (
  hunt_id uuid not null references hunts (id) on delete cascade,
  blind_id uuid not null references blinds (id) on delete cascade,
  shared_at timestamptz default now() not null,
  primary key (hunt_id, blind_id)
);
create index hunt_blinds_blind_idx on hunt_blinds (blind_id);

-- ------------------------------------------------- membership helper
-- SECURITY DEFINER so RLS policies can check membership without
-- querying blind_members (which would recurse). auth.uid() still reads
-- the caller's JWT inside a SECURITY DEFINER function.
create or replace function is_blind_member(p_blind_id uuid)
returns boolean
language sql security definer stable set search_path = public as $$
  select exists (
    select 1 from blind_members
    where blind_id = p_blind_id and user_id = auth.uid()
  );
$$;

-- ------------------------------------------------------------------ blinds
alter table blinds enable row level security;

create policy "Blind members can read their blind" on blinds
  for select using (is_blind_member(id) or owner_id = auth.uid() or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');
create policy "Signed-in users can create a blind" on blinds
  for insert with check (auth.uid() is not null and owner_id = auth.uid());
create policy "Blind owner or admin can update" on blinds
  for update using (owner_id = auth.uid() or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com')
  with check (owner_id = auth.uid() or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');
create policy "Blind owner or admin can delete" on blinds
  for delete using (owner_id = auth.uid() or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');

-- ---------------------------------------------------------- blind_members
alter table blind_members enable row level security;

create policy "Blind members can read the member list" on blind_members
  for select using (is_blind_member(blind_id) or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');
-- Direct inserts are only for the owner row created together with the
-- blind. Joining goes through join_blind() below (SECURITY DEFINER, so
-- it bypasses RLS); the app must never insert member rows directly.
create policy "Blind owner can add their own owner row" on blind_members
  for insert with check (user_id = auth.uid() and role = 'owner' and exists (
    select 1 from blinds where blinds.id = blind_id and blinds.owner_id = auth.uid()));
create policy "Members can leave, owners and admin can remove" on blind_members
  for delete using (user_id = auth.uid() or exists (
    select 1 from blinds where blinds.id = blind_id and blinds.owner_id = auth.uid())
    or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');

-- ------------------------------------------------------------ hunt_blinds
alter table hunt_blinds enable row level security;

create policy "Blind members can read hunt links" on hunt_blinds
  for select using (is_blind_member(blind_id) or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');
create policy "Hunt owner can share to a blind they belong to" on hunt_blinds
  for insert with check (
    (exists (select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid())
     and is_blind_member(blind_id))
    or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');
create policy "Hunt owner, blind owner or admin can unshare" on hunt_blinds
  for delete using (
    exists (select 1 from hunts where hunts.id = hunt_id and hunts.owner_id = auth.uid())
    or exists (select 1 from blinds where blinds.id = blind_id and blinds.owner_id = auth.uid())
    or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com');

-- ------------------------------------------------------------------ hunts
-- Blind members can read hunts shared to their blind. The existing
-- policies (public / owner / admin) stay exactly as they are.
create policy "Blind members can read shared hunts" on hunts
  for select using (exists (
    select 1 from hunt_blinds hb
    where hb.hunt_id = hunts.id and is_blind_member(hb.blind_id)));

-- ---------------------------------------------------------- participants
drop policy "Participants of visible hunts readable" on hunt_participants;
create policy "Participants of visible hunts readable" on hunt_participants
  for select using (exists (
    select 1 from hunts where hunts.id = hunt_id and (hunts.is_public = true or hunts.owner_id = auth.uid() or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com' or exists (
      select 1 from hunt_blinds hb where hb.hunt_id = hunts.id and is_blind_member(hb.blind_id)))));

-- --------------------------------------------------------------- species
drop policy "Species of visible hunts readable" on hunt_species;
create policy "Species of visible hunts readable" on hunt_species
  for select using (exists (
    select 1 from hunts where hunts.id = hunt_id and (hunts.is_public = true or hunts.owner_id = auth.uid() or (auth.jwt() ->> 'email') = 'ianoliver2k@gmail.com' or exists (
      select 1 from hunt_blinds hb where hb.hunt_id = hunts.id and is_blind_member(hb.blind_id)))));

-- ------------------------------------------------------------ join_blind
-- Called as: select join_blind('DUCK-7Q2')
-- Returns the blind's id and name on success, raises an error on a bad
-- code. SECURITY DEFINER lets it check the code without exposing the
-- blinds table. The code match ignores dashes, so 'DUCK7Q2' and
-- 'DUCK-7Q2' both join the same blind.
create or replace function join_blind(p_code text)
returns table (blind_id uuid, blind_name text)
language plpgsql security definer set search_path = public as $$
-- The OUT parameters are named blind_id / blind_name, which collide with
-- the blind_members columns in the ON CONFLICT target below; without this
-- directive Postgres raises: column reference "blind_id" is ambiguous.
-- (Found Dec 3, 2026 when Ian's first real join failed on that error.)
#variable_conflict use_column
declare
  b blinds%rowtype;
  clean_code text := regexp_replace(upper(trim(p_code)), '-', '', 'g');
begin
  select * into b from blinds
  where regexp_replace(code, '-', '', 'g') = clean_code;
  if not found then raise exception 'No blind with that code'; end if;
  insert into blind_members (blind_id, user_id, role)
  values (b.id, auth.uid(), 'member')
  on conflict (blind_id, user_id) do nothing;
  return query select b.id, b.name;
end $$;

-- ------------------------------------------------------------------ grants
-- (001/002 shipped without these and the tables were unreachable until
-- the grants were run by hand — include them here.)
grant select, insert, update, delete on public.blinds, public.blind_members, public.hunt_blinds to anon, authenticated;
grant execute on function public.is_blind_member(uuid) to anon, authenticated;
grant execute on function public.join_blind(text) to anon, authenticated;
