# Routing

GoRouter only. All paths are constants in `lib/app/router/routes.dart` and the tree is built in `app_router.dart`. Widgets navigate with those constants, never with typed paths.

## Guards

One `redirect` function reads `SessionCubit` and the router refreshes when it changes.

| Session | Allowed | Otherwise |
| --- | --- | --- |
| Starting | `/splash` | `/splash` |
| Signed out | `/welcome`, `/login`, `/register`, `/forgot-password` | `/welcome` on mobile, `/login` on desktop |
| Password recovery link opened | `/reset-password` | `/reset-password` |
| Practices could not be read the first time | `/splash`, with a retry | `/splash` |
| Signed in, no practice | `/setup` | `/setup` |
| Locked | `/unlock` | `/unlock` |
| Ready | The application, `/setup` to finish inviting, `/renew-session` | `/home` when coming from the pages above |

Pages change with `go`, never `push`: a pushed page stays on top when the session changes, so it would stay visible over the lock. A test refuses `context.push`. Details of a record are nested routes, which keep the back button.

The requested location is kept in `from`, so a link opens after sign-in or unlock.

Each section declares the permission it needs. Without it, the section stays in the menu with a padlock and its page explains that access is missing, as in the design. This is a courtesy: the database enforces access ([security](security.md)).

## Shells

`StatefulShellRoute` keeps the state of each section. One route tree serves both layouts:

- under 840 px: bottom bar with Accueil, Patients, Agenda, Clinique, Plus;
- from 840 px: sidebar with 12 sections and 3 at the bottom, a top bar with search, status and creation. Under 1200 px, or when the user folds it, the sidebar shows icons only.

## Paths

`/home`, `/patients`, `/patients/:patientId`, `/agenda`, `/clinical`, `/odontogram`, `/treatments`, `/prescriptions`, `/documents`, `/invoices`, `/payments`, `/inventory`, `/reports`, `/staff`, `/subscription`, `/settings`, `/sync`, `/more`.

E-mail links use `tn.dentalflow.app://auth-callback`. The Supabase package receives them, not the router, and the session then leads to the right page. Setup is in [supabase_setup.md](supabase_setup.md).
