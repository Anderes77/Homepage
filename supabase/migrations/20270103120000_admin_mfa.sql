-- Etappe 9, Aufgabe g: Admin-Rechte nur mit Zwei-Faktor-Anmeldung
-- Datei: supabase/migrations/20270103120000_admin_mfa.sql
-- Erst ausführen, wenn ihr beide eure Authenticator-App eingerichtet habt!
create or replace function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.admins a where a.user_id = (select auth.uid())
  )
  and coalesce((select auth.jwt()->>'aal'), '') = 'aal2';
$$;