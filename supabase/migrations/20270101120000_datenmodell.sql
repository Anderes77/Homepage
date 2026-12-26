-- Etappe 8: Datenmodell, Gruppen und Regeln
-- Datei: supabase/migrations/20270101120000_datenmodell.sql

-- 1) Schema für Hilfsfunktionen, nicht über die API erreichbar
create schema if not exists private;
grant usage on schema private to authenticated;

-- 2) Tabellen ---------------------------------------------------------------

-- Öffentliche Profildaten (Falle 3): nur der Anzeigename, die E-Mail bleibt in auth.users
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 40),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Admins in eigener Tabelle, die kein Gast ändern kann (Falle 2)
create table public.admins (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

-- Gruppen, z. B. Familie und Freunde
create table public.groups (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9-]+$'),
  name text not null,
  created_at timestamptz not null default now()
);

-- Wer gehört zu welcher Gruppe
create table public.memberships (
  user_id uuid not null references auth.users (id) on delete cascade,
  group_id uuid not null references public.groups (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, group_id)
);
create index memberships_group_idx on public.memberships (group_id);

-- Die fünf Bereiche der Seite
create table public.sections (
  id text primary key check (id ~ '^[a-z0-9-]+$'),
  title text not null,
  sort smallint not null default 0
);

-- Welche Gruppe sieht welchen Bereich
create table public.section_access (
  section_id text not null references public.sections (id) on delete cascade,
  group_id uuid not null references public.groups (id) on delete cascade,
  primary key (section_id, group_id)
);
create index section_access_group_idx on public.section_access (group_id);

-- 3) Hilfsfunktionen (Falle 4: security definer, fester search_path) --------

create function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.admins a where a.user_id = (select auth.uid())
  );
$$;

-- Ist die Person in irgendeiner Gruppe? (Falle 1: angemeldet allein reicht nicht)
create function private.is_member()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.memberships m where m.user_id = (select auth.uid())
  );
$$;

create function private.is_member_of(p_group uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.memberships m
    where m.user_id = (select auth.uid()) and m.group_id = p_group
  );
$$;

create function private.can_see_section(p_section text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.is_admin() or exists (
    select 1
    from public.section_access sa
    join public.memberships m on m.group_id = sa.group_id
    where sa.section_id = p_section
      and m.user_id = (select auth.uid())
  );
$$;

revoke execute on all functions in schema private from public, anon;
grant execute on all functions in schema private to authenticated;

-- 4) RLS einschalten (ist bei euch automatisch an, schadet aber nicht) ------
alter table public.profiles enable row level security;
alter table public.admins enable row level security;
alter table public.groups enable row level security;
alter table public.memberships enable row level security;
alter table public.sections enable row level security;
alter table public.section_access enable row level security;

-- 5) Rechte: nur angemeldete Nutzer, anon bekommt nichts --------------------
grant select on public.profiles to authenticated;
grant insert (id, display_name) on public.profiles to authenticated;
grant update (display_name) on public.profiles to authenticated;   -- nur diese Spalte (Falle 3)
grant select on public.admins to authenticated;
grant select, insert, update, delete on public.groups to authenticated;
grant select, insert, delete on public.memberships to authenticated;
grant select, insert, update, delete on public.sections to authenticated;
grant select, insert, delete on public.section_access to authenticated;

-- 6) Policies ---------------------------------------------------------------

-- profiles: Mitglieder sehen Anzeigenamen, jeder pflegt nur das eigene Profil
create policy "profiles_select_members" on public.profiles
  for select to authenticated
  using ((select private.is_member()) or id = (select auth.uid()) or (select private.is_admin()));
create policy "profiles_insert_own" on public.profiles
  for insert to authenticated
  with check (id = (select auth.uid()));
create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- admins: man sieht nur, ob man selbst Admin ist; schreiben kann niemand über die API
create policy "admins_select_own" on public.admins
  for select to authenticated
  using (user_id = (select auth.uid()));

-- groups: Mitglieder sehen ihre Gruppen, Admins alles
create policy "groups_select" on public.groups
  for select to authenticated
  using ((select private.is_admin()) or private.is_member_of(id));
create policy "groups_admin_write" on public.groups
  for all to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

-- memberships: eigene Mitgliedschaften lesen, nur Admins tragen ein oder aus
create policy "memberships_select" on public.memberships
  for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_admin()));
create policy "memberships_admin_insert" on public.memberships
  for insert to authenticated
  with check ((select private.is_admin()));
create policy "memberships_admin_delete" on public.memberships
  for delete to authenticated
  using ((select private.is_admin()));

-- sections: jeder sieht die Bereiche, die er sehen darf
create policy "sections_select" on public.sections
  for select to authenticated
  using (private.can_see_section(id));
create policy "sections_admin_write" on public.sections
  for all to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

-- section_access: nur Admins
create policy "section_access_admin" on public.section_access
  for all to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

  -- 7) Startdaten -------------------------------------------------------------
insert into public.sections (id, title, sort) values
  ('projekte', 'Projekte', 1),
  ('bogen', 'Bogen und Blasrohr', 2),
  ('twitch', 'Twitch', 3),
  ('gaming', 'PC-Gaming', 4),
  ('reisen', 'Reisen', 5);

insert into public.groups (slug, name) values
  ('familie', 'Familie'),
  ('freunde', 'Freunde');

-- Familie sieht alles, Freunde zunächst alles außer Reisen (später im Admin-Bereich änderbar)
insert into public.section_access (section_id, group_id)
select s.id, g.id from public.sections s cross join public.groups g
where g.slug = 'familie' or s.id <> 'reisen';