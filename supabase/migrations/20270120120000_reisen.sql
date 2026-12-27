-- Etappe 11: Reisen mit Globus
-- Datei: supabase/migrations/20270120120000_reisen.sql

create table public.places (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 80),
  country text not null,
  lat double precision not null check (lat between -90 and 90),
  lng double precision not null check (lng between -180 and 180),
  visited_from date,
  visited_to date check (visited_to is null or visited_from is null or visited_to >= visited_from),
  report text not null default '',
  status text not null default 'draft' check (status in ('draft', 'published')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger places_updated_at before update on public.places
  for each row execute function private.set_updated_at();

create table public.place_photos (
  id uuid primary key default gen_random_uuid(),
  place_id uuid not null references public.places (id) on delete cascade,
  path text not null unique check (path like 'reisen/%'),   -- Pfad im Bucket „fotos“
  caption text not null default '',
  sort smallint not null default 0,
  created_at timestamptz not null default now()
);
create index place_photos_place_idx on public.place_photos (place_id, sort);

alter table public.places enable row level security;
alter table public.place_photos enable row level security;
grant select, insert, update, delete on public.places, public.place_photos to authenticated;

create policy "places_select" on public.places
  for select to authenticated
  using ((select private.is_admin())
         or (status = 'published' and (select private.can_see_section('reisen'))));
create policy "places_admin_write" on public.places
  for all to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));

create policy "place_photos_select" on public.place_photos
  for select to authenticated
  using (exists (select 1 from public.places p where p.id = place_id));  -- sichtbar, wenn der Ort sichtbar ist
create policy "place_photos_admin_write" on public.place_photos
  for all to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));