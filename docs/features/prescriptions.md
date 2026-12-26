# Prescriptions

Task: T0014. Designs: MRx, MRxPreview, DRx.

## Purpose

Write a safe, readable prescription in French or Arabic.

## Requirements

- Medications with dose, frequency, duration and instructions.
- A medication that matches a recorded allergy is marked and cannot be added without confirmation.
- Preview, print and PDF in A5 or A4, French or Arabic.
- Finalizing locks it.
- The allergy check depends on the codes entered. The interface says so and never claims to be complete.

## Domain

- **Entities:** `Prescription`, `PrescriptionItem`, `Medication`
- **Rules:** `AllergyCheck`
- **Repository contract:** `PrescriptionRepository`, `MedicationRepository`

## Data

- **Sources:** Drift tables and the sync queue. No direct network call. PDF made on the device
- **Tables:** `medications`, `prescriptions`, `prescription_items`, `patient_alerts`

## Choices

- The screen and the PDF read the same text (`PrescriptionText`), so they cannot differ.
- In Arabic, each part of a sentence keeps its own order and a comma separates the dose from the frequency. Without this, "1 comprimé" followed by "3 مرات" could be read as 31.
- `AllergyCheck` uses the codes of the list, the beginnings of penicillin names and the words of the recorded allergy. It warns when a medication is chosen, while a name is typed and again before finalizing. It never blocks the dentist.
- An empty list offers common medications without doses.
- A finalized prescription is duplicated, never changed. Its PDF is made again from the locked data, so no copy is stored.
- What is typed by the dentist is not translated.

## Presentation

- **State:** `PrescriptionEditorCubit`, `PrescriptionListCubit`
- **Navigation:** `/prescriptions`, `/prescriptions/new`, `/prescriptions/:id`, and a tab of the patient record

## Tests

- Amoxicillin with a penicillin allergy is flagged.
- Arabic PDF: joined letters, right to left.
- Editing the catalogue does not change a past prescription.
