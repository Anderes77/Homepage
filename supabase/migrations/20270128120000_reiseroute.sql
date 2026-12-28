-- Etappe 11, Erweiterung: Reiseroute mit Verkehrsmitteln
-- Datei: supabase/migrations/20270128120000_reiseroute.sql
-- trip: Reise, zu der der Ort gehört (z. B. „Japan 2027“), leer = keine Route
-- travel_mode: Wie bist du zu diesem Ort gekommen? Gilt für die Strecke vom vorigen Ort der Reise hierher.
-- „if not exists“: Die Datei darf auch ausgeführt werden, wenn trip schon angelegt ist.
-- Regeln (RLS) gelten unverändert weiter.
alter table public.places
  add column if not exists trip text check (trip is null or char_length(trip) between 1 and 60),
  add column if not exists travel_mode text check (
    travel_mode is null
    or travel_mode in ('shinkansen', 'zug', 'ubahn', 'bus', 'flug', 'auto', 'faehre', 'zu_fuss')
  );
