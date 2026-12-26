# Medical records

Task: T0012. Designs: MClinic, MConsult, MHistory, DClinical.

## Purpose

Write consultations quickly and keep a reliable history.

## Requirements

- Editor with symptoms, examination, diagnosis (required), treatment done, notes and next visit.
- Automatic local saving, with the time shown.
- Quick phrases.
- Finalizing locks the record. A correction is a new record linked to the first.
- History of the changes: who, when, which field.

## Domain

- **Entities:** `Consultation`, `ConsultationStatus`
- **Rules:** `Consultation.canFinalize`, `amendment`, `rebased` (joins changes made on two devices), `ConsultationChange.grouped`
- **Repository contract:** `ConsultationRepository`

## Data

- **Sources:** Drift tables and the sync queue. The history of changes is the only direct call to the server
- **Tables:** `consultations`, `audit_log` (online only)

## Choices

- A text is saved one second after the last letter, when the application is hidden and when the page closes. Saves that wait in the queue are joined into one change.
- Only the fields changed here are written. A field changed on another device meanwhile appears in the form.
- Opening a consultation without writing leaves no record.
- Starting from an appointment puts it in progress. Finalizing marks it done.
- The history shows who and which field, never the text, because the server does not keep former texts. It needs the network. People with access to clinical notes can read it, for consultations only.
- "Treatment done" is a text. Choosing it from the plan comes with T0017.

## Presentation

- **State:** `ConsultationEditorCubit`, `PatientConsultationsCubit`, `ConsultationChangesCubit`, `ClinicCubit`
- **Navigation:** `/clinical`, `/clinical/patients/:patientId`, `/clinical/consultations/new`, `/clinical/consultations/:id`

## Tests

- Saving is grouped while typing and never loses the last words.
- Finalizing without a diagnosis is refused.
- A locked record refused by the server is explained.
