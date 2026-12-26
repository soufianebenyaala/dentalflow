# Reports

Task: T0025. Designs: MReports, DReports.

## Purpose

Follow activity without a spreadsheet.

## Requirements

- Revenue by month and by day, over 6 or 12 months.
- Appointments honoured, cancelled and absent.
- Most frequent treatments, active patients.
- Balances by age, value of the stock.
- Every chart has a table version. PDF export.

## Domain

- **Entities:** `RevenueReport`, `AppointmentReport`, `AgingReport`
- **Use cases:** One per report, computed in SQL on the local database
- **Repository contract:** `ReportRepository` (read only)

## Data

- **Sources:** Local queries over the other features
- **Tables:** Reads `payments`, `invoices`, `appointments`, `treatment_items`, `inventory_items`

## Presentation

- **State:** `ReportsCubit`
- **Navigation:** `/reports`, permission `financial_reports`

## Tests

- Revenue is money received, minus reversals.
- Month limits in the practice time zone.
- Same result with and without waiting changes counted twice.
