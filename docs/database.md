# Database

PostgreSQL 17 on Supabase. The schema is built only by `supabase/migrations/`. Applied to the development project on 2026-12-26.

## Relations

```mermaid
erDiagram
  practices ||--o{ practice_members : has
  practices ||--o{ role_permissions : defines
  practices ||--o{ practice_invitations : sends
  practices ||--o{ patients : owns
  practices ||--o{ services : offers
  patients ||--o{ patient_alerts : has
  patients ||--o{ appointments : books
  practice_members ||--o{ appointments : treats
  services ||--o{ appointments : for
  patients ||--o{ consultations : has
  consultations ||--o{ consultations : amends
  patients ||--o{ tooth_findings : has
  patients ||--o{ tooth_notes : has
  patients ||--o{ treatment_plans : follows
  treatment_plans ||--|{ treatment_items : contains
  patients ||--o{ prescriptions : receives
  prescriptions ||--|{ prescription_items : contains
  medications ||--o{ prescription_items : from
  patients ||--o{ documents : has
  patients ||--o{ invoices : owes
  invoices ||--|{ invoice_items : contains
  treatment_items ||--o{ invoice_items : billed
  invoices ||--o{ payments : settled_by
  payments |o--o| payments : reverses
  suppliers ||--o{ inventory_items : supplies
  inventory_items ||--o{ inventory_movements : moves
```

## Common columns

Every synchronized table has:

| Column | Use |
| --- | --- |
| `id` | UUID created by the device |
| `practice_id` | Owner of the row. Never changes |
| `created_at`, `created_by`, `updated_at`, `updated_by` | Set by trigger, a client value is ignored |
| `deleted_at` | Soft deletion |
| `version` | Incremented at each change |
| `sync_xid` | Last writing transaction, the pull cursor |

## Tables

Own columns only. `?` means optional.

| Table | Columns |
| --- | --- |
| **Practice** | |
| `practices` | `name`, `practice_type`, `phone`?, `address`?, `region`?, `tax_id`?, `country_code`, `currency`, `timezone`, `vat_rate_bp`, `invoice_prefix`, `receipt_prefix`, `invoice_footer`?, `default_appointment_minutes`, `calendar_step_minutes`, `opening_hours`, `sms_reminders_enabled` |
| `profiles` | `full_name`, `phone`?, `locale` (one per account) |
| `practice_members` | `user_id`, `role`, `is_owner`, `status`, `display_name`, `license_number`?, `specialty`? |
| `role_permissions` | `role`, `permission`, `allowed` |
| `practice_invitations` | `email`, `role`, `expires_at`, `accepted_at`?, `revoked_at`? |
| **Patients and agenda** | |
| `patients` | `file_number`?, `full_name`, `birth_date`?, `sex`?, `phone`?, `email`?, `address`?, `coverage`?, `coverage_number`?, `notes`?, `no_known_allergies`. The server gives `file_number` at the first insert, and it never changes |
| `patient_alerts` | `patient_id`, `kind` (allergy, condition, medication), `label`, `code`?, `severity`, `details`? |
| `services` | `name`, `category`, `duration_minutes`, `sessions`, `price_millimes`, `is_active` |
| `appointments` | `patient_id`, `dentist_id`, `service_id`?, `starts_at`, `duration_minutes`, `reason`?, `tooth`?, `room`?, `note`?, `status`, `arrived_at`?, `cancel_reason`? |
| **Clinical** | |
| `consultations` | `patient_id`, `dentist_id`, `appointment_id`?, `consulted_at`, `symptoms`?, `examination`?, `diagnosis`?, `procedures`?, `notes`?, `next_visit`?, `status`, `finalized_at`?, `amends_id`? |
| `tooth_findings` | `patient_id`, `tooth`, `condition`, `surfaces`, `noted_at`, `resolved_at`?, `consultation_id`? |
| `tooth_notes` | `patient_id`, `tooth`, `body` |
| `treatment_plans` | `patient_id`, `title`, `status`, `accepted_at`? |
| `treatment_items` | `plan_id`, `service_id`?, `dentist_id`?, `appointment_id`?, `label`, `tooth`?, `surfaces`, `price_millimes`, `status`, `completed_at`?, `position` |
| `medications` | `name`, `drug_class`?, `contraindicated_for`, `default_dose`?, `is_active` |
| `prescriptions` | `patient_id`, `dentist_id`, `consultation_id`?, `prescribed_on`, `language`, `instructions`?, `status`, `finalized_at`? |
| `prescription_items` | `prescription_id`, `medication_id`?, `name`, `dose`?, `frequency`?, `duration_days`?, `instructions`?, `position` |
| `documents` | `patient_id`, `kind`, `title`, `mime_type`, `size_bytes`, `sha256`?, `taken_on`?, `caption`?, `uploaded_at`? |
| **Billing and stock** | |
| `invoices` | `patient_id`, `plan_id`?, `number`?, `status`, `invoice_date`, `issued_at`?, `vat_rate_bp`?, `total_millimes`, `vat_millimes`, `paid_millimes`, `note`?, `cancel_reason`? |
| `invoice_items` | `invoice_id`, `service_id`?, `treatment_item_id`?, `label`, `tooth`?, `quantity`, `unit_price_millimes`, `position` |
| `payments` | `invoice_id`, `receipt_number`?, `amount_millimes`, `method`, `reference`?, `paid_at`, `reverses_id`? |
| `suppliers` | `name`, `phone`?, `email`? |
| `inventory_items` | `supplier_id`?, `name`, `category`, `alert_threshold`, `purchase_price_millimes`?, `expires_on`?, `on_hand` |
| `inventory_movements` | `item_id`, `delta`, `reason`, `note`?, `moved_at` |
| **Internal** | |
| `document_counters` | `kind` (invoice, receipt, patient), `year` (0 for patients), `last_number`. No client access |
| `audit_log` | `actor_id`?, `entity_table`, `entity_id`, `action`, `changed_fields` (names, never values) |
| `devices` | `user_id`, `name`, `platform`, `last_sync_at`?, `revoked_at`? |
| `sync_operations`, `sync_conflicts` | See [synchronization.md](synchronization.md) |

Tables of the brief left out on purpose: `teeth` (the FDI number is enough), `odontograms` (the chart is the set of findings), `appointment_services` (the design has one reason), `staff` (members), `expenses`, `notifications`, `patient_contacts`, `subscription_plans` and `subscriptions` (no design, or an open decision). They come with their task.

## Integrity

- Child rows reference their parent by `(practice_id, parent_id)`. A row cannot point into another practice, even through a direct API call.
- Allowed values are `check` constraints. Teeth are FDI numbers: 11 to 48 permanent, 51 to 85 primary.
- Money is `bigint` in millimes. Rates are in basis points (700 is 7 %).
- Finalized consultations and prescriptions, issued invoices, payments and stock movements are locked by triggers.
- Issuing an invoice computes the total, VAT and number on the server. A payment cannot exceed the balance.
- `on_hand` and `paid_millimes` are maintained by triggers and refused from clients. Stock may go below zero after offline use, which signals a count to correct.

## Access rules

Row level security is on for every table. `anon` has no right on any. Nobody can hard delete: there is no `DELETE` grant and no `DELETE` policy.

| Data | Read with | Write with |
| --- | --- | --- |
| Practice, members, permissions | Membership | `team_settings` (role and status through functions) |
| Patients, alerts, documents and files | `patients` | `patients` |
| Appointments | `agenda` | `agenda` |
| Services | `agenda`, `odontogram`, `billing` or `team_settings` | `odontogram` or `team_settings` |
| Consultations | `clinical_notes` | `clinical_notes` |
| Findings, tooth notes | `odontogram` | `odontogram` |
| Plans and items | `odontogram` or `billing` | `odontogram` |
| Medications, prescriptions | `prescriptions` | `prescriptions` |
| Invoices, items, payments | `billing` | `billing` |
| Stock, suppliers | `inventory` | `inventory` |
| Invitations, audit log | `team_settings` | Functions only |
| Profile, devices, own operations and conflicts | The account | The account |

Defaults from the design. The owner always has everything.

| Permission | Dentist | Secretary | Assistant |
| --- | --- | --- | --- |
| `agenda`, `patients`, `inventory` | yes | yes | yes |
| `billing` | yes | yes | |
| `odontogram`, `clinical_notes`, `prescriptions`, `financial_reports`, `team_settings` | yes | | |

`financial_reports` guards a screen. Its figures come from invoices and payments, already guarded by `billing`.

## Functions called by the application

`create_practice`, `invite_member`, `revoke_invitation`, `my_invitations`, `accept_invitation`, `set_member_access`, `sync_push`, `sync_pull`.

The first six run with elevated rights and check the caller themselves. The Supabase advisor lists them as a warning: this is intended.

## Local database

Each synchronized table has a Drift table with the same columns, `sync_xid` left out, plus the tables of [the queue](synchronization.md#queue). `text[]` and `jsonb` are stored as JSON text, dates as ISO text. Foreign keys are not enforced locally, because tables arrive one after the other.

## Migrations

1. Add a file `supabase/migrations/<UTC timestamp>_<name>.sql`. Never edit one already applied.
2. Run `supabase/tests/run_local.sh`.
3. Apply to development, compare the advisors, then to production after approval.
4. Stay compatible with installed applications: add columns as optional, stop using a column one release before removing it. Older applications ignore unknown columns when pulling.
5. A new synchronized table calls `private.register_synced_table`, is added to `private.is_synced_table` and gets a Drift table.
6. The local schema has its own `schemaVersion` and Drift migrations. A failed local migration must keep the queue.
