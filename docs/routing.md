# Routing

GoRouter only. All paths are constants in `lib/app/router/routes.dart` and the tree is built in `app_router.dart`. Widgets navigate with those constants, never with typed paths.

## Guards

One `redirect` function reads `SessionCubit` and the router refreshes when it changes.

| Session | Allowed | Otherwise |
| --- | --- | --- |
| Starting | `/splash` | `/splash` |
| Signed out | `/welcome`, `/login`, `/register`, `/forgot-password` | `/welcome` on mobile, `/login` on desktop |
| Signed in, no practice | `/setup` | `/setup` |
| Locked | `/unlock` | `/unlock` |
| Ready | The application | `/home` when coming from the pages above |

The requested location is kept in `from`, so a link opens after sign-in or unlock.

Each section declares the permission it needs. Without it, the section stays in the menu with a padlock and its page explains that access is missing, as in the design. This is a courtesy: the database enforces access ([security](security.md)).

## Shells

`StatefulShellRoute` keeps the state of each section. One route tree serves both layouts:

- under 840 px: bottom bar with Accueil, Patients, Agenda, Clinique, Plus;
- from 840 px: sidebar with 12 sections and 3 at the bottom, a top bar with search, status and creation. Under 1200 px, or when the user folds it, the sidebar shows icons only.

## Paths

`/home`, `/patients`, `/patients/:patientId`, `/agenda`, `/clinical`, `/odontogram`, `/treatments`, `/prescriptions`, `/documents`, `/invoices`, `/payments`, `/inventory`, `/reports`, `/staff`, `/subscription`, `/settings`, `/sync`, `/more`.

Deep links use the same paths. The password recovery link opens `/reset-password`; its scheme is set in [supabase_setup.md](supabase_setup.md).
