# Tasks

Statuses: `NOT_STARTED`, `IN_PROGRESS`, `BLOCKED`, `REVIEW`, `COMPLETED`. `REVIEW` means the work is done and something outside it remains, such as an owner setting or a merge.

A task file is written when the task is close. Later tasks are only listed here. Order follows the dependencies, not the numbers.

| Task | Description | Depends on | Priority | Status | Done | Main files |
| --- | --- | --- | --- | --- | --- | --- |
| [T0001](T0001.md) | Project discovery and assessment | | HIGH | COMPLETED | 100 % | `docs/project_assessment.md` |
| [T0002](T0002.md) | Application architecture | T0001 | HIGH | COMPLETED | 100 % | `docs/*.md` |
| [T0003](T0003.md) | Documentation structure | T0001 | HIGH | COMPLETED | 100 % | `docs/` |
| [T0004](T0004.md) | Supabase project | T0002 | HIGH | REVIEW | 80 % | `docs/supabase_setup.md` |
| [T0005](T0005.md) | Database schema and access rules | T0004 | HIGH | REVIEW | 95 % | `supabase/` |
| [T0007](T0007.md) | Flutter foundation | T0002 | HIGH | REVIEW | 95 % | `lib/app`, `lib/core` |
| [T0008](T0008.md) | Local database and synchronization | T0005, T0007 | HIGH | REVIEW | 95 % | `lib/core/{database,sync}` |
| [T0006](T0006.md) | Authentication and practice setup | T0005, T0007, T0008 | HIGH | REVIEW | 90 % | `lib/features/authentication` |
| [T0009](T0009.md) | Design system components | T0007 | HIGH | REVIEW | 95 % | `lib/core/widgets` |
| [T0010](T0010.md) | Patients | T0006, T0009 | HIGH | REVIEW | 95 % | `lib/features/patients` |
| [T0011](T0011.md) | Appointments | T0010 | HIGH | REVIEW | 95 % | `lib/features/appointments` |
| [T0012](T0012.md) | Medical records | T0011 | HIGH | REVIEW | 95 % | `lib/features/medical_records` |
| [T0013](T0013.md) | Odontogram | T0010 | HIGH | REVIEW | 95 % | `lib/features/odontogram` |
| [T0017](T0017.md) | Treatments | T0013 | HIGH | REVIEW | 95 % | `lib/features/treatments` |
| [T0014](T0014.md) | Prescriptions | T0012 | MEDIUM | REVIEW | 95 % | `lib/features/prescriptions` |
| [T0015](T0015.md) | Documents and file transfer | T0010 | MEDIUM | REVIEW | 95 % | `lib/features/documents` |
| [T0016](T0016.md) | Billing and payments | T0017 | HIGH | REVIEW | 95 % | `lib/features/billing` |
| [T0018](T0018.md) | Inventory | T0009 | MEDIUM | REVIEW | 95 % | `lib/features/inventory` |
| [T0020](T0020.md) | Dashboard | T0011, T0016 | MEDIUM | REVIEW | 95 % | `lib/features/dashboard` |
| [T0025](T0025.md) | Reports | T0016 | MEDIUM | REVIEW | 95 % | `lib/features/reports` |
| [T0021](T0021.md) | Staff and permissions | T0006 | MEDIUM | REVIEW | 95 % | `lib/features/staff` |
| [T0019](T0019.md) | Settings, fingerprint and face | T0006 | MEDIUM | REVIEW | 90 % | `lib/features/settings` |
| [T0023](T0023.md) | Synchronization screens | T0008, T0009 | MEDIUM | REVIEW | 95 % | `lib/features/synchronization` |
| [T0026](T0026.md) | Desktop top bar: search, quick creation, notifications | T0020 | MEDIUM | REVIEW | 95 % | `lib/app/shell/top_bar` |
| T0027 | Synchronization in the background, to try on a device | T0023 | LOW | BLOCKED | 0 % | [protocol](../synchronization.md) |
| T0022 | Subscription | Owner decision | LOW | BLOCKED | 0 % | [feature](../features/subscription.md) |
| T0024 | Release preparation | All, ADR-0004 | HIGH | BLOCKED | 0 % | [deployment](../deployment.md) |
