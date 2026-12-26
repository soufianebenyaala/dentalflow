# Authentication and practice setup

Task: T0006. Designs: MSplash, MWelcome, MLogin, MRegister, MForgot, MReset, MPractice, MDentist, MClinicInfo, MInvite, MDone, DLogin, DRegister, DForgot, DOnboard.

## Purpose

Open an account, sign in, recover a password, create or join a practice, and open the application without a network.

## Requirements

- Register with name, e-mail, phone and password (8 characters or more), then confirm the e-mail.
- Sign in, sign out, recover and change a password.
- After sign-in: open the practice, accept an invitation, or create a practice in steps.
- Open offline on a device that has already signed in.
- Local code, with growing delays and a full sign-in after ten mistakes.
- Warn before signing out while changes are waiting.

## Domain

- **Entities:** `Account`, `Registration`, `Membership`, `Invitation`, `PracticeDraft`
- **Rules:** `LocalCodeRules`, and the session rules in `SessionCubit`. The rest calls a repository directly, so there is no use case class
- **Repository contract:** `AuthRepository`, `PracticeRepository`, `LocalCodeRepository`. `Workspace` (core) opens the local data of an account

## Data

- **Sources:** Supabase Auth, the practice functions, secure storage, and a local copy of the memberships
- **Tables:** `profiles`, `practices`, `practice_members`, `role_permissions`, `practice_invitations`, `devices`

## Presentation

- **State:** `SessionCubit` (application), `AuthFormCubit` (the four forms), `SetupCubit`, `UnlockCubit`, `LocalCodeCubit`
- **Navigation:** `/splash`, `/welcome`, `/login`, `/register`, `/forgot-password`, `/reset-password`, `/setup`, `/unlock`, `/renew-session`

## Differences with the design

- The sign-in page has no "Utiliser mon code local": the code is asked at start, on its own page, which the design does not show.
- Invitations send no e-mail yet. The page says so, and the invitation waits for an account with that address.
- The dentist photo and the terms of use are absent: there is no file transfer (T0015) and no published terms.
- The desktop setup has the five steps of mobile, where the design shows four.

## Limits

- On Linux, a system without any secret service stops the application at start: the storage package aborts. A locked one shows a message.
- E-mail links open the application on Android, iOS and macOS. Windows and Linux need an installer that registers the link (T0024); the person can use a phone, or sign in after confirming.

## Tests

- Each session state leads to the right route.
- Offline start with a known account and an expired token.
- Wrong code: delay, then full sign-in.
- Creating a practice twice after a lost answer gives one practice.
