# Staff and permissions

Task: T0021. Designs: MStaff, MRoles, DStaff.

## Purpose

Give each person the access they need.

## Requirements

- List with role, last activity and state.
- Invite by e-mail, revoke, accept.
- Change a role, suspend a member. Needs the network.
- Permission table per role. The owner keeps everything.
- Recent activity of the team.

## Domain

- **Entities:** `Member`, `SentInvitation`, `TeamActivity`, `RoleAccess`; `Permission` and `PracticeRole` belong to the practice feature
- **Repository contract:** `StaffRepository`. Inviting stays in `PracticeRepository`, which the setup uses too

## Data

- **Sources:** `SyncedStaffRepository`: the local copy for members and permissions, `StaffRemote` for the rest
- **Tables:** `practice_members`, `practice_invitations`, `role_permissions`, `audit_log`

## Choices

- Suspending or changing a role waits for the server, so that the page never says that access is closed when it is not. Permissions are saved offline and sent like other changes; the server applies them at once.
- Dentists keep every permission, as in the design. Only the two other roles can be changed.
- The activity names what was done ("Rendez-vous déplacé") and who did it apart. A sentence would need the gender of the person in Arabic.
- The same thing done several times in a row counts once. The log holds no patient name and no value.
- The last activity is the last change that the person made. Reading is not logged.
- The design promises an e-mail with a link valid for 7 days. No e-mail is sent yet and an invitation lasts 14 days, so the texts say what happens.

## Limits

- A device that stays offline keeps its copy until it synchronizes.

## Presentation

- **State:** `StaffCubit`, `PermissionsCubit`
- **Navigation:** `/staff`, `/staff/permissions`, permission `team_settings`

## Tests

- A removed permission clears the related local data after synchronization.
- The owner cannot be suspended.
- Another account cannot use an invitation.
