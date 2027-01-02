-- Erweiterung: Echte Strecken automatisch berechnen
-- Datei: supabase/migrations/20270205120000_strecken.sql
-- route: berechnete Strecke vom vorigen Ort der Reise hierher, Liste von [Länge, Breite]
-- route_key: wofür sie berechnet wurde (voriger Ort, Koordinaten, Verkehrsmittel).
--            Passt der Schlüssel nicht mehr, zeichnet der Globus wieder die gerade Linie.
alter table public.places
  add column if not exists route jsonb
    check (route is null or (jsonb_typeof(route) = 'array' and jsonb_array_length(route) between 2 and 5000)),
  add column if not exists route_key text
    check (route_key is null or char_length(route_key) <= 200);
