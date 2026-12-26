-- Etappe 10: Inhalte verwalten und Fotos
-- Datei: supabase/migrations/20270110120000_inhalte.sql

-- 1) Einträge für alle Bereiche ------------------------------------------------
create table public.entries (
  id uuid primary key default gen_random_uuid(),
  section_id text not null references public.sections (id),
  title text not null check (char_length(title) between 1 and 120),
  body text not null default '',
  entry_date date,
  cover_path text,                             -- Pfad im Bucket „fotos“
  status text not null default 'draft' check (status in ('draft', 'published')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index entries_section_idx on public.entries (section_id, status, entry_date desc);

-- updated_at automatisch setzen
create function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;
create trigger entries_updated_at before update on public.entries
  for each row execute function private.set_updated_at();

alter table public.entries enable row level security;
grant select, insert, update, delete on public.entries to authenticated;

-- Gäste: nur veröffentlichte Einträge aus Bereichen, die ihre Gruppe sieht
create policy "entries_select" on public.entries
  for select to authenticated
  using (
    (select private.is_admin())
    or (status = 'published' and private.can_see_section(section_id))
  );
-- Schreiben nur Admins
create policy "entries_admin_insert" on public.entries
  for insert to authenticated with check ((select private.is_admin()));
create policy "entries_admin_update" on public.entries
  for update to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "entries_admin_delete" on public.entries
  for delete to authenticated using ((select private.is_admin()));

-- 2) Fotos im privaten Bucket „fotos“ ------------------------------------------
-- Pfad immer: <bereich>/<eintrag-id>/<datei>.jpg, z. B. reisen/3f2a…/1.jpg
-- Den Bucket legt ihr im Dashboard an (privat), die Regeln kommen hier:
create policy "fotos_select" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'fotos'
    and private.can_see_section((storage.foldername(name))[1])
  );
create policy "fotos_admin_insert" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'fotos' and (select private.is_admin()));
create policy "fotos_admin_update" on storage.objects
  for update to authenticated
  using (bucket_id = 'fotos' and (select private.is_admin()))
  with check (bucket_id = 'fotos' and (select private.is_admin()));
create policy "fotos_admin_delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'fotos' and (select private.is_admin()));