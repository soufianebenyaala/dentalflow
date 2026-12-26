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

- **Entities:** `Tooth` (number, jaw, side, type), `ToothSurface`, `ToothFinding`, `ToothCondition`
- **Use cases:** `AddFinding`, `ResolveFinding`
- **Repository contract:** `OdontogramRepository`

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `tooth_findings`, `tooth_notes`, `treatment_items`

## Presentation

- **State:** `OdontogramCubit`
- **Navigation:** `/odontogram`, `/patients/:patientId/odontogram`

## Tests

- Mesial and distal are mirrored between left and right.
- Surface names by tooth.
- A condition of the whole tooth takes no surface.
- Drawing checked against reference images.
