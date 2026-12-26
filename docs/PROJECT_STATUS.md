# Project status

Handoff file. Update it at the end of each session.

| | |
| --- | --- |
| Last update | 2026-12-26 |
| Phase | 6, core features, starting |
| Current task | T0009, in review |
| Completed | T0001, T0002, T0003 |
| In review | T0004 (owner settings), T0005, T0006, T0007, T0008, T0009 |
| Blocked | T0022 (plans and prices), T0024 (health data hosting) |
| Latest branch | `feature/T0009-components`, on top of `feature/T0006-authentication`, on top of `feature/T0008-offline-sync`, `feature/T0007-flutter-foundation`, `feature/T0005-database-schema`, `feature/T0001-foundation-docs`, `development` |
| Latest commit | The last one of that branch (`git log -1`) |
| Database | All migrations of `supabase/migrations` applied to `dentalflow-dev` |
| Analysis | `flutter analyze`: no issues |
| Tests | 118 passed, 1 skipped in the plain run: the contract test, which needs PostgreSQL and passed with `supabase/tests/run_local.sh --with-app` (93 database checks, 5 contract tests) |
| Builds | Linux debug built and started. Android, iOS, Windows and macOS not built yet |
| Next task | T0010 |

## Known issues

- Sign-in was never tried against the hosted project: the build environment cannot reach it. Try it first from a device, with `config/dev.json`.
- The pull requests are stacked: merge them in the order T0001, T0005, T0007, T0008, T0006, T0009.
- Limits of authentication: [feature document](features/authentication.md#limits).

## Decisions the owner must make

1. Where real health data may be hosted: [ADR-0004](decisions/0004-supabase-hosting.md). Until then, invented data only.
2. Free and premium plans as in the brief, or trial then Solo and Cabinet as in the design, with prices.
3. The final application identifier, `tn.dentalflow.app` for now.

## Owner settings

[Dashboard settings](supabase_setup.md#settings-to-make-in-the-dashboard).
