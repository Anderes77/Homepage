-- Wayfarer: Reisen aus der App als Entwürfe empfangen
-- Datei: supabase/migrations/20270201120000_wayfarer.sql
-- Die App ruft receive_wayfarer() auf und weist sich mit einem eigenen Schlüssel aus.
-- In der Datenbank liegt nur der Fingerabdruck (Hash) des Schlüssels, nie der Schlüssel selbst.

-- 1. Schlüssel: höchstens einer, für die API unsichtbar
create table private.wayfarer_key (
  id boolean primary key default true check (id),
  key_hash bytea not null,
  created_at timestamptz not null default now()
);
revoke all on private.wayfarer_key from public, anon, authenticated;

-- 2. Zuordnung: welcher Ort stammt aus Wayfarer, welcher Eintrag gehört zu welchem Ort
create table public.wayfarer_places (
  place_id uuid primary key references public.places (id) on delete cascade,
  trip_id text not null,
  anchor_lat double precision not null,
  anchor_lng double precision not null,
  applied jsonb not null default '{}',   -- zuletzt übernommener Stand aus Wayfarer
  review jsonb,                          -- Änderungen, über die ein Admin entscheidet
  synced_at timestamptz not null default now()
);
create index wayfarer_places_trip_idx on public.wayfarer_places (trip_id);

create table public.wayfarer_entries (
  trip_id text not null,
  entry_id text not null,
  place_id uuid not null references public.wayfarer_places (place_id) on delete cascade,
  data jsonb not null,
  primary key (trip_id, entry_id)
);
create index wayfarer_entries_place_idx on public.wayfarer_entries (place_id);

alter table public.wayfarer_places enable row level security;
alter table public.wayfarer_entries enable row level security;
revoke all on public.wayfarer_places, public.wayfarer_entries from anon, authenticated;
grant select on public.wayfarer_places to authenticated;
grant update (applied, review) on public.wayfarer_places to authenticated;
create policy "wayfarer_places_admin_select" on public.wayfarer_places
  for select to authenticated using ((select private.is_admin()));
create policy "wayfarer_places_admin_update" on public.wayfarer_places
  for update to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));
-- wayfarer_entries hat absichtlich keine Regel: niemand liest sie über die API

-- 3. Neuen Schlüssel erzeugen (nur im SQL Editor). Der alte ist damit sofort gesperrt.
create function private.new_wayfarer_key()
returns text
language plpgsql
set search_path = ''
as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';  -- ohne 0, O, 1 und I
  raw bytea := sha256(uuid_send(gen_random_uuid()) || uuid_send(gen_random_uuid()));
  plain text := '';
begin
  for i in 0..19 loop
    plain := plain || substr(alphabet, (get_byte(raw, i) & 31) + 1, 1);
  end loop;
  insert into private.wayfarer_key (id, key_hash) values (true, sha256(convert_to(plain, 'UTF8')))
    on conflict (id) do update set key_hash = excluded.key_hash, created_at = now();
  return regexp_replace(plain, '(.{4})(?=.)', '\1-', 'g');
end;
$$;

-- 4. Entfernung zweier Punkte in Metern
create function private.distance_m(lat1 double precision, lng1 double precision, lat2 double precision, lng2 double precision)
returns double precision
language sql
immutable
set search_path = ''
as $$
  select 2 * 6371000 * asin(least(1, sqrt(
    power(sin(radians(lat2 - lat1) / 2), 2)
    + cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lng2 - lng1) / 2), 2))));
$$;

-- 5. Empfänger
create function public.receive_wayfarer(p_key text, p_data jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  radius constant double precision := 500;   -- Umkreis in Metern: näher liegende Einträge werden ein Ort
  v_trip text;
  v_name text;
  v_country text;
  e record;
  w record;
  p public.places%rowtype;
  v_place uuid;
  v_count integer;
  v_new jsonb;
  v_current jsonb;
  v_applied jsonb;
  v_apply jsonb;
  v_review jsonb;
  f text;
  n_created integer := 0;
  n_updated integer := 0;
  n_unchanged integer := 0;
  n_review integer := 0;
  v_created uuid[] := '{}';
begin
  -- Ausweis prüfen
  if p_key is null or not exists (
    select 1 from private.wayfarer_key k
    where k.key_hash = sha256(convert_to(upper(regexp_replace(p_key, '[^A-Za-z0-9]', '', 'g')), 'UTF8'))
  ) then
    return jsonb_build_object('ok', false, 'error', 'Der Schlüssel stimmt nicht.');
  end if;

  -- Inhalt prüfen
  if p_data is null or p_data->>'format' is distinct from 'wayfarer-export'
     or p_data->>'version' is distinct from '1'
     or jsonb_typeof(p_data->'entries') is distinct from 'array' then
    return jsonb_build_object('ok', false, 'error', 'Die Daten haben nicht das erwartete Format.');
  end if;
  if octet_length(p_data::text) > 2000000 or jsonb_array_length(p_data->'entries') > 500 then
    return jsonb_build_object('ok', false, 'error', 'Die Reise ist zu groß.');
  end if;
  v_trip := coalesce(p_data->'trip'->>'id', '');
  v_name := left(btrim(coalesce(p_data->'trip'->>'name', '')), 60);
  v_country := left(btrim(coalesce(p_data->'trip'->>'country', '')), 80);
  if v_trip = '' or length(v_trip) > 40 or v_name = '' or v_country = '' then
    return jsonb_build_object('ok', false, 'error', 'Bei der Reise fehlen Name oder Land.');
  end if;
  if exists (
    select 1 from jsonb_array_elements(p_data->'entries') x
    where jsonb_typeof(x) <> 'object'
       or coalesce(x->>'id', '') !~ '^[0-9A-Za-z_-]{1,40}$'
       or coalesce(x->>'date', '') !~ '^\d{4}-\d{2}-\d{2}$'
       or coalesce(x->>'latitude', '') !~ '^-?\d{1,2}(\.\d+)?$'
       or coalesce(x->>'longitude', '') !~ '^-?\d{1,3}(\.\d+)?$'
  ) then
    return jsonb_build_object('ok', false, 'error', 'Ein Eintrag hat kein gültiges Datum oder keine gültige Position.');
  end if;

  perform pg_advisory_xact_lock(hashtext('wayfarer'));

  -- Nicht mehr gesendete Einträge lösen (gelöscht oder Häkchen entfernt)
  delete from public.wayfarer_entries we
  where we.trip_id = v_trip
    and not exists (select 1 from jsonb_array_elements(p_data->'entries') x where x->>'id' = we.entry_id);

  -- Jeden Eintrag einem Ort zuordnen
  for e in
    select distinct on (x->>'date', coalesce(x->>'time', ''), x->>'id')
      x->>'id' as id, x as data,
      round((x->>'latitude')::numeric, 5)::double precision as lat,
      round((x->>'longitude')::numeric, 5)::double precision as lng
    from jsonb_array_elements(p_data->'entries') x
    order by x->>'date', coalesce(x->>'time', ''), x->>'id'
  loop
    v_place := null;
    select we.place_id, wp.anchor_lat, wp.anchor_lng into w
    from public.wayfarer_entries we join public.wayfarer_places wp using (place_id)
    where we.trip_id = v_trip and we.entry_id = e.id;
    if found then
      select count(*) into v_count from public.wayfarer_entries we where we.place_id = w.place_id;
      if v_count = 1 then
        -- einziger Eintrag: Der Ort wandert mit
        v_place := w.place_id;
        update public.wayfarer_places set anchor_lat = e.lat, anchor_lng = e.lng where place_id = v_place;
      elsif private.distance_m(w.anchor_lat, w.anchor_lng, e.lat, e.lng) <= radius then
        v_place := w.place_id;
      end if;
    end if;
    if v_place is null then
      select wp.place_id into v_place from public.wayfarer_places wp
      where wp.trip_id = v_trip
        and private.distance_m(wp.anchor_lat, wp.anchor_lng, e.lat, e.lng) <= radius
      order by private.distance_m(wp.anchor_lat, wp.anchor_lng, e.lat, e.lng)
      limit 1;
    end if;
    if v_place is null then
      insert into public.places (name, country, lat, lng, status, kind)
        values ('Wayfarer', v_country, e.lat, e.lng, 'draft', 'visited') returning id into v_place;
      insert into public.wayfarer_places (place_id, trip_id, anchor_lat, anchor_lng)
        values (v_place, v_trip, e.lat, e.lng);
      v_created := v_created || v_place;
    end if;
    insert into public.wayfarer_entries (trip_id, entry_id, place_id, data)
      values (v_trip, e.id, v_place, e.data)
      on conflict (trip_id, entry_id) do update set place_id = excluded.place_id, data = excluded.data;
  end loop;

  -- Jeden Ort der Reise aus seinen Einträgen neu zusammensetzen und abgleichen
  for w in select * from public.wayfarer_places wp where wp.trip_id = v_trip loop
    select * into p from public.places where id = w.place_id;
    v_applied := w.applied;
    select count(*) into v_count from public.wayfarer_entries we where we.place_id = w.place_id;

    if v_count = 0 then
      -- Kein Eintrag mehr: nie automatisch löschen, nur melden
      if v_applied ? 'removed' then
        n_unchanged := n_unchanged + 1;
      else
        update public.wayfarer_places set review = '{"removed": true}', synced_at = now() where place_id = w.place_id;
        n_review := n_review + 1;
      end if;
      continue;
    end if;

    select jsonb_build_object(
      'name', left(coalesce(
        (array_agg(btrim(d->>'place') order by s) filter (where btrim(coalesce(d->>'place', '')) <> ''))[1],
        (array_agg(btrim(d->>'title') order by s) filter (where btrim(coalesce(d->>'title', '')) <> ''))[1],
        'Ort vom ' || to_char(min((d->>'date')::date), 'DD.MM.YYYY')), 80),
      'country', v_country,
      'lat', w.anchor_lat,
      'lng', w.anchor_lng,
      'visited_from', min((d->>'date')::date),
      'visited_to', max((d->>'date')::date),
      'trip', v_name,
      'report', left(string_agg(
        btrim(
          case when v_count > 1 then
            to_char((d->>'date')::date, 'DD.MM.YYYY')
            || case when coalesce(d->>'time', '') <> '' then ', ' || left(d->>'time', 5) else '' end
            || case when btrim(coalesce(d->>'title', '')) <> '' then ' · ' || btrim(d->>'title') else '' end
          else btrim(coalesce(d->>'title', '')) end
          || E'\n' || btrim(coalesce(d->>'text', '')), E' \n'),
        E'\n\n' order by s), 50000))
    into v_new
    from (
      select we.data as d, row_number() over (order by we.data->>'date', coalesce(we.data->>'time', ''), we.entry_id) as s
      from public.wayfarer_entries we where we.place_id = w.place_id
    ) q;

    v_current := jsonb_build_object(
      'name', p.name, 'country', p.country, 'lat', p.lat, 'lng', p.lng,
      'visited_from', p.visited_from, 'visited_to', p.visited_to, 'trip', p.trip, 'report', p.report);

    v_applied := v_applied - 'removed';
    v_apply := '{}';
    v_review := '{}';
    if w.place_id = any (v_created) then
      v_apply := v_new;
    else
      -- Feld für Feld: unverändert, übernehmen oder (von Hand geändert bzw. veröffentlicht) nachfragen
      for f in select jsonb_object_keys(v_new) loop
        if v_new->f is not distinct from v_applied->f then
          continue;
        elsif v_new->f = v_current->f then
          v_applied := v_applied || jsonb_build_object(f, v_new->f);
        elsif p.status = 'draft' and v_current->f = v_applied->f then
          v_apply := v_apply || jsonb_build_object(f, v_new->f);
        else
          v_review := v_review || jsonb_build_object(f, v_new->f);
        end if;
      end loop;
    end if;

    if v_apply <> '{}' then
      v_current := v_current || v_apply;
      update public.places set
        name = v_current->>'name',
        country = v_current->>'country',
        lat = (v_current->>'lat')::double precision,
        lng = (v_current->>'lng')::double precision,
        visited_from = (v_current->>'visited_from')::date,
        visited_to = (v_current->>'visited_to')::date,
        trip = v_current->>'trip',
        report = coalesce(v_current->>'report', '')
      where id = w.place_id;
      v_applied := v_applied || v_apply;
    end if;

    update public.wayfarer_places set
      applied = v_applied,
      review = nullif(v_review, '{}'::jsonb),
      synced_at = now()
    where place_id = w.place_id;

    if w.place_id = any (v_created) then
      n_created := n_created + 1;
    elsif v_review <> '{}' then
      n_review := n_review + 1;
    elsif v_apply <> '{}' then
      n_updated := n_updated + 1;
    else
      n_unchanged := n_unchanged + 1;
    end if;
  end loop;

  return jsonb_build_object('ok', true, 'created', n_created, 'updated', n_updated,
    'unchanged', n_unchanged, 'review', n_review);
end;
$$;

-- 6. Rechte: Nur der Empfänger ist von außen erreichbar, den Rest schützt der Schlüssel
alter table private.wayfarer_key enable row level security;   -- ohne Regel: Zugriff nur über die Funktionen
revoke execute on function private.new_wayfarer_key() from public, anon, authenticated;
revoke execute on function private.distance_m(double precision, double precision, double precision, double precision) from public, anon, authenticated;
revoke execute on function public.receive_wayfarer(text, jsonb) from public, authenticated;
grant execute on function public.receive_wayfarer(text, jsonb) to anon;
