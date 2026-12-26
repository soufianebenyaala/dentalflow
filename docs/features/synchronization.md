# Synchronization screens

Task: T0023. Designs: MSync, MConflict, DSync. How it works underneath: [protocol](../synchronization.md).

## Purpose

Say in plain words whether everything is safe, and ask for a choice only when one is needed.

## Requirements

- The state, the time of the last synchronization and "Synchroniser maintenant".
- What waits, one line per record: a line of an invoice belongs to its invoice, an alert to its patient.
- A conflict: both versions of the fields that differ, their authors and times, and one button to keep a version.
- A refused change: its reason, then send again or give up after a confirmation.
- The files of the patients expected today and tomorrow are kept on the device.

## Domain

- **Entities:** `SyncOverview`, `SyncItem`, `SyncConflict`, `ConflictField`, `SyncRefusal`
- **Contract:** `SyncOverviewRepository`

## Choices

- Everyone sees the page: these are their own changes, in all their practices.
- Problems come first, then the latest changes. The first 50 records are listed, the others are counted.
- A field without a name in the application is called "Autre information", so that a conflict can always be solved.
- Files of the day: the ten latest documents of each patient, ten at a time after each synchronization. A switch in the local data turns it off. A file that the server cannot give is not asked again before a restart.

## Not in the application

- The list of devices: the server does not know which device synchronized.
- Reading the version that was not kept. The server keeps it 30 days and an administrator can read it there.

## Limits

- Synchronization runs while the application is open. Work in the background is T0027.

## Presentation

- **State:** `SyncCenterCubit`, and `SyncCubit` for the state
- **Navigation:** `/settings/sync`, `/settings/sync/conflict/<seq>`

## Tests

- Names, parts, authors and time zone of the practice, over the real queue.
- Both answers to a conflict, both answers to a refusal.
- Files of the expected patients only, and nothing breaks without a network.
