# Desktop top bar

Task: T0026. Designs: DHome and the header of every desktop artboard.

## Purpose

Find, create and notice from any page, without leaving it first.

## Requirements

- Search (Ctrl K): patients by name, phone or file number, invoices by number or patient. Enter opens the first result.
- "Nouveau": patient (Ctrl N), appointment, consultation, invoice, prescription.
- Notifications: patients in the waiting room, products out of stock, invoices unpaid since an earlier day.
- The synchronization badge opens its [page](synchronization.md).
- Each role only sees what its permissions allow.

## Choices

- Data is read only while a panel is open, so the bar costs nothing on every page.
- Notifications are computed on the device from the current data. They disappear once handled, so there is nothing to mark as read, and the bell has no counter, as in the design.
- The time of arrival of a patient is not recorded: the notification gives the time of the appointment.
- On a Mac the keys are ⌘ K and ⌘ N. Shortcuts do nothing while a panel is open.

## Limits

- No notification reaches a closed application: it needs a push service, which is not chosen.

## Presentation

- **State:** `SearchCubit`, `NotificationsCubit`

## Tests

- Search without accents and by number, creation, shortcuts, notifications, limited role.
