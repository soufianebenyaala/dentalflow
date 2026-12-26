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

`PracticeReport` computes every figure from the lists of the other features, so that a report and a page never disagree. It has no repository of its own.

## Choices

- A period always ends today: this month, the last three months or the last twelve. The design names the last finished quarter and year, which would hide the current ones.
- Takings are money received, minus reversals, on the clock of the practice (`Revenue`).
- The days without opening hours are left out of the takings by day, unless money was received.
- The patient chart starts at zero, so that its slope does not exaggerate.
- The value of the stock is the purchase price times the quantity. Products without a price are counted apart and said so.
- A role with the reports permission but without billing is told that amounts are missing, instead of seeing zeros.
- The exported PDF has every figure as a table.

## Limits

- Treatments done in a plan that was cancelled afterwards are not counted.
- Everything is computed on the device. To measure with several years of data (T0024).

## Presentation

- **State:** `ReportsCubit`
- **Navigation:** `/reports`, permission `financial_reports`

## Tests

- Revenue is money received, minus reversals.
- Month limits in the practice time zone.
- Same result with and without waiting changes counted twice.
