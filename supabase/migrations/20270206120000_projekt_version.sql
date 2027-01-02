-- Etappe 15: Version eines Projekts, z. B. 2.3 oder 1.0 beta
-- Datei: supabase/migrations/20270206120000_projekt_version.sql
alter table public.project_details
  add column if not exists version text
    check (version is null or char_length(version) between 1 and 20);
