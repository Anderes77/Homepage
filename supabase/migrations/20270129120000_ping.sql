-- Etappe 12: Seite wach halten
-- Datei: supabase/migrations/20270129120000_ping.sql
-- Harmlose Funktion für den Zeitplan in GitHub Actions: liefert nur 1 und liest keine Tabelle.
-- Supabase pausiert Projekte im Free-Plan nach 7 Tagen mit wenig Aktivität; ein Aufruf alle paar Tage genügt.
create function public.ping()
returns integer
language sql
stable
set search_path = ''
as $$
  select 1;
$$;

revoke execute on function public.ping() from public;
grant execute on function public.ping() to anon, authenticated;
