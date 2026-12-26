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

- **Entities:** `Service`, `TreatmentPlan`, `TreatmentItem`
- **Use cases:** `AcceptPlan`, `CompleteTreatmentItem`, `BuildInvoiceFromPlan`
- **Repository contract:** `ServiceRepository`, `TreatmentPlanRepository`

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `services`, `treatment_plans`, `treatment_items`

## Presentation

- **State:** `ServiceCatalogCubit`, `TreatmentPlanCubit`
- **Navigation:** `/treatments`, `/patients/:patientId/plans/:planId`

## Tests

- Progress and total without cancelled items.
- A later catalogue price does not change an existing plan.
- An item is not billed twice.
