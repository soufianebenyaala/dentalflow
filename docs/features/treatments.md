# Treatments

Task: T0017. Designs: MTreatments, MPlan, MTreat, DTreatments.

## Purpose

Propose a plan, have it accepted and follow it.

## Requirements

- Catalogue with category, duration, sessions and price.
- Plan with items per tooth, progress and total.
- Acceptance recorded with its date.
- Item status: planned, in progress, done, cancelled.
- Create an invoice from finished items, each billed once.

## Domain

- **Entities:** `CareService`, `TreatmentPlan`, `TreatmentItem`
- **Repository contract:** `ServiceRepository`, `TreatmentPlanRepository`

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `services`, `treatment_plans`, `treatment_items`

## Choices

- A plan keeps the price of the day a treatment was added.
- A plan is finished when all its treatments are. This is computed, never written, so two devices cannot disagree.
- A treatment taken out is cancelled, not erased, and no longer counts.
- An empty catalogue offers common treatments without prices: the practice sets its own.
- From a tooth, a treatment joins the open plan of the patient, or starts one.
- From a consultation, choosing a treatment marks it as done and writes its name in the text.
- Amount paid and invoices come with T0016. A treatment is not linked to an appointment yet.

## Presentation

- **State:** `TreatmentsCubit`, for the catalogue and the plans
- **Navigation:** `/treatments`, `/treatments/plans/:planId/:itemId`, `/treatments/patients/:patientId`, and a tab of the patient record

## Tests

- Progress and total without cancelled items.
- A later catalogue price does not change an existing plan.
- An item is not billed twice.
