# Dashboard

Task: T0020. Designs: MHome, DHome.

## Purpose

Know what comes next and what needs attention, without opening each section.

## Data

`DashboardCubit` listens to the repositories of the other features, so that a number is never computed twice in two ways. `ActivityRepository` is the only new query: the latest payments, finalized prescriptions and documents.

## Choices

- Each part only appears for the roles that have access to it. The takings of the month and the chart need the financial reports permission.
- The next patient is the first one still expected today. Someone in the waiting room stays first, even late. For a dentist, it is their own next patient.
- A cancelled appointment does not count in the day or the week.
- `Revenue` is money received, minus reversals, by day on the clock of the practice. The reports use the same class.
- A doctor is greeted by the family name.
- The stock warning only shows when something has to be ordered. It is not in the design, but the inventory asks for it.

## Limits

- The top bar of the design (search, notifications, quick creation) is described in [the top bar](top_bar.md).
