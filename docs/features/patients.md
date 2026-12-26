# Patients

Task: T0010. Designs: MPatients, MPatient, MPatientNew, DPatients, DPatient.

## Purpose

Find a patient in seconds and see what matters before treating them.

## Requirements

- List with search by name or phone, accents ignored.
- Filters: all, balance due, medical alert, children.
- Create in three steps: identity, medical, summary.
- Allergies visible on the list and at the top of each clinical screen.
- Record with overview, appointments, treatments, consultations, documents and finances, according to permissions.
- Timeline of events.
- Warn about a probable duplicate (same phone, or same name and birth date).
- File number unique in the practice, assigned as `P-0001`.

## Domain

- **Entities:** `Patient`, `PatientAlert`, `PatientSummary`, `PatientRecord`, `TimelineEvent`
- **Rules:** `PatientDraft` (validation, duplicates), `PatientSearch` (search, filters, order)
- **Repository contract:** `PatientRepository`: watch list, watch one, save

## Choices

- A patient created offline has no file number until the first synchronization. The screen says so.
- "No known allergy" is recorded on its own. Without an answer, the record says that allergies were never asked.
- Medication and medical history are typed one per line. Each line is an alert of its own.
- A child is a person under 18. The balance is the total minus the paid amount of issued invoices. The last visit is the last appointment marked as done.
- The duplicate warning never blocks: families share phones.

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `patients`, `patient_alerts`

## Presentation

- **State:** `PatientListCubit`, `PatientRecordCubit`, `PatientFormCubit`. Permissions come from `AccessCubit`
- **Navigation:** `/patients`, `/patients/new`, `/patients/:patientId`, `/patients/:patientId/edit`. Creation is a page on mobile and a panel on desktop

## Tests

- Search without accents and by partial phone.
- Creation offline appears at once and is queued with its alerts.
- Age and child filter around a birthday.
- Hidden tabs without permission.
