# State management

`flutter_bloc` is the only state management library. Riverpod, Provider, GetX, MobX and Signals are not allowed. `setState` is accepted only for state that never leaves one widget (a text controller, a hover, an expanded panel).

## Cubit or Bloc

- **Cubit** by default: load, filter, submit.
- **Bloc** when events need ordering, debouncing or cancelling: search as you type, the agenda, the consultation editor with automatic saving. Transformers come from `bloc_concurrency`, added when first needed.

## Conventions

- One Cubit per screen or per independent panel. Names: `PatientListCubit`, `PatientListState`.
- States are immutable. Use Freezed unions when a screen has distinct phases (loading, ready, failure), and one Equatable class with a status when fields survive across phases (forms).
- A Cubit receives use cases or repository contracts through its constructor. It never sees Drift, Supabase, `BuildContext` or GetIt.
- Lists come from `watch...()` streams of the local database. A change from any screen or from synchronization reaches the interface by itself. The Cubit cancels its subscription in `close()`.
- One-off effects (navigation, message) are handled in a `BlocListener`, from a field of the state.
- Derived values are getters on the state or domain functions, never computed in a widget.

## Application-wide state

| Cubit | Role |
| --- | --- |
| `SessionCubit` | Signed out, locked, needs a practice, ready |
| `SyncCubit` | Synchronization status and counts |
| `SettingsCubit` | Language and theme of this device |

Each is provided once above the router.
