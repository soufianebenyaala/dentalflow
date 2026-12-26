# Project status

Handoff file. Update it at the end of each session.

| | |
| --- | --- |
| Last update | 2026-12-26 |
| Phase | 1, architecture and documentation |
| Current task | T0005, database schema |
| Completed | T0001, T0002, T0003 |
| In review | T0004, waiting for owner settings |
| Blocked | T0022 (plans and prices), T0024 (health data hosting) |
| Branch | `feature/T0001-foundation-docs` |
| Database | Development project created |
| Tests | None yet |
| Next task | T0005 |

## Decisions the owner must make

1. Where real health data may be hosted: [ADR-0004](decisions/0004-supabase-hosting.md). Until then, invented data only.
2. Free and premium plans as in the brief, or trial then Solo and Cabinet as in the design, with prices.
3. The final application identifier, `tn.dentalflow.app` for now.

## Owner settings

[Dashboard settings](supabase_setup.md#settings-to-make-in-the-dashboard).
