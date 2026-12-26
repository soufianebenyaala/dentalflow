-- Offline synchronization protocol: idempotent push, field-level conflict
-- detection, gap-free pull. See docs/synchronization.md.

create table public.devices (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null,
  platform text not null check (platform in ('android', 'ios', 'windows', 'macos', 'linux')),
  last_sync_at timestamptz,
  created_at timestamptz not null default now(),
  revoked_at timestamptz
);
create index devices_user_idx on public.devices (user_id);
alter table public.devices enable row level security;
revoke all on public.devices from anon, authenticated;
grant all on public.devices to service_role;
grant select, insert, update on public.devices to authenticated;
create policy "own devices read" on public.devices for select to authenticated using (user_id = (select auth.uid()));
create policy "own devices insert" on public.devices for insert to authenticated with check (user_id = (select auth.uid()));
create policy "own devices update" on public.devices for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- One row per accepted or conflicting operation. Makes a retry return the first answer.
create table public.sync_operations (
  op_id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  practice_id uuid not null references public.practices (id) on delete cascade,
  entity_table text not null,
  entity_id uuid not null,
  status text not null check (status in ('applied', 'conflict')),
  created_at timestamptz not null default now()
);
create index sync_operations_user_idx on public.sync_operations (user_id, created_at);
create index sync_operations_practice_idx on public.sync_operations (practice_id);
alter table public.sync_operations enable row level security;
revoke all on public.sync_operations from anon, authenticated;
grant all on public.sync_operations to service_role;
grant select, insert on public.sync_operations to authenticated;
create policy "own operations read" on public.sync_operations for select to authenticated using (user_id = (select auth.uid()));
create policy "own operations insert" on public.sync_operations for insert to authenticated
  with check (user_id = (select auth.uid()) and practice_id in (select private.my_practices()));

-- Both versions of a conflict stay readable for 30 days.
create table public.sync_conflicts (
  id uuid primary key default gen_random_uuid(),
  op_id uuid not null unique,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  practice_id uuid not null references public.practices (id) on delete cascade,
  entity_table text not null,
  entity_id uuid not null,
  fields text[] not null,
  client_patch jsonb not null,
  server_values jsonb not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '30 days'
);
create index sync_conflicts_user_idx on public.sync_conflicts (user_id, created_at desc);
create index sync_conflicts_practice_idx on public.sync_conflicts (practice_id);
create index sync_conflicts_expiry_idx on public.sync_conflicts (expires_at);
alter table public.sync_conflicts enable row level security;
revoke all on public.sync_conflicts from anon, authenticated;
grant all on public.sync_conflicts to service_role;
grant select, insert on public.sync_conflicts to authenticated;
-- Only the author: the values may be clinical, and roles differ within a practice.
create policy "own conflicts read" on public.sync_conflicts for select to authenticated using (user_id = (select auth.uid()));
create policy "own conflicts insert" on public.sync_conflicts for insert to authenticated
  with check (user_id = (select auth.uid()) and practice_id in (select private.my_practices()));

-- Changes when the database is restored from a backup. Clients that see a new
-- epoch drop their cursors and pull everything again (their queue is kept).
create table private.sync_epoch (
  singleton boolean primary key default true check (singleton),
  epoch uuid not null default gen_random_uuid()
);
insert into private.sync_epoch default values;
alter table private.sync_epoch enable row level security;

create function private.current_epoch() returns uuid
language sql stable security definer set search_path = '' as $$ select epoch from private.sync_epoch $$;

create function private.is_synced_table(p_table text) returns boolean
language sql immutable set search_path = '' as $$
  select p_table = any (array[
    'practices', 'practice_members', 'role_permissions',
    'patients', 'patient_alerts', 'services', 'appointments',
    'consultations', 'tooth_findings', 'tooth_notes', 'treatment_plans', 'treatment_items',
    'medications', 'prescriptions', 'prescription_items', 'documents',
    'invoices', 'invoice_items', 'payments',
    'suppliers', 'inventory_items', 'inventory_movements'])
$$;

-- Columns of p_table that appear in p_keys and that a client may write.
create function private.writable_columns(p_table text, p_keys jsonb) returns text[]
language sql stable set search_path = '' as $$
  select coalesce(array_agg(a.attname::text order by a.attnum), '{}')
  from pg_catalog.pg_attribute a
  where a.attrelid = format('public.%I', p_table)::regclass and a.attnum > 0 and not a.attisdropped
    and p_keys ? a.attname::text
    and a.attname not in ('id', 'practice_id', 'version', 'sync_xid', 'created_at', 'created_by', 'updated_at', 'updated_by')
$$;

-- p_ops: [{op_id, table, id, practice_id, kind: insert|update, patch: {}, base: {}}]
-- SECURITY INVOKER: every read and write below goes through the caller's RLS.
create function public.sync_push(p_ops jsonb) returns jsonb
language plpgsql security invoker set search_path = '' as $$
declare
  v_op jsonb; v_results jsonb := '[]'::jsonb; v_result jsonb;
  v_op_id uuid; v_table text; v_id uuid; v_practice uuid; v_kind text; v_patch jsonb; v_base jsonb;
  v_cols text[]; v_col text; v_current jsonb; v_norm_patch jsonb; v_norm_base jsonb; v_fields text[];
  v_key text; v_count integer; v_state text; v_message text;
begin
  if auth.uid() is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if jsonb_typeof(p_ops) <> 'array' or jsonb_array_length(p_ops) > 200 then
    raise exception 'expected an array of at most 200 operations' using errcode = '22023';
  end if;

  for v_op in select value from jsonb_array_elements(p_ops) loop
    begin
      v_op_id := (v_op ->> 'op_id')::uuid; v_table := v_op ->> 'table'; v_id := (v_op ->> 'id')::uuid;
      v_practice := (v_op ->> 'practice_id')::uuid; v_kind := v_op ->> 'kind';
      v_patch := coalesce(v_op -> 'patch', '{}'::jsonb); v_base := coalesce(v_op -> 'base', '{}'::jsonb);
      v_key := case when v_table = 'practices' then 'id' else 'practice_id' end;
      v_result := null; v_current := null;

      if v_op_id is null or v_id is null or v_practice is null then
        raise exception 'op_id, id and practice_id are required' using errcode = '22023';
      end if;
      if not coalesce(private.is_synced_table(v_table), false) then
        raise exception 'table is not synchronized' using errcode = '22023';
      end if;

      -- A device that retries while its first request still runs waits here.
      perform pg_advisory_xact_lock(hashtextextended(v_op_id::text, 0));

      select jsonb_build_object('op_id', v_op_id, 'status', status, 'duplicate', true) into v_result
      from public.sync_operations where op_id = v_op_id;

      if v_result is null then
        v_cols := private.writable_columns(v_table, v_patch);
        -- Never drop a field silently: an unknown or protected one refuses the operation.
        if cardinality(v_cols) <> (select count(*) from jsonb_object_keys(v_patch)) then
          raise exception 'patch has unknown or protected fields' using errcode = '22023';
        end if;

        if v_kind = 'insert' then
          execute format(
            'insert into public.%1$I (id, practice_id%2$s) select $1, $2%3$s from jsonb_populate_record(null::public.%1$I, $3) r on conflict (id) do nothing',
            v_table,
            (select coalesce(string_agg(format(', %I', c), ''), '') from unnest(v_cols) c),
            (select coalesce(string_agg(format(', r.%I', c), ''), '') from unnest(v_cols) c))
          using v_id, v_practice, v_patch;
          get diagnostics v_count = row_count;
          if v_count = 0 then raise exception 'id already exists' using errcode = '23505'; end if;
          v_result := jsonb_build_object('op_id', v_op_id, 'status', 'applied');

        elsif v_kind = 'update' then
          if cardinality(v_cols) = 0 then raise exception 'nothing to update' using errcode = '22023'; end if;
          execute format('select to_jsonb(t) from public.%I t where t.id = $1 and t.%I = $2 for update', v_table, v_key)
            into v_current using v_id, v_practice;
          if v_current is null then raise exception 'record not found or not permitted' using errcode = '42501'; end if;

          -- Same normalization on both sides, so formatting never looks like a change.
          execute format('select to_jsonb(r) from jsonb_populate_record(null::public.%I, $1) r', v_table) into v_norm_patch using v_patch;
          execute format('select to_jsonb(r) from jsonb_populate_record(null::public.%I, $1) r', v_table) into v_norm_base using v_base;
          v_fields := '{}';
          foreach v_col in array v_cols loop
            if not v_base ? v_col then raise exception 'base value missing for %', v_col using errcode = '22023'; end if;
            if v_current -> v_col is distinct from v_norm_base -> v_col
              and v_current -> v_col is distinct from v_norm_patch -> v_col then
              v_fields := v_fields || v_col;
            end if;
          end loop;

          if cardinality(v_fields) > 0 then
            insert into public.sync_conflicts (op_id, practice_id, entity_table, entity_id, fields, client_patch, server_values)
            values (v_op_id, v_practice, v_table, v_id, v_fields, v_patch,
              (select jsonb_object_agg(c, v_current -> c) from unnest(v_cols) c));
            v_result := jsonb_build_object('op_id', v_op_id, 'status', 'conflict', 'fields', to_jsonb(v_fields));
          else
            execute format('update public.%1$I t set %2$s from jsonb_populate_record(null::public.%1$I, $1) r where t.id = $2',
              v_table, (select string_agg(format('%1$I = r.%1$I', c), ', ') from unnest(v_cols) c))
            using v_patch, v_id;
            get diagnostics v_count = row_count;
            if v_count = 0 then raise exception 'record not found or not permitted' using errcode = '42501'; end if;
            v_result := jsonb_build_object('op_id', v_op_id, 'status', 'applied');
          end if;
        else
          raise exception 'unknown kind' using errcode = '22023';
        end if;

        insert into public.sync_operations (op_id, practice_id, entity_table, entity_id, status)
        values (v_op_id, v_practice, v_table, v_id, v_result ->> 'status');
      end if;

      -- The confirmed row lets the device store server values at once.
      execute format('select to_jsonb(t) from public.%I t where t.id = $1', v_table) into v_current using v_id;
      v_result := v_result || jsonb_build_object('row', v_current);
    exception
      -- Transient errors abort the batch, the device retries all of it.
      when serialization_failure or deadlock_detected or lock_not_available or query_canceled then raise;
      when others then
        get stacked diagnostics v_state = returned_sqlstate, v_message = message_text;
        v_result := jsonb_build_object('op_id', v_op ->> 'op_id', 'status', 'rejected', 'code', v_state, 'message', v_message);
    end;
    v_results := v_results || jsonb_build_array(v_result);
  end loop;
  return jsonb_build_object('epoch', private.current_epoch(), 'results', v_results);
end $$;

-- Rows changed after the cursor, oldest first. Rows of transactions that are still
-- open (or newer than the oldest open one) wait for the next pull, so none is skipped.
create function public.sync_pull(
  p_practice_id uuid, p_table text, p_after_xid bigint default 0,
  p_after_id uuid default '00000000-0000-0000-0000-000000000000', p_limit integer default 500
) returns jsonb language plpgsql stable security invoker set search_path = '' as $$
declare v_rows jsonb; v_limit integer := least(greatest(p_limit, 1), 1000);
begin
  if auth.uid() is null then raise exception 'not authenticated' using errcode = '42501'; end if;
  if not coalesce(private.is_synced_table(p_table), false) then
    raise exception 'table is not synchronized' using errcode = '22023';
  end if;
  execute format(
    'select coalesce(jsonb_agg(to_jsonb(s) order by s.sync_xid, s.id), ''[]''::jsonb) from (
       select * from public.%I t
       where t.%I = $1 and (t.sync_xid, t.id) > ($2, $3)
         and t.sync_xid < pg_snapshot_xmin(pg_current_snapshot())::text::bigint
       order by t.sync_xid, t.id limit $4) s',
    p_table, case when p_table = 'practices' then 'id' else 'practice_id' end)
  into v_rows using p_practice_id, p_after_xid, p_after_id, v_limit;
  return jsonb_build_object(
    'epoch', private.current_epoch(),
    'rows', v_rows,
    'cursor_xid', coalesce((v_rows -> -1 ->> 'sync_xid')::bigint, p_after_xid),
    'cursor_id', coalesce((v_rows -> -1 ->> 'id')::uuid, p_after_id),
    'has_more', jsonb_array_length(v_rows) = v_limit);
end $$;

revoke execute on all functions in schema private from public, anon;
grant execute on function private.current_epoch(), private.is_synced_table(text), private.writable_columns(text, jsonb) to authenticated;
revoke execute on function public.sync_push(jsonb), public.sync_pull(uuid, text, bigint, uuid, integer) from public, anon;
grant execute on function public.sync_push(jsonb), public.sync_pull(uuid, text, bigint, uuid, integer) to authenticated;
