# Angriffstests RLS-Experiment

| Nr. | Versuch | Angemeldet als | Erwartet | Tatsächlich |
| --- | --- | --- | --- | --- |
| 1 | Ohne Login lesen | niemand | Fehler | Fehler |
| 2 | Fremden Eintrag lesen, ändern, löschen | test1 | leer | leer |
| 3 | Fremde user_id unterschieben | test1 | Fehler | Fehler |
| 4 | Eigenen Eintrag verschenken | test1 | Fehler | Fehler |
| 5 | Ohne Einladung registrieren | test1 | möglich | möglich |

| Nr. | Frage | Antwort |
| --- | --- | --- |
| 1 | Was hat mich überrascht? | Überrascht hat mich tatsächlich nichts |
| 2 | Welche der vier RLS-Fallen habe ich selbst gesehen? | Da ich bisher noch nie etwas mit Fallen zu tun hatte, war alles neu. |
| 3 | Was nehme ich für Gruppen wie Familie und Freunde mit, zum Beispiel eine Funktion private.is_member(gruppe)? | Die Fuktionen "private.is_member(gruppe) und "private.is_admin() sind definitiv sinnvoll für die Homepage |
