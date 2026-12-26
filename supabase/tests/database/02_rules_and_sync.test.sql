-- Money, locked records and the synchronization protocol.
begin;
create extension if not exists pgtap with schema extensions;
select plan(56);

create function pg_temp.login(p uuid) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true); end $$;
create function pg_temp.op(p_op text, p_table text, p_id text, p_kind text, p_patch jsonb, p_base jsonb default '{}') returns jsonb
language sql as $$ select public.sync_push(jsonb_build_array(jsonb_build_object('op_id', ('0f000000-0000-0000-0000-' || lpad(p_op, 12, '0')), 'table', p_table,
  'id', p_id, 'practice_id', 'aaaaaaaa-0000-0000-0000-000000000000', 'kind', p_kind, 'patch', p_patch, 'base', p_base))) -> 'results' -> 0 $$;

insert into auth.users (id, email, email_confirmed_at) values
  ('a0000000-0000-0000-0000-000000000001', 'leila@a.test', now()), ('b0000000-0000-0000-0000-000000000001', 'other@b.test', now());
select pg_temp.login('b0000000-0000-0000-0000-000000000001');
select public.create_practice('bbbbbbbb-0000-0000-0000-000000000000', 'B', 'Dr B');
select pg_temp.login('a0000000-0000-0000-0000-000000000001');
select public.create_practice('aaaaaaaa-0000-0000-0000-000000000000', 'A', 'Dr A');

-- Push: insert, retry, update, merge, conflict
select is(pg_temp.op('1', 'patients', 'aaaaaaaa-1111-0000-0000-000000000001', 'insert', '{"full_name":"Amira","phone":"118","address":"El Menzah 6"}') ->> 'status', 'applied', 'insert is applied');
select is(pg_temp.op('1', 'patients', 'aaaaaaaa-1111-0000-0000-000000000001', 'insert', '{"full_name":"Amira"}') ->> 'duplicate', 'true', 'the same operation twice is a duplicate');
select is((select count(*)::int from public.patients), 1, 'and creates one row');
select is(pg_temp.op('2', 'patients', 'aaaaaaaa-1111-0000-0000-000000000001', 'update', '{"phone":"119"}', '{"phone":"118"}') ->> 'status', 'applied', 'device 1 changes the phone');
select is(pg_temp.op('3', 'patients', 'aaaaaaaa-1111-0000-0000-000000000001', 'update', '{"address":"Ariana"}', '{"address":"El Menzah 6"}') ->> 'status', 'applied', 'device 2 changes another field: merged');
select is(pg_temp.op('4', 'patients', 'aaaaaaaa-1111-0000-0000-000000000001', 'update', '{"phone":"120"}', '{"phone":"118"}') -> 'fields', '["phone"]', 'device 3 changes the phone from an old base: conflict');
select is(pg_temp.op('4', 'patients', 'aaaaaaaa-1111-0000-0000-000000000001', 'update', '{"phone":"120"}', '{"phone":"118"}') ->> 'status', 'conflict', 'retrying a conflict stays a conflict');
select is((select phone || ',' || address || ',' || version from public.patients), '119,Ariana,3', 'the newer value is not overwritten');
select is((select client_patch ->> 'phone' || '/' || (server_values ->> 'phone') from public.sync_conflicts), '120/119', 'both versions are kept');
select is(pg_temp.op('5', 'patients', 'aaaaaaaa-1111-0000-0000-000000000001', 'update', '{"phone":"120"}', '{"phone":"119"}') ->> 'status', 'applied', 'a resolution based on the server value is applied');
select is(pg_temp.op('6', 'patients', 'aaaaaaaa-1111-0000-0000-000000000001', 'update', '{"phone":"120"}', '{"phone":"1"}') ->> 'status', 'applied', 'two devices writing the same value agree');
select is(pg_temp.op('7', 'patients', 'aaaaaaaa-1111-0000-0000-000000000001', 'update', '{"phone":"1"}') ->> 'code', '22023', 'an update without its base is refused');
select is(pg_temp.op('8', 'patients', 'aaaaaaaa-1111-0000-0000-000000000001', 'update', '{"version":9}', '{"version":1}') ->> 'code', '22023', 'protected columns are refused');
select is(pg_temp.op('9', 'patients', 'aaaaaaaa-1111-0000-0000-000000000009', 'insert', '{"full_name":""}') ->> 'code', '23514', 'an invalid record is rejected with its code');
select is(pg_temp.op('9', 'patients', 'aaaaaaaa-1111-0000-0000-000000000009', 'insert', '{"full_name":"Hedi"}') ->> 'status', 'applied', 'and can be sent again once corrected');
select is(pg_temp.op('10', 'audit_log', 'aaaaaaaa-1111-0000-0000-000000000009', 'insert', '{}') ->> 'code', '22023', 'other tables cannot be reached');

-- Timestamps compare by value, whatever their text form
select is(pg_temp.op('11', 'appointments', 'aaaaaaaa-3333-0000-0000-000000000001', 'insert', jsonb_build_object('patient_id', 'aaaaaaaa-1111-0000-0000-000000000001',
  'dentist_id', (select id from public.practice_members where is_owner and practice_id::text like 'aaaa%'), 'starts_at', '2027-01-11T09:30:00Z', 'duration_minutes', 45)) ->> 'status', 'applied', 'appointment');
select is(pg_temp.op('12', 'appointments', 'aaaaaaaa-3333-0000-0000-000000000001', 'update', '{"starts_at":"2027-01-12T09:30:00Z"}', '{"starts_at":"2027-01-11T10:30:00+01:00"}') ->> 'status', 'applied', 'same instant, other notation: no false conflict');

-- Another tenant
select pg_temp.login('b0000000-0000-0000-0000-000000000001');
select is(pg_temp.op('20', 'patients', 'aaaaaaaa-1111-0000-0000-000000000001', 'update', '{"phone":"0"}', '{"phone":"120"}') ->> 'code', '42501', 'sync_push respects tenant isolation');
select is(jsonb_array_length(public.sync_pull('aaaaaaaa-0000-0000-0000-000000000000', 'patients') -> 'rows'), 0, 'sync_pull respects tenant isolation');
select pg_temp.login('a0000000-0000-0000-0000-000000000001');
-- This test runs in one open transaction, whose rows must not be handed out yet.
select is(jsonb_array_length(public.sync_pull('aaaaaaaa-0000-0000-0000-000000000000', 'patients') -> 'rows'), 0, 'rows of an open transaction wait');

-- Invoices
select is(pg_temp.op('30', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000001', 'insert', '{"patient_id":"aaaaaaaa-1111-0000-0000-000000000001","invoice_date":"2027-01-11","total_millimes":5}') -> 'row' ->> 'total_millimes', '0', 'the client total is ignored');
select is(pg_temp.op('31', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000001', 'update', '{"status":"issued"}', '{"status":"draft"}') ->> 'code', 'DF004', 'an empty invoice cannot be issued');
select is(pg_temp.op('32', 'invoice_items', 'aaaaaaaa-5555-0000-0000-000000000001', 'insert', '{"invoice_id":"aaaaaaaa-4444-0000-0000-000000000001","label":"Composite","unit_price_millimes":120000}') ->> 'status', 'applied', 'setup');
select is(pg_temp.op('33', 'invoice_items', 'aaaaaaaa-5555-0000-0000-000000000002', 'insert', '{"invoice_id":"aaaaaaaa-4444-0000-0000-000000000001","label":"Détartrage","unit_price_millimes":80000}') ->> 'status', 'applied', 'setup');
select is(pg_temp.op('34', 'invoice_items', 'aaaaaaaa-5555-0000-0000-000000000003', 'insert', '{"invoice_id":"aaaaaaaa-4444-0000-0000-000000000001","label":"Panoramique","unit_price_millimes":35000}') ->> 'status', 'applied', 'setup');
select is(pg_temp.op('31', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000001', 'update', '{"status":"issued"}', '{"status":"draft"}') -> 'row' ->> 'number', 'FAC-2027-001', 'issuing assigns the number');
select is((select total_millimes || '/' || vat_millimes from public.invoices), '235000/15374', 'total and VAT match the design example');
select is(pg_temp.op('35', 'invoice_items', 'aaaaaaaa-5555-0000-0000-000000000001', 'update', '{"unit_price_millimes":1}', '{"unit_price_millimes":120000}') ->> 'code', 'DF002', 'issued items are locked');
select is(pg_temp.op('36', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000001', 'update', '{"note":"x"}', '{"note":null}') ->> 'code', 'DF002', 'an issued invoice is locked');
select is(pg_temp.op('37', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000001', 'update', '{"paid_millimes":235000}', '{"paid_millimes":0}') ->> 'code', 'DF003', 'the paid amount cannot be written');
select is(pg_temp.op('38', 'payments', 'aaaaaaaa-6666-0000-0000-000000000001', 'insert', '{"invoice_id":"aaaaaaaa-4444-0000-0000-000000000001","amount_millimes":100000,"method":"cash","paid_at":"2027-01-11T09:12:00Z"}') -> 'row' ->> 'receipt_number', 'REC-2027-001', 'a payment gets a receipt number');
select is((select paid_millimes from public.invoices), 100000::bigint, 'the balance follows');
select is(pg_temp.op('39', 'payments', 'aaaaaaaa-6666-0000-0000-000000000002', 'insert', '{"invoice_id":"aaaaaaaa-4444-0000-0000-000000000001","amount_millimes":135001,"method":"cash","paid_at":"2027-01-11T09:12:00Z"}') ->> 'code', 'DF005', 'overpayment is refused');
select is(pg_temp.op('40', 'payments', 'aaaaaaaa-6666-0000-0000-000000000001', 'update', '{"amount_millimes":1}', '{"amount_millimes":100000}') ->> 'code', 'DF002', 'payments are append only');
select is(pg_temp.op('41', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000001', 'update', '{"status":"cancelled","cancel_reason":"x"}', '{"status":"issued","cancel_reason":null}') ->> 'code', 'DF004', 'a paid invoice cannot be cancelled');
select is(pg_temp.op('42', 'payments', 'aaaaaaaa-6666-0000-0000-000000000003', 'insert', '{"invoice_id":"aaaaaaaa-4444-0000-0000-000000000001","amount_millimes":-100000,"method":"cash","reverses_id":"aaaaaaaa-6666-0000-0000-000000000001","paid_at":"2027-01-11T10:00:00Z"}') ->> 'status', 'applied', 'a reversal');
select is(pg_temp.op('43', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000001', 'update', '{"status":"cancelled","cancel_reason":"x"}', '{"status":"issued","cancel_reason":null}') ->> 'status', 'applied', 'then the invoice can be cancelled');

-- A treatment is invoiced once
do $$ begin
  perform pg_temp.op('a1', 'treatment_plans', 'aaaaaaaa-7777-0000-0000-000000000001', 'insert', '{"patient_id":"aaaaaaaa-1111-0000-0000-000000000001","title":"Plan"}');
  perform pg_temp.op('a2', 'treatment_items', 'aaaaaaaa-7777-0000-0000-000000000002', 'insert', '{"plan_id":"aaaaaaaa-7777-0000-0000-000000000001","label":"Composite","price_millimes":120000}');
  perform pg_temp.op('a3', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000002', 'insert', '{"patient_id":"aaaaaaaa-1111-0000-0000-000000000001","invoice_date":"2027-01-11"}');
  perform pg_temp.op('a4', 'invoice_items', 'aaaaaaaa-5555-0000-0000-000000000004', 'insert', '{"invoice_id":"aaaaaaaa-4444-0000-0000-000000000002","treatment_item_id":"aaaaaaaa-7777-0000-0000-000000000002","label":"Composite","unit_price_millimes":120000}');
  perform pg_temp.op('a5', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000003', 'insert', '{"patient_id":"aaaaaaaa-1111-0000-0000-000000000001","invoice_date":"2027-01-11"}');
  perform pg_temp.op('a6', 'invoice_items', 'aaaaaaaa-5555-0000-0000-000000000005', 'insert', '{"invoice_id":"aaaaaaaa-4444-0000-0000-000000000003","treatment_item_id":"aaaaaaaa-7777-0000-0000-000000000002","label":"Composite","unit_price_millimes":120000}');
end $$;
select is(pg_temp.op('a7', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000002', 'update', '{"status":"issued"}', '{"status":"draft"}') ->> 'status', 'applied', 'a treatment is invoiced');
select is(pg_temp.op('a8', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000003', 'update', '{"status":"issued"}', '{"status":"draft"}') ->> 'code', 'DF004', 'but not twice');
do $$ begin perform pg_temp.op('a9', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000002', 'update', '{"status":"cancelled","cancel_reason":"x"}', '{"status":"issued","cancel_reason":null}'); end $$;
select is(pg_temp.op('b0', 'invoices', 'aaaaaaaa-4444-0000-0000-000000000003', 'update', '{"status":"issued"}', '{"status":"draft"}') ->> 'status', 'applied', 'cancelling the first one frees it');

-- Stock
select is(pg_temp.op('50', 'inventory_items', 'aaaaaaaa-7777-0000-0000-000000000001', 'insert', '{"name":"Composite A2","on_hand":99}') ->> 'status', 'applied', 'setup');
select is(pg_temp.op('51', 'inventory_movements', 'aaaaaaaa-8888-0000-0000-000000000001', 'insert', '{"item_id":"aaaaaaaa-7777-0000-0000-000000000001","delta":4,"reason":"received","moved_at":"2027-01-04T09:00:00Z"}') ->> 'status', 'applied', 'setup');
select is(pg_temp.op('52', 'inventory_movements', 'aaaaaaaa-8888-0000-0000-000000000002', 'insert', '{"item_id":"aaaaaaaa-7777-0000-0000-000000000001","delta":-1,"reason":"used","moved_at":"2027-01-11T09:00:00Z"}') ->> 'status', 'applied', 'setup');
select is((select on_hand from public.inventory_items), 3, 'stock is the sum of movements');
select is(pg_temp.op('53', 'inventory_items', 'aaaaaaaa-7777-0000-0000-000000000001', 'update', '{"on_hand":50}', '{"on_hand":3}') ->> 'code', 'DF003', 'stock cannot be set directly');

-- Clinical records
select is(pg_temp.op('60', 'consultations', 'aaaaaaaa-2222-0000-0000-000000000001', 'insert', jsonb_build_object('patient_id', 'aaaaaaaa-1111-0000-0000-000000000001',
  'dentist_id', (select id from public.practice_members where is_owner and practice_id::text like 'aaaa%'), 'consulted_at', '2027-01-11T09:30:00Z')) ->> 'status', 'applied', 'setup');
select is(pg_temp.op('61', 'consultations', 'aaaaaaaa-2222-0000-0000-000000000001', 'update', '{"status":"finalized"}', '{"status":"draft"}') ->> 'code', '23514', 'a diagnosis is required to finalize');
select is(pg_temp.op('62', 'consultations', 'aaaaaaaa-2222-0000-0000-000000000001', 'update', '{"status":"finalized","diagnosis":"Carie 16"}', '{"status":"draft","diagnosis":null}') ->> 'status', 'applied', 'finalize');
select is(pg_temp.op('63', 'consultations', 'aaaaaaaa-2222-0000-0000-000000000001', 'update', '{"diagnosis":"Autre"}', '{"diagnosis":"Carie 16"}') ->> 'code', 'DF002', 'a finalized consultation is locked');
select is(pg_temp.op('64', 'tooth_findings', 'aaaaaaaa-9999-0000-0000-000000000001', 'insert', '{"patient_id":"aaaaaaaa-1111-0000-0000-000000000001","tooth":16,"condition":"caries","surfaces":["O","M"],"noted_at":"2027-01-11"}') ->> 'status', 'applied', 'a finding on tooth 16');
select is(pg_temp.op('65', 'tooth_findings', 'aaaaaaaa-9999-0000-0000-000000000002', 'insert', '{"patient_id":"aaaaaaaa-1111-0000-0000-000000000001","tooth":19,"condition":"crown","noted_at":"2027-01-11"}') ->> 'code', '23514', 'tooth 19 does not exist');

-- File numbers
select is((select file_number from public.patients where full_name = 'Amira'), 'P-0001', 'the first patient gets a file number');
select is(pg_temp.op('70', 'patients', 'aaaaaaaa-1111-0000-0000-000000000070', 'insert', '{"full_name":"Rim","file_number":"P-0001","no_known_allergies":true}') -> 'row' ->> 'file_number', 'P-0003', 'the number of a device is replaced by the next one');
select is(pg_temp.op('71', 'patients', 'aaaaaaaa-1111-0000-0000-000000000070', 'update', '{"file_number":"P-9999"}', jsonb_build_object('file_number', (select file_number from public.patients where full_name = 'Rim'))) ->> 'code', 'DF003', 'and cannot be changed');
select is(pg_temp.op('72', 'patients', 'aaaaaaaa-1111-0000-0000-000000000070', 'update', '{"phone":"5"}', '{"phone":null}') ->> 'status', 'applied', 'other fields can');
select * from finish();
rollback;
