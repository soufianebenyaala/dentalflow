# Project status

Handoff file. Update it at the end of each session.

| | |
| --- | --- |
| Last update | 2026-12-26 |
| Phase | 6, core features |
| Current task | T0026, in review |
| Completed | T0001, T0002, T0003 |
| In review | T0004 (owner settings), T0005, T0006, T0007, T0008, T0009, T0010, T0011, T0012, T0013, T0014, T0015, T0016, T0017, T0018, T0019, T0020, T0021, T0023, T0025, T0026 |
| Blocked | T0022 (plans and prices, postponed by the owner), T0024 (choice of the Tunisian host), T0027 (needs a device) |
| Latest branch | `development`. T0001 to T0021, T0023, T0025 and T0026 are merged there |
| Latest commit | The last one of `development` (`git log -1`) |
| Database | All migrations of `supabase/migrations` applied to `dentalflow-dev` |
| Analysis | `flutter analyze`: no issues |
| Tests | 364 passed, 1 skipped in the plain run: the contract test, which needs PostgreSQL and passed with `supabase/tests/run_local.sh --with-app` (100 database checks, 5 contract tests) |
| Builds | Linux debug built and started. Android, iOS, Windows and macOS not built yet |
| Next task | Try the application on devices, starting with sign-in, then T0027. T0024 once the host is chosen |

## Known issues

- Sign-in was never tried against the hosted project: the build environment cannot reach it. Try it first from a device, with `config/dev.json`.
- GitHub Actions runs since the workflow reached `development`. Wait for its result before each merge.
- Limits of authentication: [feature document](features/authentication.md#limits).

## Decisions the owner must make

1. Which Tunisian host will run Supabase, with the legal confirmations of [ADR-0004](decisions/0004-supabase-hosting.md). Until then, invented data only.
2. Plans and prices, later. Decided on 2026-12-26: for now every feature is open to everyone, without limits. Permissions and access rules are not concerned.
3. The final application identifier, `tn.dentalflow.app` for now.

## Owner settings

[Dashboard settings](supabase_setup.md#settings-to-make-in-the-dashboard).
