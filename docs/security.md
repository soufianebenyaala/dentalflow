# Security

This document describes measures. It does not claim conformity with any law.

## Health data hosting

Public guides of the Tunisian data protection authority say that processing health data needs a declaration and prior authorization, and that hosting outside Tunisia is not allowed. Supabase cloud has no region there. Until the owner has confirmed the rule and chosen a host:

- the hosted project holds invented data only;
- no practice is invited to use it;
- nothing in the code depends on the hosted service: the same migrations run on a self-hosted Supabase.

Decided on 2026-12-26: a host in Tunisia, with Supabase run by us. The host and the legal confirmation are still to come: [ADR-0004](decisions/0004-supabase-hosting.md).

## Access

- Isolation between practices is enforced by the database, through row level security and composite foreign keys. Filters in the application are for comfort.
- Roles and permissions are read by the policies at each request. A suspended member loses access to the server at once.
- An invitation is accepted with the confirmed e-mail address of the account, not with a link anyone could forward.
- Elevated functions fix their `search_path`, check the caller and are closed to `anon`. A test verifies this for all of them.
- Somebody with `team_settings` can widen their own role. This matches the design, where every dentist has it. Remove it from the dentist role in a larger clinic.

## On the device

- The local database is encrypted. Its key is random and kept in the system key store.
- The session token is in the same store.
- The local code is stored as a salted slow hash, with delays after mistakes.
- Nothing clinical is written in logs, crash reports or notifications.

## Traceability

`audit_log` records who changed which fields of which record and when. It keeps field names, not values, so that it does not become a second medical file. Reading a record is not logged.

## Retention and deletion

- Nothing is hard deleted by the application. The physician guide above suggests keeping records 20 years after the last consultation. To confirm for dentists.
- Erasing a person's data on request is a manual administrator operation until a procedure is written (T0024).

## Backups

The free plan is not a backup. Production needs daily backups, point in time recovery, a copy outside the provider and a restoration test (T0024). Files in Storage are not part of database backups.

## Secrets

Only `config/example.json` is committed. The repository is public: a secret pushed by mistake must be revoked, not only removed.
