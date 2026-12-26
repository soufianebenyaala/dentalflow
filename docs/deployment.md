# Deployment

Nothing is deployed. This is the plan for phase 9 (T0024).

| | Development | Production |
| --- | --- | --- |
| Configuration | `config/dev.json` | `config/prod.json`, from the secrets of the build service |
| Application id | `tn.dentalflow.app` | same |
| Data | Invented | Real, on a Tunisian host, once the conditions of [ADR-0004](decisions/0004-supabase-hosting.md) are met |

The identifier `tn.dentalflow.app` is provisional. It cannot change after the first store release: confirm it, with the ownership of the matching domain, before T0024.

| Platform | Output | Needs |
| --- | --- | --- |
| Android | App bundle | Upload key, Play Console account |
| iOS, macOS | Archive | A Mac, Apple Developer account |
| Windows | MSIX | Windows machine, signing certificate |
| Linux | Bundle, then Flatpak or deb | libsecret |

Before a release: tests, migrations compatible with the previous version, a tested restoration, error reporting without personal data, a version number raised in `pubspec.yaml`.

Production migrations are applied by a person after approval, never automatically.
