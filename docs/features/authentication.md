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

- **Entities:** `AuthUser`, `Session`, `Practice`, `Membership`, `PracticeInvitation`
- **Use cases:** `CreatePractice`, `UnlockWithCode`. Sign-in and recovery call the repository directly
- **Repository contract:** `AuthRepository`, `PracticeRepository`, `LocalCodeRepository`

## Data

- **Sources:** Supabase Auth, the practice functions, secure storage, and a local copy of the memberships
- **Tables:** `profiles`, `practices`, `practice_members`, `role_permissions`, `practice_invitations`, `devices`

## Presentation

- **State:** `SessionCubit` (application), `LoginCubit`, `RegisterCubit`, `ForgotPasswordCubit`, `PracticeSetupCubit`, `UnlockCubit`
- **Navigation:** `/splash`, `/welcome`, `/login`, `/register`, `/forgot-password`, `/reset-password`, `/setup`, `/unlock`

## Tests

- Each session state leads to the right route.
- Offline start with a known account and an expired token.
- Wrong code: delay, then full sign-in.
- Creating a practice twice after a lost answer gives one practice.
