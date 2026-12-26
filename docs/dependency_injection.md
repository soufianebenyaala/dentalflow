# Dependency injection

GetIt, registered by hand in `lib/app/di/`. A code generator would add a build step to save a few lines ([ADR-0002](decisions/0002-packages.md)).

| Order | Registration | Lifetime |
| --- | --- | --- |
| Core | Configuration, clock, id generator, secure storage, Supabase client | Singleton |
| Database | `AppDatabase`, opened with the key from secure storage | Singleton, closed on sign-out |
| Sync | Queue, remote API, engine, scheduler | Singleton |
| Repositories | Bound to their domain contract | Lazy singleton |
| Use cases | Only those with a rule | Factory |
| Cubits | Application-wide ones as singletons, screen ones as factories | |

Rules:

- `getIt` is called only in `lib/app/`: in the registration files, and in the router where a page's `BlocProvider` is created. Never in `domain`, `data` or a widget.
- Everything else receives its dependencies through the constructor, so tests build objects directly without GetIt.
