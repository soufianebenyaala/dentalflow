-- Patients, medical alerts, treatment catalogue and appointments.

create extension if not exists pg_trgm with schema extensions;

create table public.patients (
  id uuid primary key,
  practice_id uuid not null references public.practices (id) on delete cascade,
  file_number text,
  full_name text not null check (length(btrim(full_name)) between 1 and 200),
  birth_date date check (birth_date > '1880-01-01'),
  sex text check (sex in ('female', 'male')),
  phone text,
  email text,
  address text,
  coverage text check (coverage in ('cnam', 'private', 'none')),
  coverage_number text,
  notes text,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  unique (practice_id, id)
);
create index patients_name_idx on public.patients using gin (full_name extensions.gin_trgm_ops);
create unique index patients_file_number_idx on public.patients (practice_id, file_number) where file_number is not null;

-- Allergies, conditions and current medication: what must be shown on clinical screens.
create table public.patient_alerts (
  id uuid primary key,
  practice_id uuid not null,
  patient_id uuid not null,
  kind text not null check (kind in ('allergy', 'condition', 'medication')),
  label text not null check (length(btrim(label)) between 1 and 300),
  -- Matches medications.contraindicated_for, e.g. 'penicillin'.
  code text,
  severity text not null default 'attention' check (severity in ('attention', 'critical')),
  details text,
  created_at timestamptz not null default now(),
  created_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  deleted_at timestamptz,
  version bigint not null default 1,
  sync_xid bigint not null default 0,
  foreign key (practice_id, patient_id) references public.patients (practice_id, id) on delete cascade
);
create index patient_alerts_patient_idx on public.patient_alerts (practice_id, patient_id);

create table public.services (
  id uuid primary key,
  practice_id uuid not null references public.practices (id) on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 200),
  category text not null default 'care' check (category in ('prevention', 'care', 'surgery', 'prosthesis', 'orthodontics', 'imaging', 'other')),
  duration_minutes integer not null default 30 check (duration_minutes between 5 and 480),
  sessions integer not null default 1 check (sessions between 1 and 50),
  price_millimes bigint not null default 0 check (price_millimes >= 0),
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

create table public.appointments (
  id uuid primary key,
  practice_id uuid not null,
  patient_id uuid not null,
  dentist_id uuid not null,
  service_id uuid,
  starts_at timestamptz not null,
  duration_minutes integer not null check (duration_minutes between 5 and 480),
  reason text,
  tooth smallint,
  room text,
  note text,
  status text not null default 'planned' check (status in ('planned', 'confirmed', 'waiting', 'in_progress', 'done', 'no_show', 'cancelled')),
  arrived_at timestamptz,
  cancel_reason text check (cancel_reason in ('patient', 'practice', 'other')),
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
  foreign key (practice_id, service_id) references public.services (practice_id, id)
);
-- Overlaps are allowed on purpose: two offline devices can book the same slot, and
-- losing a booking is worse than showing a clash. The app warns instead.
create index appointments_day_idx on public.appointments (practice_id, starts_at) where deleted_at is null;
create index appointments_patient_idx on public.appointments (practice_id, patient_id, starts_at desc);
create index appointments_dentist_idx on public.appointments (practice_id, dentist_id, starts_at);
create index appointments_service_idx on public.appointments (practice_id, service_id);

do $$ begin
  perform private.register_synced_table('patients', '{patients}', '{patients}');
  perform private.register_synced_table('patient_alerts', '{patients}', '{patients}');
  perform private.register_synced_table('services', '{agenda,odontogram,billing,team_settings}', '{odontogram,team_settings}');
  perform private.register_synced_table('appointments', '{agenda}', '{agenda}');
end $$;
