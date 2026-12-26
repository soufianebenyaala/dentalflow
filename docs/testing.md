# Testing

| Level | What | Where |
| --- | --- | --- |
| Database | Isolation, roles, locks, billing, push and pull | `supabase/tests/` (pgTAP) |
| Unit | Entities, rules, formats | `test/**` |
| Repository, synchronization | Real SQLite in memory, simulated server | `test/core/sync`, `test/features/*/data` |
| Contract | The engine against the real SQL functions, and the columns of both sides | `test/contract` |
| Cubit | `bloc_test`, `mocktail` | `test/features/*/presentation` |
| Widget | Mobile and desktop sizes, dark, Arabic | `test/**` |
| Architecture | Layer rules | `test/architecture_test.dart` |
| Integration | Complete paths on a device | `integration_test/`, from T0010 |

```bash
dart run build_runner build
dart format .
flutter analyze
flutter test
supabase/tests/run_local.sh              # database alone
supabase/tests/run_local.sh --with-app   # and the engine of the application against it
```

Rules:

- Offline tests use a real local database. A simulated database would hide transaction errors.
- Each synchronization rule of [synchronization.md](synchronization.md) has a test: offline creation and update, reconnection, retry, duplicate, conflict, refusal, recovery after a stop.
- A corrected bug gets a test that failed before.
- Results are written in the task file only after running the command.
