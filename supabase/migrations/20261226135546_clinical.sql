-- Consultations, odontogram, treatment plans, prescriptions, documents.

create function private.is_fdi_tooth(t smallint) returns boolean
language sql immutable set search_path = '' as $$
  select (t / 10 between 1 and 4 and t % 10 between 1 and 8) or (t / 10 between 5 and 8 and t % 10 between 1 and 5)
$$;
grant execute on function private.is_fdi_tooth(smallint) to authenticated, service_role;

alter table public.appointments add constraint appointments_tooth_check check (tooth is null or private.is_fdi_tooth(tooth));

create table public.consultations (
  id uuid primary key,
  practice_id uuid not null,
  patient_id uuid not null,
  dentist_id uuid not null,
  appointment_id uuid,
  consulted_at timestamptz not null,
  symptoms text,
  examination text,
  diagnosis text,
  procedures text,
  notes text,
  next_visit text check (next_visit in ('none', '2w', '3m', '6m')),
  status text not null default 'draft' check (status in ('draft', 'finalized')),
  finalized_at timestamptz,
  -- A correction to a finalized record is a new row that points at the original.
  amends_id uuid,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, id),
  check (status = 'draft' or length(btrim(coalesce(diagnosis, ''))) > 0),
  foreign key (practice_id, patient_id) references public.patients (practice_id, id),
  foreign key (practice_id, dentist_id) references public.practice_members (practice_id, id),
  foreign key (practice_id, appointment_id) references public.appointments (practice_id, id),
  foreign key (practice_id, amends_id) references public.consultations (practice_id, id)
);
create index consultations_patient_idx on public.consultations (practice_id, patient_id, consulted_at desc);
create index consultations_dentist_idx on public.consultations (practice_id, dentist_id);
create index consultations_appointment_idx on public.consultations (practice_id, appointment_id);
create index consultations_amends_idx on public.consultations (practice_id, amends_id);

create table public.tooth_findings (
  id uuid primary key,
  practice_id uuid not null,
  patient_id uuid not null,
  tooth smallint not null check (private.is_fdi_tooth(tooth)),
  condition text not null check (condition in ('caries', 'filling', 'crown', 'root_canal', 'to_extract', 'missing', 'implant', 'sealant')),
  -- V vestibular, O occlusal/incisal, L lingual or palatal, M mesial, D distal.
  surfaces text[] not null default '{}' check (surfaces <@ array['V', 'O', 'L', 'M', 'D']),
  noted_at date not null,
  resolved_at date,
  consultation_id uuid,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  check (condition not in ('caries', 'filling', 'sealant') or cardinality(surfaces) > 0),
  foreign key (practice_id, patient_id) references public.patients (practice_id, id),
  foreign key (practice_id, consultation_id) references public.consultations (practice_id, id)
);
create index tooth_findings_patient_idx on public.tooth_findings (practice_id, patient_id, tooth);
create index tooth_findings_consultation_idx on public.tooth_findings (practice_id, consultation_id);

create table public.tooth_notes (
  id uuid primary key,
  practice_id uuid not null,
  patient_id uuid not null,
  tooth smallint not null check (private.is_fdi_tooth(tooth)),
  body text not null,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  foreign key (practice_id, patient_id) references public.patients (practice_id, id)
);
create index tooth_notes_patient_idx on public.tooth_notes (practice_id, patient_id, tooth);

create table public.treatment_plans (
  id uuid primary key,
  practice_id uuid not null,
  patient_id uuid not null,
  title text not null,
  status text not null default 'proposed' check (status in ('proposed', 'accepted', 'completed', 'cancelled')),
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, id),
  foreign key (practice_id, patient_id) references public.patients (practice_id, id)
);
create index treatment_plans_patient_idx on public.treatment_plans (practice_id, patient_id);

create table public.treatment_items (
  id uuid primary key,
  practice_id uuid not null,
  plan_id uuid not null,
  service_id uuid,
  dentist_id uuid,
  appointment_id uuid,
  label text not null,
  tooth smallint check (tooth is null or private.is_fdi_tooth(tooth)),
  surfaces text[] not null default '{}' check (surfaces <@ array['V', 'O', 'L', 'M', 'D']),
  price_millimes bigint not null default 0 check (price_millimes >= 0),
  status text not null default 'planned' check (status in ('planned', 'in_progress', 'done', 'cancelled')),
  completed_at timestamptz,
  position integer not null default 0,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, id),
  foreign key (practice_id, plan_id) references public.treatment_plans (practice_id, id),
  foreign key (practice_id, service_id) references public.services (practice_id, id),
  foreign key (practice_id, dentist_id) references public.practice_members (practice_id, id),
  foreign key (practice_id, appointment_id) references public.appointments (practice_id, id)
);
create index treatment_items_plan_idx on public.treatment_items (practice_id, plan_id);
create index treatment_items_service_idx on public.treatment_items (practice_id, service_id);
create index treatment_items_dentist_idx on public.treatment_items (practice_id, dentist_id);
create index treatment_items_appointment_idx on public.treatment_items (practice_id, appointment_id);

create table public.medications (
  id uuid primary key,
  practice_id uuid not null references public.practices (id) on delete cascade,
  name text not null,
  drug_class text,
  contraindicated_for text[] not null default '{}',
  default_dose text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, id)
);

create table public.prescriptions (
  id uuid primary key,
  practice_id uuid not null,
  patient_id uuid not null,
  dentist_id uuid not null,
  consultation_id uuid,
  prescribed_on date not null,
  language text not null default 'fr' check (language in ('fr', 'ar')),
  instructions text,
  status text not null default 'draft' check (status in ('draft', 'finalized')),
  finalized_at timestamptz,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, id),
  foreign key (practice_id, patient_id) references public.patients (practice_id, id),
  foreign key (practice_id, dentist_id) references public.practice_members (practice_id, id),
  foreign key (practice_id, consultation_id) references public.consultations (practice_id, id)
);
create index prescriptions_patient_idx on public.prescriptions (practice_id, patient_id, prescribed_on desc);
create index prescriptions_dentist_idx on public.prescriptions (practice_id, dentist_id);
create index prescriptions_consultation_idx on public.prescriptions (practice_id, consultation_id);

create table public.prescription_items (
  id uuid primary key,
  practice_id uuid not null,
  prescription_id uuid not null,
  medication_id uuid,
  -- Name and dose are copied, so later catalogue edits never alter a prescription.
  name text not null,
  dose text,
  frequency text,
  duration_days integer check (duration_days between 1 and 365),
  instructions text,
  position integer not null default 0,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  foreign key (practice_id, prescription_id) references public.prescriptions (practice_id, id),
  foreign key (practice_id, medication_id) references public.medications (practice_id, id)
);
create index prescription_items_parent_idx on public.prescription_items (practice_id, prescription_id);
create index prescription_items_medication_idx on public.prescription_items (practice_id, medication_id);

create table public.documents (
  id uuid primary key,
  practice_id uuid not null,
  patient_id uuid not null,
  kind text not null check (kind in ('xray', 'photo', 'pdf')),
  title text not null,
  mime_type text not null check (mime_type in ('image/jpeg', 'image/png', 'application/pdf', 'application/dicom')),
  size_bytes bigint not null check (size_bytes between 1 and 52428800),
  sha256 text check (sha256 ~ '^[0-9a-f]{64}$'),
  taken_on date,
  caption text,
  -- Set by the client once the file itself reached Storage.
  uploaded_at timestamptz,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, id),
  foreign key (practice_id, patient_id) references public.patients (practice_id, id)
);
create index documents_patient_idx on public.documents (practice_id, patient_id);

-- Finalized records are locked --------------------------------------------------

create function private.lock_finalized() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and old.status = 'finalized' then
    raise exception '% is finalized', tg_table_name using errcode = 'DF002';
  end if;
  if new.status = 'finalized' then new.finalized_at := coalesce(new.finalized_at, now()); end if;
  return new;
end $$;
create trigger a_lock_finalized before insert or update on public.consultations for each row execute function private.lock_finalized();
create trigger a_lock_finalized before insert or update on public.prescriptions for each row execute function private.lock_finalized();

create function private.lock_prescription_items() returns trigger
language plpgsql set search_path = '' as $$
begin
  if exists (select 1 from public.prescriptions p where p.status = 'finalized'
      and p.id in (new.prescription_id, case when tg_op = 'UPDATE' then old.prescription_id end)) then
    raise exception 'prescription is finalized' using errcode = 'DF002';
  end if;
  return new;
end $$;
create trigger a_lock_parent before insert or update on public.prescription_items for each row execute function private.lock_prescription_items();

do $$ begin
  perform private.register_synced_table('consultations', '{clinical_notes}', '{clinical_notes}');
  perform private.register_synced_table('tooth_findings', '{odontogram}', '{odontogram}');
  perform private.register_synced_table('tooth_notes', '{odontogram}', '{odontogram}');
  perform private.register_synced_table('treatment_plans', '{odontogram,billing}', '{odontogram}');
  perform private.register_synced_table('treatment_items', '{odontogram,billing}', '{odontogram}');
  perform private.register_synced_table('medications', '{prescriptions}', '{prescriptions}');
  perform private.register_synced_table('prescriptions', '{prescriptions}', '{prescriptions}');
  perform private.register_synced_table('prescription_items', '{prescriptions}', '{prescriptions}');
  perform private.register_synced_table('documents', '{patients}', '{patients}');
end $$;

-- Files: <practice_id>/<patient_id>/<document_id> -------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('patient-documents', 'patient-documents', false, 52428800, array['image/jpeg', 'image/png', 'application/pdf', 'application/dicom'])
on conflict (id) do nothing;

create function private.can_use_document_path(p_name text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
begin
  if p_name !~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then return false; end if;
  return exists (
    select 1 from public.documents d
    where d.id = right(p_name, 36)::uuid
      and p_name = d.practice_id || '/' || d.patient_id || '/' || d.id
      and d.deleted_at is null
      and d.practice_id in (select private.practices_with('patients')));
end $$;
revoke execute on function private.can_use_document_path(text) from public, anon;
grant execute on function private.can_use_document_path(text) to authenticated;

create policy "practice documents read" on storage.objects for select to authenticated
  using (bucket_id = 'patient-documents' and private.can_use_document_path(name));
create policy "practice documents upload" on storage.objects for insert to authenticated
  with check (bucket_id = 'patient-documents' and private.can_use_document_path(name));
