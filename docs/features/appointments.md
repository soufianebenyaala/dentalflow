# Appointments

Task: T0011. Designs: MCalDay, MCalWeek, MApptNew, MAppt, DCalendar.

## Purpose

Plan the day and follow each patient from arrival to departure.

## Requirements

- Day, week and month views, and a list on desktop.
- Closed hours greyed out from the opening hours.
- Creation with reason, duration, day, free slots, dentist and note.
- Status: planned, confirmed, waiting, in progress, done, absent, cancelled.
- Move by drag on desktop, by choosing a slot on mobile. Cancel with a reason.
- Overlap shown, never hidden.
- The marker shows the current time.

## Domain

- **Entities:** `Appointment`, `AppointmentStatus`, `TimeSlot`, `OpeningHours`
- **Use cases:** `FindFreeSlots`, `ChangeAppointmentStatus`, `RescheduleAppointment`
- **Repository contract:** `AppointmentRepository`: watch range, save, change status

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `appointments`, `services`, `practice_members`, `practices`

## Presentation

- **State:** `CalendarBloc`, `AppointmentFormCubit`, `AppointmentDetailCubit`
- **Navigation:** `/agenda`, `/agenda/:appointmentId`

## Tests

- Free slots around closing hours, breaks and existing appointments.
- Allowed status changes.
- Time zone: a device abroad shows the practice time.
- Two devices booking the same slot offline: both kept, overlap shown.
