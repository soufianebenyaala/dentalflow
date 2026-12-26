# Tasks

Statuses: `NOT_STARTED`, `IN_PROGRESS`, `BLOCKED`, `REVIEW`, `COMPLETED`. `REVIEW` means the work is done and something outside it remains, such as an owner setting or a merge.

A task file is written when the task is close. Later tasks are only listed here. Order follows the dependencies, not the numbers.

| Task | Description | Depends on | Priority | Status | Done | Main files |
| --- | --- | --- | --- | --- | --- | --- |
| [T0001](T0001.md) | Project discovery and assessment | | HIGH | COMPLETED | 100 % | `docs/project_assessment.md` |
| [T0002](T0002.md) | Application architecture | T0001 | HIGH | COMPLETED | 100 % | `docs/*.md` |
| [T0003](T0003.md) | Documentation structure | T0001 | HIGH | COMPLETED | 100 % | `docs/` |
| [T0004](T0004.md) | Supabase project | T0002 | HIGH | REVIEW | 80 % | `docs/supabase_setup.md` |
| [T0005](T0005.md) | Database schema and access rules | T0004 | HIGH | NOT_STARTED | 0 % | `supabase/` |
| [T0007](T0007.md) | Flutter foundation | T0002 | HIGH | NOT_STARTED | 0 % | `lib/app`, `lib/core` |
| [T0008](T0008.md) | Local database and synchronization | T0005, T0007 | HIGH | NOT_STARTED | 0 % | `lib/core/{database,sync}` |
| [T0006](T0006.md) | Authentication and practice setup | T0005, T0007, T0008 | HIGH | NOT_STARTED | 0 % | `lib/features/authentication` |
| [T0009](T0009.md) | Design system components | T0007 | HIGH | NOT_STARTED | 0 % | `lib/core/widgets` |
| T0010 | Patients | T0006, T0009 | HIGH | NOT_STARTED | 0 % | [feature](../features/patients.md) |
| T0011 | Appointments | T0010 | HIGH | NOT_STARTED | 0 % | [feature](../features/appointments.md) |
| T0012 | Medical records | T0011 | HIGH | NOT_STARTED | 0 % | [feature](../features/medical_records.md) |
| T0013 | Odontogram | T0010 | HIGH | NOT_STARTED | 0 % | [feature](../features/odontogram.md) |
| T0017 | Treatments | T0013 | HIGH | NOT_STARTED | 0 % | [feature](../features/treatments.md) |
| T0014 | Prescriptions | T0012 | MEDIUM | NOT_STARTED | 0 % | [feature](../features/prescriptions.md) |
| T0015 | Documents and file transfer | T0010 | MEDIUM | NOT_STARTED | 0 % | |
| T0016 | Billing and payments | T0017 | HIGH | NOT_STARTED | 0 % | [feature](../features/billing.md) |
| T0018 | Inventory | T0009 | MEDIUM | NOT_STARTED | 0 % | [feature](../features/inventory.md) |
| T0020 | Dashboard | T0011, T0016 | MEDIUM | NOT_STARTED | 0 % | |
| T0025 | Reports | T0016 | MEDIUM | NOT_STARTED | 0 % | [feature](../features/reports.md) |
| T0021 | Staff and permissions | T0006 | MEDIUM | NOT_STARTED | 0 % | [feature](../features/staff.md) |
| T0019 | Settings, biometrics | T0006 | MEDIUM | NOT_STARTED | 0 % | |
| T0023 | Synchronization screens, background work | T0008, T0009 | MEDIUM | NOT_STARTED | 0 % | [protocol](../synchronization.md) |
| T0022 | Subscription | Owner decision | LOW | BLOCKED | 0 % | [feature](../features/subscription.md) |
| T0024 | Release preparation | All, ADR-0004 | HIGH | BLOCKED | 0 % | [deployment](../deployment.md) |
