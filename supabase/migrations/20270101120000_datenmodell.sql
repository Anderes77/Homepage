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