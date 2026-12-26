# Coding standards

## Dart

- `flutter analyze` reports nothing. An ignored rule carries a comment that says why.
- Files `snake_case`, types `PascalCase`. Suffixes: `Page`, `Cubit`, `State`, `Repository`, `RepositoryImpl`, `Dao`, `Mapper`.
- Code, comments and documentation in English. Text shown to people comes from the localization files, in French, Arabic and English.
- Comments explain why, not what.
- No business rule in a widget, no Supabase or Drift outside `data` and `core`.
- A new package needs a line in [ADR-0002](decisions/0002-packages.md).

- Generated files (`*.g.dart`, `*.freezed.dart`, localizations) are not committed. After a checkout: `flutter pub get`, `flutter gen-l10n`, `dart run build_runner build`.

## SQL

- Lower case keywords, explicit columns, fixed `search_path` in every function.
- Each foreign key has an index, except the audit references to accounts.

## Git

| Branch | Use |
| --- | --- |
| `main` | Stable. Created with the first release |
| `development` | Integration |
| `feature/*`, `fix/*`, `refactor/*` | Work, merged by pull request into `development` |

Never force push. Commits follow `type(scope): description` with `feat`, `fix`, `refactor`, `test`, `docs`, `chore`. No `Co-Authored-By` line. Pull requests name their task and give the results of the tests that were run.
