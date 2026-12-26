# Odontogram

Task: T0013. Designs: MOdonto, DOdonto.

## Purpose

See the state of the mouth and record a finding in a few touches.

## Requirements

- 32 permanent and 20 primary teeth, FDI numbers.
- Findings: caries, filling, crown, root canal, to extract, missing, implant, sealant.
- Five surfaces, named palatal above and lingual below, incisal on front teeth.
- Color, shape and label together carry the condition.
- Notes per tooth, history, add a treatment to the plan.
- One side at a time on mobile, all teeth on desktop.
- The chart keeps its orientation in Arabic.

## Domain

- **Entities:** `Tooth` (FDI number), `ToothSurface`, `ToothFinding`, `ToothCondition`, `DentalChart` (look and history)
- **Repository contract:** `OdontogramRepository`

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `tooth_findings`, `tooth_notes`, `treatment_items`

## Choices

- The drawings are those of the canvas, copied as data. The left side mirrors the right one.
- The same condition on the same tooth grows by its new surfaces instead of being repeated.
- A finding ends in two ways: treated, it stays in the history; entered by mistake, it disappears.
- Touching a surface on the drawing selects it, but every surface also has a large button.
- Printing waits for the PDF work of T0014. "Add a treatment" comes with T0017.

## Presentation

- **State:** `OdontogramCubit`
- **Navigation:** `/odontogram`, `/odontogram/:patientId`, and a tab of the patient record

## Tests

- Mesial and distal are mirrored between left and right.
- Surface names by tooth.
- A condition of the whole tooth takes no surface.
- The drawing is compared with the canvas by eye.
