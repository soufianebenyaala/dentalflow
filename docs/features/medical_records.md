# Medical records

Task: T0012. Designs: MClinic, MConsult, MHistory, DClinical.

## Purpose

Write consultations quickly and keep a reliable history.

## Requirements

- Editor with symptoms, examination, diagnosis (required), procedures, treatment, notes and next visit.
- Automatic local saving, with the time shown.
- Quick phrases.
- Finalizing locks the record. A correction is a new record linked to the first.
- History of the changes: who, when, which field.

## Domain

- **Entities:** `Consultation`, `ConsultationStatus`
- **Use cases:** `FinalizeConsultation`, `AmendConsultation`
- **Repository contract:** `ConsultationRepository`

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `consultations`, `audit_log` (online only)

## Presentation

- **State:** `ConsultationEditorBloc`, `ConsultationHistoryCubit`
- **Navigation:** `/clinical`, `/patients/:patientId/consultations/:id`

## Tests

- Saving is grouped while typing and never loses the last words.
- Finalizing without a diagnosis is refused.
- A locked record refused by the server is explained.
