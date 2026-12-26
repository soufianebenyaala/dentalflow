# Project status

Handoff file. Update it at the end of each session.

| | |
| --- | --- |
| Last update | 2026-12-26 |
| Phase | 6, core features |
| Current task | T0010, in review |
| Completed | T0001, T0002, T0003 |
| In review | T0004 (owner settings), T0005, T0006, T0007, T0008, T0009, T0010 |
| Blocked | T0022 (plans and prices), T0024 (health data hosting) |
| Latest branch | `development`. T0001 to T0010 are merged there |
| Latest commit | The last one of `development` (`git log -1`) |
| Database | All migrations of `supabase/migrations` applied to `dentalflow-dev` |
| Analysis | `flutter analyze`: no issues |
| Tests | 148 passed, 1 skipped in the plain run: the contract test, which needs PostgreSQL and passed with `supabase/tests/run_local.sh --with-app` (97 database checks, 5 contract tests) |
| Builds | Linux debug built and started. Android, iOS, Windows and macOS not built yet |
| Next task | T0011 |

## Known issues

- Sign-in was never tried against the hosted project: the build environment cannot reach it. Try it first from a device, with `config/dev.json`.
- GitHub Actions has started no run, although the workflow is in `development`. Until it does, checks are run locally before each merge. Look at the Actions settings of the repository.
- Limits of authentication: [feature document](features/authentication.md#limits).

## Decisions the owner must make

1. Where real health data may be hosted: [ADR-0004](decisions/0004-supabase-hosting.md). Until then, invented data only.
2. Free and premium plans as in the brief, or trial then Solo and Cabinet as in the design, with prices.
3. The final application identifier, `tn.dentalflow.app` for now.

## Owner settings

[Dashboard settings](supabase_setup.md#settings-to-make-in-the-dashboard).
