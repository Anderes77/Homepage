-- Etappe 11, Erweiterung: Wunschziele als eigene Pins
-- Datei: supabase/migrations/20270127120000_wunschziele.sql
-- Bestehende Orte werden automatisch „besucht“. Regeln (RLS) gelten unverändert weiter.
alter table public.places
  add column kind text not null default 'visited' check (kind in ('visited', 'wish'));
