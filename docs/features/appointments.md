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

- **Entities:** `Appointment`, `AppointmentStatus`, `AgendaSetup`, `OpeningHours`
- **Rules:** `AgendaRules` (free slots, overlaps, weeks), `Appointment.nextStatuses`
- **Repository contract:** `AppointmentRepository`: setup of the practice, watch range, one or those of a patient, save, move, change status, cancel

## Choices

- Times are saved as instants and shown on the clock of the practice (`PracticeTime`). A device abroad shows the same agenda.
- Free slots follow each other from the opening, around the appointments of the dentist. Another time can be typed, for emergencies: an overlap or a closed hour is signalled and allowed.
- A status that tells about the day (waiting, in progress, done, absent) cannot be set before it. A cancelled appointment is planned again before anything else.
- Cancelled and absent appointments leave the calendar and stay in the day list and in the record of the patient.
- Reasons come from the catalogue of treatments. Until it is filled (T0017), usual reasons are offered.
- The reminder line of the design waits for an SMS provider.

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `appointments`, `services`, `practice_members`, `practices`

## Presentation

- **State:** `AgendaCubit`, `AppointmentFormCubit`, `AppointmentDetailCubit`, `PatientAppointmentsCubit`
- **Navigation:** `/agenda`, `/agenda/new`, `/agenda/:appointmentId`, `/agenda/:appointmentId/edit`

## Tests

- Free slots around closing hours, breaks and existing appointments.
- Allowed status changes.
- Time zone: a device abroad shows the practice time.
- Two devices booking the same slot offline: both kept, overlap shown.
