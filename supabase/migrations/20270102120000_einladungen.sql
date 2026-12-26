-- Etappe 9: Einladungen, Registrierung und Login
-- Datei: supabase/migrations/20270102120000_einladungen.sql

-- 1) Einladungscodes ----------------------------------------------------------
create table public.invites (
  code text primary key,
  group_id uuid not null references public.groups (id) on delete cascade,
  note text,                                   -- z. B. „Oma“, nur für euch
  created_by uuid references auth.users (id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  used_at timestamptz,
  used_by uuid references auth.users (id) on delete set null
);
alter table public.invites enable row level security;
grant select, delete on public.invites to authenticated;
create policy "invites_admin" on public.invites
  for all to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

-- Einwilligung zum Datenschutzhinweis mit Zeitpunkt
alter table public.profiles add column privacy_accepted_at timestamptz;

-- 2) Admin erzeugt einen Code (der Code entsteht in der Datenbank, nicht im Browser)
create function public.create_invite(p_group uuid, p_days int default 14, p_note text default null)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text;
begin
  if not private.is_admin() then
    raise exception 'Nur Admins dürfen Einladungen erzeugen';
  end if;
  if p_days not between 1 and 60 then
    raise exception 'Gültigkeit muss zwischen 1 und 60 Tagen liegen';
  end if;
  v_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12));
  insert into public.invites (code, group_id, note, expires_at)
  values (v_code, p_group, p_note, now() + make_interval(days => p_days));
  return v_code;
end;
$$;
revoke execute on function public.create_invite(uuid, int, text) from public, anon;
grant execute on function public.create_invite(uuid, int, text) to authenticated;

-- 3) Auth-Hook „Before User Created“: ohne gültigen Code kein Konto ------------
create function public.hook_require_invite(event jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text := upper(trim(event->'user'->'user_metadata'->>'invite_code'));
  v_privacy boolean := coalesce((event->'user'->'user_metadata'->>'privacy_accepted')::boolean, false);
begin
  if not v_privacy then
    return jsonb_build_object('error', jsonb_build_object(
      'http_code', 400, 'message', 'Bitte den Datenschutzhinweis bestätigen.'));
  end if;
  if v_code is null or not exists (
    select 1 from public.invites i
    where i.code = v_code and i.used_at is null and i.expires_at > now()
  ) then
    return jsonb_build_object('error', jsonb_build_object(
      'http_code', 403, 'message', 'Einladungscode ungültig, abgelaufen oder schon benutzt.'));
  end if;
  return '{}'::jsonb;
end;
$$;
grant execute on function public.hook_require_invite(jsonb) to supabase_auth_admin;
revoke execute on function public.hook_require_invite(jsonb) from public, anon, authenticated;

-- 4) Nach dem Anlegen: Code einlösen, Profil und Mitgliedschaft anlegen -------
create function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text := upper(trim(new.raw_user_meta_data->>'invite_code'));
  v_name text := left(coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'), ''), 'Gast'), 40);
  v_group uuid;
begin
  insert into public.profiles (id, display_name, privacy_accepted_at)
  values (new.id, v_name,
          case when (new.raw_user_meta_data->>'privacy_accepted')::boolean then now() end);

  -- Code genau einmal einlösen (gleichzeitige Versuche: nur einer gewinnt)
  update public.invites
     set used_at = now(), used_by = new.id
   where code = v_code and used_at is null and expires_at > now()
  returning group_id into v_group;

  if v_group is not null then
    insert into public.memberships (user_id, group_id) values (new.id, v_group);
  end if;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

-- 5) Konto selbst löschen ------------------------------------------------------
create function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then
    raise exception 'Nicht angemeldet';
  end if;
  delete from auth.users where id = (select auth.uid());  -- Profil und Mitgliedschaften folgen per cascade
end;
$$;
revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- 6) Admin-Übersicht mit E-Mail (nur für Admins, die E-Mail bleibt sonst privat)
create function public.admin_list_users()
returns table (id uuid, email text, display_name text, groups text[], created_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.is_admin() then
    raise exception 'Nur für Admins';
  end if;
  return query
    select u.id, u.email::text, p.display_name,
           coalesce(array_agg(g.name order by g.name) filter (where g.id is not null), '{}'),
           u.created_at
    from auth.users u
    left join public.profiles p on p.id = u.id
    left join public.memberships m on m.user_id = u.id
    left join public.groups g on g.id = m.group_id
    group by u.id, u.email, p.display_name, u.created_at
    order by u.created_at;
end;
$$;
revoke execute on function public.admin_list_users() from public, anon;
grant execute on function public.admin_list_users() to authenticated;