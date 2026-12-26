# 0002: Packages

Versions checked on pub.dev on 2026-12-26 with Flutter 3.50.4.

| Package | Reason |
| --- | --- |
| `flutter_bloc`, `go_router`, `freezed`, `json_serializable`, `get_it`, `drift`, `supabase_flutter`, `equatable` | Required by the project |
| `material_ui` | Since Flutter 3.47, Material lives in this official package and `package:flutter/material.dart` is deprecated |
| `shared_preferences` | Language, theme and sidebar of the device, needed before sign-in. Nothing sensitive |
| `sqlite3` | Drift's engine. Its build option `sqlite3mc` gives the encryption. `sqlcipher_flutter_libs` is discontinued |
| `flutter_secure_storage` | Database key and session in the system key store |
| `connectivity_plus` | A hint to try synchronizing. Never proof of success |
| `uuid` | Identifiers created on the device |
| `intl`, `flutter_localizations` | Three languages, dates and amounts |
| `path_provider`, `path` | Location of the local database |
| `flutter_svg` | The logo and icons of the design are vectors |
| `http` | Recognizes network errors of the Supabase client. Already one of its dependencies |
| `path_parsing` | Reads the tooth drawings of the canvas. Already used by `flutter_svg`, which cannot recolor the parts of a tooth |
| `pdf` | Makes prescriptions, invoices and receipts on the device, without a network. Joins Arabic letters |
| `printing` | Print dialog and sharing of each system |
| `timezone` | Appointments follow the clock of the practice, not of the device, with the summer time rules of each zone |
| `url_launcher` | Calls a patient from their record. Already a dependency of `supabase_flutter` |
| `image_picker` | Camera and gallery of phones. Turns the HEIC format of iPhones into JPEG |
| `file_selector` | Opens and saves files with the dialogs of each system |
| `share_plus` | Sends an image to another application on phones |
| `crypto` | Hash that proves a downloaded file is intact |
| `cryptography` | Slow hash of the local code |
| `local_auth` | Fingerprint, face and Windows Hello, through the dialogs of each system |

Tests: `bloc_test`, `mocktail`.

Not used: `dartz` or `fpdart` (Dart's sealed classes cover the need), `injectable` (a generator for a few lines), `riverpod`, `provider` and others (excluded by the project).

Later, with their task: `workmanager` (T0023), an error reporting service (T0024).
