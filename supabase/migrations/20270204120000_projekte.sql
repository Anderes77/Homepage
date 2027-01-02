-- Etappe 15: Bereich Projekte
-- Datei: supabase/migrations/20270204120000_projekte.sql

-- 1) Projekt-Angaben: eine Zeile je Eintrag im Bereich „projekte“ ----------------
create table public.project_details (
  entry_id uuid primary key references public.entries (id) on delete cascade,
  tool text not null default 'app_inventor'
    check (tool in ('app_inventor', 'web', 'sonstiges')),
  status text not null default 'in_arbeit'
    check (status in ('fertig', 'in_arbeit', 'pausiert', 'idee')),
  started_on date,
  finished_on date,
  link_url text check (link_url ~ '^https://'),          -- Webseite oder App ansehen
  repo_url text check (repo_url ~ '^https://'),          -- Quellcode, z. B. GitHub
  download_url text check (download_url ~ '^https://'),  -- Download, wird als QR-Code gezeigt
  updated_at timestamptz not null default now(),
  check (finished_on is null or started_on is null or finished_on >= started_on)
);
create trigger project_details_updated_at before update on public.project_details
  for each row execute function private.set_updated_at();

-- 2) Weitere Fotos zu einem Eintrag (alle Bereiche, z. B. Screenshots) ----------
-- Dateien liegen wie das Titelbild unter <bereich>/<eintrag-id>/…jpg
create table public.entry_photos (
  id uuid primary key default gen_random_uuid(),
  entry_id uuid not null references public.entries (id) on delete cascade,
  path text not null unique check (path ~ '^[a-z0-9-]+/[0-9a-f-]{36}/[^/]+\.jpg$'),
  caption text not null default '' check (char_length(caption) <= 200),
  sort smallint not null default 0,
  created_at timestamptz not null default now()
);
create index entry_photos_entry_idx on public.entry_photos (entry_id, sort);

alter table public.project_details enable row level security;
alter table public.entry_photos enable row level security;
grant select, insert, update, delete on public.project_details, public.entry_photos to authenticated;

-- Sichtbar, wenn der Eintrag sichtbar ist (die Regel von entries greift im exists mit)
create policy "project_details_select" on public.project_details
  for select to authenticated
  using (exists (select 1 from public.entries e where e.id = entry_id));
create policy "project_details_admin_write" on public.project_details
  for all to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));

create policy "entry_photos_select" on public.entry_photos
  for select to authenticated
  using (exists (select 1 from public.entries e where e.id = entry_id));
create policy "entry_photos_admin_write" on public.entry_photos
  for all to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));
