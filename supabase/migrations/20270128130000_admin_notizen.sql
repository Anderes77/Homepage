-- Erweiterung: Notizen im Admin-Bereich (nur für Admins mit Zwei-Faktor)
-- Datei: supabase/migrations/20270128130000_admin_notizen.sql
-- Keine Passwörter oder Zugangsdaten speichern, die bleiben im Passwortmanager.

create table public.admin_notes (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 1 and 120),
  body text not null default '' check (char_length(body) <= 20000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null default auth.uid()
);

-- Beim Ändern Zeitpunkt und Autor automatisch setzen (Gäste kommen gar nicht bis hierher)
create function private.set_note_author()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end;
$$;
create trigger admin_notes_author before update on public.admin_notes
  for each row execute function private.set_note_author();

alter table public.admin_notes enable row level security;
grant select, insert, update, delete on public.admin_notes to authenticated;

-- Lesen und schreiben nur für Admins mit Zwei-Faktor (is_admin prüft aal2)
create policy "admin_notes_admin" on public.admin_notes
  for all to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));
