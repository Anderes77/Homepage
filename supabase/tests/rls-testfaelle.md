# RLS-Testfälle Etappe 8
 
Getestet am 26.12.2026 von Sebastian und seinem Vater im SQL-Editor des Supabase-Projekts „homepage“.
Jeder Testfall lief einzeln zwischen `begin` und `rollback`, es wurde nichts gespeichert.
 
| Nr. | Rolle | Was wird versucht? | Erwartet | Ergebnis | Bestanden |
| --- | --- | --- | --- | --- | --- |
| 1 | Familie | Bereiche lesen | 5 Bereiche | 5 Bereiche | ja |
| 2 | Freunde | Bereiche lesen | 4 Bereiche, ohne reisen | 4 Bereiche, ohne reisen | ja |
| 3 | Freunde | Sich selbst in eine Gruppe eintragen | Fehler 42501 (RLS) | Fehler 42501 (RLS) | ja |
| 4 | Freunde | Sich selbst zum Admin machen | Fehler „permission denied“ | Fehler „permission denied“ | ja |
| 5 | Freunde | Fremdes Profil ändern | 0 Zeilen geändert | 0 Zeilen geändert | ja |
| 6 | Freunde | Eigene id im Profil ändern | Fehler „permission denied“ | Fehler „permission denied“ | ja |
| 7 | ohne Gruppe | Bereiche lesen | 0 Bereiche | 0 Bereiche | ja |
| 8 | anon | Bereiche lesen | Fehler „permission denied“ | Fehler „permission denied“ | ja |
| 9 | Admin | Alle Mitgliedschaften lesen | alle Einträge | alle Einträge | ja |
| 10 | Familie | Gruppen lesen | nur „Familie“ | nur „Familie“ | ja |
 
## Vorlage für einen Testfall
 
```sql
begin;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"<USER-ID>","role":"authenticated"}', true);
 
-- hier den Befehl des Testfalls einfügen
 
rollback;
```
 
Für Testfall 8 statt `authenticated` die Rolle `anon` setzen und die Zeile mit `set_config` weglassen.
 