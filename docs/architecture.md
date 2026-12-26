# Architecture

## Overview

```mermaid
flowchart LR
  UI[Pages and widgets] --> B[Bloc / Cubit]
  B --> U[Use cases]
  U --> RC[Repository contract]
  RI[Repository implementation] -. implements .-> RC
  RI --> L[(Drift, encrypted SQLite)]
  RI --> Q[Sync queue]
  Q --> S[Sync engine]
  S <--> API[Supabase RPC]
  S --> L
```

The local database is the only source the screens read. The network is touched by three things only: authentication, the sync engine and file transfer. A feature never calls Supabase to show or save a record.

## Layers

| Layer | Contains | May import |
| --- | --- | --- |
| `domain` | Entities, repository contracts, use cases, business rules | Dart, `equatable`, `core/error`, `core/utils` |
| `data` | Drift data sources, mappers, repository implementations | Its own `domain`, `core`, Drift, Supabase |
| `presentation` | Pages, widgets, Blocs, Cubits, states | Its own `domain`, `core/widgets`, Flutter, `flutter_bloc` |

`domain` never imports Flutter, Drift or Supabase. `presentation` never imports `data`. A feature uses another feature only through its `domain`. `test/architecture_test.dart` fails the build when one of these rules is broken.

A use case exists when there is a rule or a combination to express. A plain read may go from a Cubit to the repository contract: an empty use case that forwards a call is an unnecessary abstraction.

## Folders

```text
lib/
  main.dart
  app/        app widget, router, theme, localization, dependency injection, configuration
  core/       error, database, sync, network, storage, utils, widgets (shared components)
  features/<feature>/{domain,data,presentation}/
```

Features: `authentication`, `practice`, `dashboard`, `patients`, `appointments`, `medical_records`, `odontogram`, `treatments`, `prescriptions`, `documents`, `invoices`, `payments`, `inventory`, `reports`, `staff`, `settings`, `subscription`, `sync_center`.

Changes from the proposal in the brief: `practice` holds the current practice and its members, which most features need. `documents` has its own screens and its own transfer logic. `sync_center` holds the synchronization screens; the engine itself is in `core/sync`. Folders are created with the task that fills them.

## Errors

Repositories and use cases return `Result<T>`, a sealed type with `Ok<T>` and `Err<T>` holding a `Failure`. Dart's pattern matching makes the compiler check both cases, so no functional package is needed ([ADR-0002](decisions/0002-packages.md)).

- Data sources may throw. Repositories catch and translate into a `Failure`.
- `Failure` is a sealed class: `NetworkFailure`, `AuthFailure`, `PermissionFailure`, `ValidationFailure`, `StorageFailure`, `UnexpectedFailure`.
- Widgets turn a failure into a localized message. Messages from the server are logged, never shown.
- Logs contain ids and error codes, never names, clinical text or tokens.

## Money, dates, identifiers

- Money is an `int` in millimes (1 DT = 1000). Never a `double`.
- Instants are stored in UTC and shown in the practice time zone. Calendar dates (birth date, invoice date) have no time.
- Identifiers are UUIDs created on the device, so a record can be referenced before it reaches the server.

## Related

[State management](state_management.md), [routing](routing.md), [dependency injection](dependency_injection.md), [offline](offline_first.md), [testing](testing.md).
