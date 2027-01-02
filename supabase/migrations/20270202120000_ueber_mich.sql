-- Etappe 14: Seite „Über mich“
-- Datei: supabase/migrations/20270202120000_ueber_mich.sql
-- Neuer Bereich „Über mich“, den alle vorhandenen Gruppen sehen.
-- Inhalte (Text und Foto) pflegst du wie gewohnt im Einträge-Editor.
insert into public.sections (id, title, sort)
values ('ueber-mich', 'Über mich', 6)
on conflict (id) do nothing;

-- Alle Gruppen dürfen den Bereich sehen (Familie und Freunde)
insert into public.section_access (section_id, group_id)
select 'ueber-mich', g.id
from public.groups g
on conflict do nothing;
