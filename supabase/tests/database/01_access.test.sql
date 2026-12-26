-- Tenant isolation, roles and the absence of hard deletes.
begin;
create extension if not exists pgtap with schema extensions;
select plan(45);

create function pg_temp.login(p uuid) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true); end $$;
create function pg_temp.logout() returns void language plpgsql as $$ begin
  perform set_config('role', 'postgres', true); perform set_config('request.jwt.claims', '', true); end $$;

insert into auth.users (id, email, email_confirmed_at) values
  ('a0000000-0000-0000-0000-000000000001', 'leila@a.test', now()),
  ('a0000000-0000-0000-0000-000000000002', 'ines@a.test', now()),
  ('a0000000-0000-0000-0000-000000000003', 'karim@a.test', now()),
  ('b0000000-0000-0000-0000-000000000001', 'other@b.test', now()),
  ('c0000000-0000-0000-0000-000000000001', 'unconfirmed@a.test', null);

select is((select count(*)::int from public.profiles where id::text ~ '^[abc]0000000-'), 5, 'a profile is created for each account');

-- Structure
select is_empty($$ select c.relname from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and not c.relrowsecurity $$, 'RLS is on for every public table');
select is_empty($$ select table_name || ' ' || privilege_type from information_schema.role_table_grants
  where table_schema = 'public' and grantee = 'anon' $$, 'anon has no table grant');
select is_empty($$ select table_name || ' ' || privilege_type from information_schema.role_table_grants
  where table_schema = 'public' and grantee = 'authenticated' and privilege_type in ('DELETE', 'TRUNCATE') $$, 'clients cannot hard delete');
select is_empty($$ select tablename from pg_policies where schemaname = 'public' and cmd in ('DELETE', 'ALL') $$, 'no delete policy exists');
select is_empty($$ select p.proname from pg_proc p where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
  and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
  and has_function_privilege('anon', p.oid, 'execute') $$, 'anon can execute none of our functions');
select is_empty($$ select p.proname from pg_proc p where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
  and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
  and p.prosecdef and not coalesce(p.proconfig, '{}') && array['search_path=""'] $$, 'definer functions pin search_path');

-- Practices
select pg_temp.login('a0000000-0000-0000-0000-000000000001');
select lives_ok($$ select public.create_practice('aaaaaaaa-0000-0000-0000-000000000000', 'Cabinet A', 'Dr A') $$, 'owner creates a practice');
select lives_ok($$ select public.create_practice('aaaaaaaa-0000-0000-0000-000000000000', 'Cabinet A', 'Dr A') $$, 'creating it twice is harmless');
select is((select count(*)::int from public.role_permissions), 27, 'default permissions: 3 roles by 9 keys');
select throws_ok($$ insert into public.practices (name) values ('x') $$, '42501', null, 'no direct insert on practices');
select pg_temp.login('b0000000-0000-0000-0000-000000000001');
select throws_ok($$ select public.create_practice('aaaaaaaa-0000-0000-0000-000000000000', 'Steal', 'Dr B') $$, '23505', null, 'an existing practice id cannot be claimed');
select lives_ok($$ select public.create_practice('bbbbbbbb-0000-0000-0000-000000000000', 'Cabinet B', 'Dr B') $$, 'second tenant');

-- Invitations
select pg_temp.login('a0000000-0000-0000-0000-000000000001');
select lives_ok($$ select public.invite_member('aaaaaaaa-0000-0000-0000-000000000000', ' Ines@A.test ', 'secretary') $$, 'owner invites a secretary');
select lives_ok($$ select public.invite_member('aaaaaaaa-0000-0000-0000-000000000000', 'karim@a.test', 'assistant') $$, 'owner invites an assistant');
select lives_ok($$ select public.invite_member('aaaaaaaa-0000-0000-0000-000000000000', 'unconfirmed@a.test', 'dentist') $$, 'owner invites an unconfirmed address');
select throws_ok($$ select public.invite_member('bbbbbbbb-0000-0000-0000-000000000000', 'x@a.test', 'dentist') $$, '42501', null, 'cannot invite into another practice');
select pg_temp.login('c0000000-0000-0000-0000-000000000001');
select is((select count(*)::int from public.my_invitations()), 0, 'an unconfirmed e-mail sees no invitation');
select pg_temp.login('b0000000-0000-0000-0000-000000000001');
select is((select count(*)::int from public.my_invitations()), 0, 'another account sees no invitation');
select pg_temp.login('a0000000-0000-0000-0000-000000000002');
select is((select public.accept_invitation(id, 'Ines') from public.my_invitations()), 'aaaaaaaa-0000-0000-0000-000000000000', 'secretary joins');
select pg_temp.login('a0000000-0000-0000-0000-000000000003');
select is((select public.accept_invitation(id, 'Karim') from public.my_invitations()), 'aaaaaaaa-0000-0000-0000-000000000000', 'assistant joins');

-- Tenant isolation
select pg_temp.login('a0000000-0000-0000-0000-000000000002');
select lives_ok($$ insert into public.patients (id, practice_id, full_name) values ('aaaaaaaa-1111-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000000', 'Patient A') $$, 'secretary adds a patient');
select pg_temp.login('b0000000-0000-0000-0000-000000000001');
select is((select count(*)::int from public.patients), 0, 'tenant B reads nothing of A');
select throws_ok($$ insert into public.patients (id, practice_id, full_name) values (gen_random_uuid(), 'aaaaaaaa-0000-0000-0000-000000000000', 'x') $$, '42501', null, 'tenant B cannot insert into A');
select is_empty($$ update public.patients set full_name = 'hacked' where id = 'aaaaaaaa-1111-0000-0000-000000000001' returning 1 $$, 'tenant B cannot update A');
select throws_ok($$ delete from public.patients $$, '42501', null, 'delete is refused');
select throws_ok($$ insert into public.patient_alerts (id, practice_id, patient_id, kind, label)
  values (gen_random_uuid(), 'bbbbbbbb-0000-0000-0000-000000000000', 'aaaaaaaa-1111-0000-0000-000000000001', 'allergy', 'x') $$, '23503', null, 'a child row cannot point into another tenant');
select is((select count(*)::int from public.practice_members), 1, 'tenant B sees only its own members');

-- Roles
select pg_temp.login('a0000000-0000-0000-0000-000000000001');
select lives_ok($$ insert into public.consultations (id, practice_id, patient_id, dentist_id, consulted_at, notes)
  select 'aaaaaaaa-2222-0000-0000-000000000001', practice_id, 'aaaaaaaa-1111-0000-0000-000000000001', id, now(), 'secret' from public.practice_members where is_owner $$, 'dentist writes a consultation');
select pg_temp.login('a0000000-0000-0000-0000-000000000002');
select is((select count(*)::int from public.consultations), 0, 'secretary cannot read clinical notes');
select is_empty($$ update public.role_permissions set allowed = true where permission = 'clinical_notes' returning 1 $$, 'secretary cannot grant permissions');
select throws_ok($$ update public.practice_members set role = 'dentist' where user_id = auth.uid() $$, '42501', null, 'nobody changes a role directly');
select throws_ok($$ select public.set_member_access((select id from public.practice_members where role = 'assistant'), 'dentist', 'active') $$, '42501', null, 'secretary cannot change access');
select is((select count(*)::int from public.audit_log), 0, 'secretary cannot read the audit log');
select pg_temp.login('a0000000-0000-0000-0000-000000000001');
select isnt_empty($$ update public.role_permissions set allowed = true where role = 'secretary' and permission = 'clinical_notes' returning 1 $$, 'owner grants a permission');
select pg_temp.login('a0000000-0000-0000-0000-000000000002');
select is((select count(*)::int from public.consultations), 1, 'the grant applies at once');
select isnt_empty($$ select 1 from public.audit_log where entity_table = 'consultations' $$, 'whoever reads consultations sees their history');
select is_empty($$ select 1 from public.audit_log where entity_table <> 'consultations' $$, 'and no other history');
select pg_temp.login('a0000000-0000-0000-0000-000000000001');
select lives_ok($$ select public.set_member_access((select id from public.practice_members where role = 'secretary'), 'secretary', 'suspended') $$, 'owner suspends the secretary');
select is((select changed_fields from public.audit_log where entity_table = 'consultations'), array['consulted_at', 'dentist_id', 'notes', 'patient_id', 'status'], 'audit keeps field names, never values');
select pg_temp.login('a0000000-0000-0000-0000-000000000002');
select is((select count(*)::int from public.patients), 0, 'a suspended member loses access at once');

-- Files
select pg_temp.login('a0000000-0000-0000-0000-000000000001');
select throws_ok($$ update public.practices set deleted_at = now() $$, '42501', null, 'a practice cannot be closed by a routine update');
select lives_ok($$ insert into public.documents (id, practice_id, patient_id, kind, title, mime_type, size_bytes) values
  ('aaaaaaaa-dddd-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000000', 'aaaaaaaa-1111-0000-0000-000000000001', 'xray', 'Panoramique', 'image/jpeg', 10) $$, 'document record');
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('patient-documents',
  'aaaaaaaa-0000-0000-0000-000000000000/aaaaaaaa-1111-0000-0000-000000000001/aaaaaaaa-dddd-0000-0000-000000000001') $$, 'its file uploads under the matching path');
select pg_temp.login('b0000000-0000-0000-0000-000000000001');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('patient-documents', 'aaaaaaaa-0000-0000-0000-000000000000/x/y') $$, '42501', null, 'no upload into another practice');
select pg_temp.logout();
select * from finish();
rollback;
