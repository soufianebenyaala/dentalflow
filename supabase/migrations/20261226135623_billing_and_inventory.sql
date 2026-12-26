-- Invoices, payments, suppliers and stock. Amounts are integers in millimes.

create table public.document_counters (
  practice_id uuid not null references public.practices (id) on delete cascade,
  kind text not null check (kind in ('invoice', 'receipt')),
  year integer not null,
  last_number integer not null default 0,
  primary key (practice_id, kind, year)
);
alter table public.document_counters enable row level security;
revoke all on public.document_counters from anon, authenticated;
grant all on public.document_counters to service_role;
comment on table public.document_counters is 'Written only by private.next_document_number. No client policy on purpose.';

create table public.invoices (
  id uuid primary key,
  practice_id uuid not null references public.practices (id) on delete cascade,
  patient_id uuid not null,
  plan_id uuid,
  -- Null until the server issues the invoice: numbers must never collide or skip.
  number text,
  status text not null default 'draft' check (status in ('draft', 'issued', 'cancelled')),
  invoice_date date not null,
  issued_at timestamptz,
  vat_rate_bp integer check (vat_rate_bp between 0 and 10000),
  total_millimes bigint not null default 0,
  vat_millimes bigint not null default 0,
  paid_millimes bigint not null default 0,
  note text,
  cancel_reason text,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, id),
  unique (practice_id, number),
  check (status = 'draft' or number is not null),
  foreign key (practice_id, patient_id) references public.patients (practice_id, id),
  foreign key (practice_id, plan_id) references public.treatment_plans (practice_id, id)
);
create index invoices_patient_idx on public.invoices (practice_id, patient_id);
create index invoices_date_idx on public.invoices (practice_id, invoice_date desc);
create index invoices_plan_idx on public.invoices (practice_id, plan_id);

create table public.invoice_items (
  id uuid primary key,
  practice_id uuid not null,
  invoice_id uuid not null,
  service_id uuid,
  treatment_item_id uuid,
  label text not null,
  tooth smallint check (tooth is null or private.is_fdi_tooth(tooth)),
  quantity integer not null default 1 check (quantity between 1 and 999),
  unit_price_millimes bigint not null check (unit_price_millimes >= 0),
  position integer not null default 0,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  foreign key (practice_id, invoice_id) references public.invoices (practice_id, id),
  foreign key (practice_id, service_id) references public.services (practice_id, id),
  foreign key (practice_id, treatment_item_id) references public.treatment_items (practice_id, id)
);
create index invoice_items_invoice_idx on public.invoice_items (practice_id, invoice_id);
create index invoice_items_service_idx on public.invoice_items (practice_id, service_id);
create index invoice_items_treatment_idx on public.invoice_items (practice_id, treatment_item_id);

create table public.payments (
  id uuid primary key,
  practice_id uuid not null,
  invoice_id uuid not null,
  receipt_number text,
  -- Negative only for a reversal, which points at the payment it cancels.
  amount_millimes bigint not null check (amount_millimes <> 0),
  method text not null check (method in ('cash', 'card', 'cheque', 'transfer')),
  reference text,
  paid_at timestamptz not null,
  reverses_id uuid,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz check (deleted_at is null),
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, id),
  unique (practice_id, receipt_number),
  unique (practice_id, reverses_id),
  check ((reverses_id is null and amount_millimes > 0) or (reverses_id is not null and amount_millimes < 0)),
  foreign key (practice_id, invoice_id) references public.invoices (practice_id, id),
  foreign key (practice_id, reverses_id) references public.payments (practice_id, id)
);
create index payments_invoice_idx on public.payments (practice_id, invoice_id);
create index payments_date_idx on public.payments (practice_id, paid_at desc);

create table public.suppliers (
  id uuid primary key,
  practice_id uuid not null references public.practices (id) on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 200),
  phone text,
  email text,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, id)
);

create table public.inventory_items (
  id uuid primary key,
  practice_id uuid not null references public.practices (id) on delete cascade,
  supplier_id uuid,
  name text not null check (length(btrim(name)) between 1 and 200),
  category text not null default 'other' check (category in ('restoration', 'anesthesia', 'hygiene', 'instruments', 'prosthesis', 'other')),
  alert_threshold integer not null default 0 check (alert_threshold >= 0),
  purchase_price_millimes bigint check (purchase_price_millimes >= 0),
  expires_on date,
  -- Sum of movements, maintained by trigger. May go below zero after offline use.
  on_hand integer not null default 0,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, id),
  foreign key (practice_id, supplier_id) references public.suppliers (practice_id, id)
);
create index inventory_items_supplier_idx on public.inventory_items (practice_id, supplier_id);

create table public.inventory_movements (
  id uuid primary key,
  practice_id uuid not null,
  item_id uuid not null,
  delta integer not null check (delta <> 0),
  reason text not null check (reason in ('received', 'used', 'correction')),
  note text,
  moved_at timestamptz not null,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz check (deleted_at is null),
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  foreign key (practice_id, item_id) references public.inventory_items (practice_id, id)
);
create index inventory_movements_item_idx on public.inventory_movements (practice_id, item_id, moved_at desc);

-- Rules -------------------------------------------------------------------------

create function private.next_document_number(p_practice uuid, p_kind text, p_on date) returns text
language plpgsql security definer set search_path = '' as $$
declare v_n integer; v_prefix text; v_year integer := extract(year from p_on);
begin
  insert into public.document_counters as c (practice_id, kind, year, last_number) values (p_practice, p_kind, v_year, 1)
  on conflict (practice_id, kind, year) do update set last_number = c.last_number + 1
  returning last_number into v_n;
  select case p_kind when 'invoice' then invoice_prefix else receipt_prefix end into v_prefix from public.practices where id = p_practice;
  return format('%s-%s-%s', v_prefix, v_year, lpad(v_n::text, greatest(3, length(v_n::text)), '0'));
end $$;

-- Ledger triggers write server-computed columns; this flag tells the guard so.
create function private.guard_invoice() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_ledger boolean := coalesce(current_setting('dentalflow.ledger', true), '') = 'on';
begin
  if tg_op = 'INSERT' then
    if new.status <> 'draft' then raise exception 'an invoice starts as a draft' using errcode = 'DF003'; end if;
    new.number := null; new.issued_at := null; new.total_millimes := 0; new.vat_millimes := 0; new.paid_millimes := 0;
    return new;
  end if;
  if v_ledger then return new; end if;

  if new.paid_millimes <> old.paid_millimes or new.total_millimes <> old.total_millimes
    or new.vat_millimes <> old.vat_millimes or new.number is distinct from old.number
    or new.issued_at is distinct from old.issued_at then
    raise exception 'server computed invoice field' using errcode = 'DF003';
  end if;

  if old.status = 'draft' and new.status = 'issued' then
    select coalesce(sum(quantity * unit_price_millimes), 0) into new.total_millimes
    from public.invoice_items where invoice_id = new.id and deleted_at is null;
    if new.total_millimes = 0 then raise exception 'an issued invoice needs items' using errcode = 'DF004'; end if;
    select vat_rate_bp into new.vat_rate_bp from public.practices where id = new.practice_id;
    -- Prices include VAT, as in the design ("Dont TVA 7 %").
    new.vat_millimes := round(new.total_millimes::numeric * new.vat_rate_bp / (10000 + new.vat_rate_bp));
    new.issued_at := now();
    new.number := private.next_document_number(new.practice_id, 'invoice', new.invoice_date);
  elsif old.status = 'draft' then
    if new.status = 'cancelled' then raise exception 'delete a draft instead of cancelling it' using errcode = 'DF003'; end if;
  elsif old.status = 'issued' and new.status = 'cancelled' then
    if old.paid_millimes <> 0 then raise exception 'reverse the payments first' using errcode = 'DF004'; end if;
    if length(btrim(coalesce(new.cancel_reason, ''))) = 0 then raise exception 'a reason is required' using errcode = 'DF004'; end if;
    if (to_jsonb(new) - 'status' - 'cancel_reason') is distinct from (to_jsonb(old) - 'status' - 'cancel_reason') then
      raise exception 'invoice is issued' using errcode = 'DF002';
    end if;
  else
    raise exception 'invoice is issued' using errcode = 'DF002';
  end if;
  return new;
end $$;
create trigger a_guard_invoice before insert or update on public.invoices for each row execute function private.guard_invoice();

create function private.guard_invoice_item() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  -- Share lock: an item cannot slip in while the invoice is being issued.
  perform 1 from public.invoices where id = new.invoice_id and practice_id = new.practice_id for share;
  if exists (select 1 from public.invoices i where i.status <> 'draft'
      and i.id in (new.invoice_id, case when tg_op = 'UPDATE' then old.invoice_id end)) then
    raise exception 'invoice is issued' using errcode = 'DF002';
  end if;
  return new;
end $$;
create trigger a_guard_item before insert or update on public.invoice_items for each row execute function private.guard_invoice_item();

create function private.guard_payment() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_inv public.invoices; v_orig public.payments;
begin
  if tg_op = 'UPDATE' then raise exception 'payments are append only' using errcode = 'DF002'; end if;
  select * into v_inv from public.invoices where id = new.invoice_id and practice_id = new.practice_id for update;
  if not found or v_inv.status <> 'issued' then raise exception 'invoice is not open' using errcode = 'DF004'; end if;
  if new.reverses_id is not null then
    select * into v_orig from public.payments where id = new.reverses_id and practice_id = new.practice_id;
    if not found or v_orig.invoice_id <> new.invoice_id or v_orig.reverses_id is not null or new.amount_millimes <> -v_orig.amount_millimes then
      raise exception 'invalid reversal' using errcode = 'DF004';
    end if;
  elsif v_inv.paid_millimes + new.amount_millimes > v_inv.total_millimes then
    raise exception 'payment exceeds the balance' using errcode = 'DF005';
  end if;
  new.receipt_number := private.next_document_number(new.practice_id, 'receipt', (new.paid_at at time zone
    (select timezone from public.practices where id = new.practice_id))::date);
  return new;
end $$;
create trigger a_guard_payment before insert or update on public.payments for each row execute function private.guard_payment();

create function private.apply_payment() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform set_config('dentalflow.ledger', 'on', true);
  update public.invoices set paid_millimes = paid_millimes + new.amount_millimes where id = new.invoice_id;
  perform set_config('dentalflow.ledger', '', true);
  return null;
end $$;
create trigger b_apply_payment after insert on public.payments for each row execute function private.apply_payment();

create function private.guard_inventory_item() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' then new.on_hand := 0;
  elsif new.on_hand <> old.on_hand and coalesce(current_setting('dentalflow.ledger', true), '') <> 'on' then
    raise exception 'stock changes through movements' using errcode = 'DF003';
  end if;
  return new;
end $$;
create trigger a_guard_item before insert or update on public.inventory_items for each row execute function private.guard_inventory_item();

create function private.apply_movement() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'UPDATE' then raise exception 'stock movements are append only' using errcode = 'DF002'; end if;
  perform set_config('dentalflow.ledger', 'on', true);
  update public.inventory_items set on_hand = on_hand + new.delta where id = new.item_id;
  perform set_config('dentalflow.ledger', '', true);
  return null;
end $$;
create trigger b_apply_movement after insert or update on public.inventory_movements for each row execute function private.apply_movement();

do $$ begin
  perform private.register_synced_table('invoices', '{billing}', '{billing}');
  perform private.register_synced_table('invoice_items', '{billing}', '{billing}');
  perform private.register_synced_table('payments', '{billing}', '{billing}');
  perform private.register_synced_table('suppliers', '{inventory}', '{inventory}');
  perform private.register_synced_table('inventory_items', '{inventory}', '{inventory}');
  perform private.register_synced_table('inventory_movements', '{inventory}', '{inventory}');
end $$;

revoke execute on all functions in schema private from public, anon;
