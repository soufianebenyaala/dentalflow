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
- **Use cases:** `CheckContraindications`, `FinalizePrescription`, `RenderPrescription`
- **Repository contract:** `PrescriptionRepository`, `MedicationRepository`

## Data

- **Sources:** Drift tables and the sync queue. No direct network call. PDF made on the device
- **Tables:** `medications`, `prescriptions`, `prescription_items`, `patient_alerts`

## Presentation

- **State:** `PrescriptionEditorCubit`, `PrescriptionListCubit`
- **Navigation:** `/prescriptions`, `/prescriptions/:id/preview`

## Tests

- Amoxicillin with a penicillin allergy is flagged.
- Arabic PDF: joined letters, right to left.
- Editing the catalogue does not change a past prescription.
