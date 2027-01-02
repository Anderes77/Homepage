-- Etappe 14: Profile für Konten nachtragen, die kein Profil haben
-- Datei: supabase/migrations/20270203120000_fehlende_profile.sql
-- Profile legt erst der Trigger aus Etappe 9 bei der Registrierung an. Die Admin-Konten
-- aus Etappe 8 sind älter und haben deshalb keins, der Anzeigename ließ sich nicht speichern.
-- Neuer Name "Gast", ändern im Konto. Darf mehrfach laufen, vorhandene Profile bleiben unberührt.
insert into public.profiles (id, display_name)
select u.id, 'Gast'
from auth.users u
where not exists (select 1 from public.profiles p where p.id = u.id);
