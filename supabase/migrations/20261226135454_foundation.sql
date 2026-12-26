-- DentalFlow foundation: tenants, members, permissions, versioning, audit.
-- Every practice-owned table carries practice_id and is protected by RLS.

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated, service_role;

create type public.member_role as enum ('dentist', 'secretary', 'assistant');
create type public.member_status as enum ('active', 'suspended');
create type public.permission_key as enum (
  'agenda', 'patients', 'odontogram', 'clinical_notes', 'prescriptions',
  'billing', 'inventory', 'financial_reports', 'team_settings'
);

-- Tenants ---------------------------------------------------------------------

create table public.practices (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(btrim(name)) between 1 and 200),
  practice_type text not null default 'individual' check (practice_type in ('individual', 'group', 'clinic')),
  phone text,
  address text,
  region text,
  tax_id text,
  country_code char(2) not null default 'TN',
  currency char(3) not null default 'TND',
  timezone text not null default 'Africa/Tunis',
  vat_rate_bp integer not null default 700 check (vat_rate_bp between 0 and 10000),
  invoice_prefix text not null default 'FAC' check (invoice_prefix ~ '^[A-Z0-9]{1,8}$'),
  receipt_prefix text not null default 'REC' check (receipt_prefix ~ '^[A-Z0-9]{1,8}$'),
  invoice_footer text,
  default_appointment_minutes integer not null default 45 check (default_appointment_minutes between 5 and 480),
  calendar_step_minutes integer not null default 15 check (calendar_step_minutes in (5, 10, 15, 20, 30, 60)),
  -- Weekly opening hours: {"1": [["08:30","12:00"],["14:00","17:30"]], ...}, ISO weekday keys.
  opening_hours jsonb not null default '{}'::jsonb check (jsonb_typeof(opening_hours) = 'object'),
  sms_reminders_enabled boolean not null default false,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0
);

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null default '',
  phone text,
  locale text not null default 'fr' check (locale in ('fr', 'ar', 'en')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.practice_members (
  id uuid primary key default gen_random_uuid(),
  practice_id uuid not null references public.practices (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role public.member_role not null,
  is_owner boolean not null default false,
  status public.member_status not null default 'active',
  display_name text not null check (length(btrim(display_name)) between 1 and 200),
  license_number text,
  specialty text check (specialty in ('general', 'orthodontics', 'periodontics', 'pediatric')),
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, user_id),
  unique (practice_id, id)
);
create index practice_members_user_idx on public.practice_members (user_id) where deleted_at is null;

create table public.role_permissions (
  id uuid primary key default gen_random_uuid(),
  practice_id uuid not null references public.practices (id) on delete cascade,
  role public.member_role not null,
  permission public.permission_key not null,
  allowed boolean not null,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, role, permission)
);

create table public.practice_invitations (
  id uuid primary key default gen_random_uuid(),
  practice_id uuid not null references public.practices (id) on delete cascade,
  email text not null check (email = lower(btrim(email)) and email like '%_@_%._%'),
  role public.member_role not null,
  expires_at timestamptz not null default now() + interval '14 days',
  accepted_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  created_by uuid default auth.uid() references auth.users (id) on delete set null
);
create unique index practice_invitations_open_idx on public.practice_invitations (practice_id, email)
  where accepted_at is null and revoked_at is null;
create index practice_invitations_email_idx on public.practice_invitations (email);

create table public.audit_log (
  id bigint generated always as identity primary key,
  practice_id uuid not null references public.practices (id) on delete cascade,
  actor_id uuid,
  entity_table text not null,
  entity_id uuid not null,
  action text not null check (action in ('insert', 'update', 'delete')),
  -- Names only. Values are left out so the log does not become a second medical record.
  changed_fields text[] not null default '{}',
  created_at timestamptz not null default now()
);
create index audit_log_practice_idx on public.audit_log (practice_id, created_at desc);
create index audit_log_entity_idx on public.audit_log (entity_table, entity_id, created_at desc);

-- Permission helpers ----------------------------------------------------------
-- SECURITY DEFINER avoids RLS recursion on practice_members. They return the
-- practices of the *current* user only, so policies evaluate them once per query.

create function private.my_practices() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select m.practice_id
  from public.practice_members m
  join public.practices p on p.id = m.practice_id and p.deleted_at is null
  where m.user_id = (select auth.uid()) and m.status = 'active' and m.deleted_at is null
$$;

create function private.practices_with(variadic perms public.permission_key[]) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select m.practice_id
  from public.practice_members m
  join public.practices p on p.id = m.practice_id and p.deleted_at is null
  where m.user_id = (select auth.uid()) and m.status = 'active' and m.deleted_at is null
    and (m.is_owner or exists (
      select 1 from public.role_permissions rp
      where rp.practice_id = m.practice_id and rp.role = m.role
        and rp.permission = any (perms) and rp.allowed and rp.deleted_at is null))
$$;

create function private.my_owned_practices() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select m.practice_id from public.practice_members m
  where m.user_id = (select auth.uid()) and m.is_owner and m.status = 'active' and m.deleted_at is null
$$;

-- Row bookkeeping -------------------------------------------------------------
-- version: optimistic concurrency. sync_xid: pull cursor. Writing the transaction
-- id (not a sequence) lets readers skip rows of transactions still in flight.

create function private.touch_row() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.version := 1;
    new.created_at := now();
    new.created_by := auth.uid();
  else
    if new.id is distinct from old.id or (to_jsonb(new) -> 'practice_id') is distinct from (to_jsonb(old) -> 'practice_id') then
      raise exception 'id and practice_id are immutable' using errcode = 'DF001';
    end if;
    new.version := old.version + 1;
    new.created_at := old.created_at;
    -- Allow the foreign key to clear a deleted user, nothing else.
    if new.created_by is not null then new.created_by := old.created_by; end if;
  end if;
  new.updated_at := now();
  new.updated_by := auth.uid();
  new.sync_xid := pg_current_xact_id()::text::bigint;
  return new;
end $$;

create function private.write_audit() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_new jsonb := to_jsonb(new);
  v_old jsonb := case when tg_op = 'UPDATE' then to_jsonb(old) else '{}'::jsonb end;
  v_fields text[];
begin
  select coalesce(array_agg(k order by k), '{}') into v_fields
  from jsonb_object_keys(v_new) k
  where k not in ('version', 'sync_xid', 'updated_at', 'updated_by', 'created_at', 'created_by', 'id', 'practice_id')
    and v_new -> k is distinct from v_old -> k
    and not (tg_op = 'INSERT' and v_new -> k = 'null'::jsonb);
  insert into public.audit_log (practice_id, actor_id, entity_table, entity_id, action, changed_fields)
  values (
    coalesce((v_new ->> 'practice_id')::uuid, (v_new ->> 'id')::uuid), auth.uid(), tg_table_name, (v_new ->> 'id')::uuid,
    case when tg_op = 'INSERT' then 'insert'
         when v_old ->> 'deleted_at' is null and v_new ->> 'deleted_at' is not null then 'delete'
         else 'update' end,
    v_fields);
  return null;
end $$;

-- Attaches the standard triggers, indexes, grants and RLS policies of a synced
-- table. read_perms/write_perms are lists: any one of them is enough.
create function private.register_synced_table(
  p_table text, p_read public.permission_key[], p_write public.permission_key[]
) returns void language plpgsql set search_path = '' as $$
begin
  execute format('create trigger touch_row before insert or update on public.%I for each row execute function private.touch_row()', p_table);
  execute format('create trigger write_audit after insert or update on public.%I for each row execute function private.write_audit()', p_table);
  execute format('create index %I on public.%I (practice_id, sync_xid, id)', p_table || '_sync_idx', p_table);
  execute format('alter table public.%I enable row level security', p_table);
  -- No DELETE grant and no DELETE policy: clients soft delete through deleted_at.
  execute format('revoke all on public.%I from anon, authenticated', p_table);
  execute format('grant select, insert, update on public.%I to authenticated', p_table);
  execute format('grant all on public.%I to service_role', p_table);
  execute format('create policy "members read" on public.%I for select to authenticated using (practice_id in (select private.practices_with(variadic %L::public.permission_key[])))', p_table, p_read);
  execute format('create policy "members insert" on public.%I for insert to authenticated with check (practice_id in (select private.practices_with(variadic %L::public.permission_key[])))', p_table, p_write);
  execute format('create policy "members update" on public.%I for update to authenticated using (practice_id in (select private.practices_with(variadic %L::public.permission_key[]))) with check (practice_id in (select private.practices_with(variadic %L::public.permission_key[])))', p_table, p_write, p_write);
end $$;
revoke all on function private.register_synced_table(text, public.permission_key[], public.permission_key[]) from public;

-- Foundation policies ---------------------------------------------------------

create trigger touch_row before insert or update on public.practices for each row execute function private.touch_row();
create trigger write_audit after insert or update on public.practices for each row execute function private.write_audit();
create trigger touch_row before insert or update on public.practice_members for each row execute function private.touch_row();
create trigger write_audit after insert or update on public.practice_members for each row execute function private.write_audit();
create trigger touch_row before insert or update on public.role_permissions for each row execute function private.touch_row();
create trigger write_audit after insert or update on public.role_permissions for each row execute function private.write_audit();
create index practice_members_sync_idx on public.practice_members (practice_id, sync_xid, id);
create index role_permissions_sync_idx on public.role_permissions (practice_id, sync_xid, id);

alter table public.practices enable row level security;
alter table public.profiles enable row level security;
alter table public.practice_members enable row level security;
alter table public.role_permissions enable row level security;
alter table public.practice_invitations enable row level security;
alter table public.audit_log enable row level security;

revoke all on public.practices, public.profiles, public.practice_members, public.role_permissions,
  public.practice_invitations, public.audit_log from anon, authenticated;
grant all on public.practices, public.profiles, public.practice_members, public.role_permissions,
  public.practice_invitations, public.audit_log to service_role;
grant select on public.practices to authenticated;
-- deleted_at is left out: closing a practice is not a routine edit.
grant update (name, practice_type, phone, address, region, tax_id, country_code, currency, timezone, vat_rate_bp,
  invoice_prefix, receipt_prefix, invoice_footer, default_appointment_minutes, calendar_step_minutes,
  opening_hours, sms_reminders_enabled) on public.practices to authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select on public.practice_members to authenticated;
-- Role, status and ownership change only through the functions below.
grant update (display_name, license_number, specialty) on public.practice_members to authenticated;
grant select on public.role_permissions to authenticated;
grant update (allowed) on public.role_permissions to authenticated;
grant select on public.practice_invitations, public.audit_log to authenticated;

create policy "members read" on public.practices for select to authenticated
  using (id in (select private.my_practices()));
create policy "team managers update" on public.practices for update to authenticated
  using (id in (select private.practices_with('team_settings')))
  with check (id in (select private.practices_with('team_settings')));

create policy "own profile read" on public.profiles for select to authenticated using (id = (select auth.uid()));
create policy "own profile insert" on public.profiles for insert to authenticated with check (id = (select auth.uid()));
create policy "own profile update" on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy "members read" on public.practice_members for select to authenticated
  using (practice_id in (select private.my_practices()));
create policy "self or team managers update" on public.practice_members for update to authenticated
  using (practice_id in (select private.my_practices())
    and (user_id = (select auth.uid()) or practice_id in (select private.practices_with('team_settings'))))
  with check (practice_id in (select private.my_practices())
    and (user_id = (select auth.uid()) or practice_id in (select private.practices_with('team_settings'))));

create policy "members read" on public.role_permissions for select to authenticated
  using (practice_id in (select private.my_practices()));
create policy "team managers update" on public.role_permissions for update to authenticated
  using (practice_id in (select private.practices_with('team_settings')))
  with check (practice_id in (select private.practices_with('team_settings')));

create policy "team managers read" on public.practice_invitations for select to authenticated
  using (practice_id in (select private.practices_with('team_settings')));
create policy "team managers read" on public.audit_log for select to authenticated
  using (practice_id in (select private.practices_with('team_settings')));

-- Account and team functions --------------------------------------------------

create function private.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, full_name, phone, locale)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'full_name', ''), new.raw_user_meta_data ->> 'phone',
    case when new.raw_user_meta_data ->> 'locale' in ('fr', 'ar', 'en') then new.raw_user_meta_data ->> 'locale' else 'fr' end)
  on conflict (id) do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function private.handle_new_user();

-- The id comes from the client, so a retry after a lost response is harmless.
create function public.create_practice(
  p_id uuid, p_name text, p_display_name text, p_practice_type text default 'individual',
  p_region text default null, p_phone text default null, p_address text default null,
  p_tax_id text default null, p_license_number text default null, p_specialty text default null,
  p_opening_hours jsonb default '{}'::jsonb
) returns uuid language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if exists (select 1 from public.practices where id = p_id) then
    if exists (select 1 from public.practice_members where practice_id = p_id and user_id = v_uid and is_owner) then return p_id; end if;
    raise exception 'practice id already used' using errcode = '23505';
  end if;
  insert into public.practices (id, name, practice_type, region, phone, address, tax_id, opening_hours)
  values (p_id, btrim(p_name), p_practice_type, p_region, p_phone, p_address, p_tax_id, p_opening_hours);
  insert into public.practice_members (practice_id, user_id, role, is_owner, display_name, license_number, specialty)
  values (p_id, v_uid, 'dentist', true, btrim(p_display_name), p_license_number, p_specialty);
  -- Defaults are the permission table of the approved design.
  insert into public.role_permissions (practice_id, role, permission, allowed)
  select p_id, r, k, case r
      when 'dentist' then true
      when 'secretary' then k in ('agenda', 'patients', 'billing', 'inventory')
      else k in ('agenda', 'patients', 'inventory') end
  from unnest(enum_range(null::public.member_role)) r cross join unnest(enum_range(null::public.permission_key)) k;
  return p_id;
end $$;

create function public.invite_member(p_practice_id uuid, p_email text, p_role public.member_role) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid; v_email text := lower(btrim(p_email));
begin
  if p_practice_id not in (select private.practices_with('team_settings')) then
    raise exception 'permission denied' using errcode = '42501';
  end if;
  update public.practice_invitations set revoked_at = now()
  where practice_id = p_practice_id and email = v_email and accepted_at is null and revoked_at is null;
  insert into public.practice_invitations (practice_id, email, role) values (p_practice_id, v_email, p_role) returning id into v_id;
  return v_id;
end $$;

create function public.revoke_invitation(p_invitation_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.practice_invitations set revoked_at = now()
  where id = p_invitation_id and accepted_at is null and practice_id in (select private.practices_with('team_settings'));
  if not found then raise exception 'invitation not found' using errcode = '42501'; end if;
end $$;

-- An invitation is claimed with the confirmed e-mail of the account, never a link alone.
create function private.confirmed_email() returns text
language sql stable security definer set search_path = '' as $$
  select lower(email) from auth.users where id = (select auth.uid()) and email_confirmed_at is not null
$$;

create function public.my_invitations() returns table (id uuid, practice_id uuid, practice_name text, role public.member_role, expires_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select i.id, i.practice_id, p.name, i.role, i.expires_at
  from public.practice_invitations i join public.practices p on p.id = i.practice_id and p.deleted_at is null
  where i.email = private.confirmed_email() and i.accepted_at is null and i.revoked_at is null and i.expires_at > now()
$$;

create function public.accept_invitation(p_invitation_id uuid, p_display_name text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v public.practice_invitations;
begin
  select * into v from public.practice_invitations
  where id = p_invitation_id and email = private.confirmed_email() and accepted_at is null and revoked_at is null and expires_at > now()
  for update;
  if not found then raise exception 'invitation not found' using errcode = '42501'; end if;
  insert into public.practice_members (practice_id, user_id, role, display_name)
  values (v.practice_id, auth.uid(), v.role, btrim(p_display_name))
  on conflict (practice_id, user_id) do update
    set role = excluded.role, status = 'active', deleted_at = null, display_name = excluded.display_name
    where not practice_members.is_owner;
  update public.practice_invitations set accepted_at = now() where id = v.id;
  return v.practice_id;
end $$;

create function public.set_member_access(p_member_id uuid, p_role public.member_role, p_status public.member_status) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.practice_members set role = p_role, status = p_status
  where id = p_member_id and not is_owner and user_id <> auth.uid()
    and practice_id in (select private.practices_with('team_settings'));
  if not found then raise exception 'permission denied' using errcode = '42501'; end if;
end $$;

revoke execute on all functions in schema private from public, anon;
grant execute on function private.my_practices(), private.practices_with(public.permission_key[]), private.my_owned_practices() to authenticated;
revoke execute on function
  public.create_practice(uuid, text, text, text, text, text, text, text, text, text, jsonb),
  public.invite_member(uuid, text, public.member_role), public.revoke_invitation(uuid), public.my_invitations(),
  public.accept_invitation(uuid, text), public.set_member_access(uuid, public.member_role, public.member_status)
  from public, anon;
grant execute on function
  public.create_practice(uuid, text, text, text, text, text, text, text, text, text, jsonb),
  public.invite_member(uuid, text, public.member_role), public.revoke_invitation(uuid), public.my_invitations(),
  public.accept_invitation(uuid, text), public.set_member_access(uuid, public.member_role, public.member_status)
  to authenticated;
