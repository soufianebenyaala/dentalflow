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

- **Entities:** `Member`, `MemberRole`, `Permission`, `ActivityEntry`
- **Use cases:** `InviteMember`, `ChangeMemberAccess`, `UpdateRolePermissions`
- **Repository contract:** `StaffRepository`

## Data

- **Sources:** Server functions, and the local copy of members
- **Tables:** `practice_members`, `practice_invitations`, `role_permissions`, `audit_log`

## Presentation

- **State:** `StaffCubit`, `PermissionsCubit`
- **Navigation:** `/staff`, `/staff/permissions`, permission `team_settings`

## Tests

- A removed permission clears the related local data after synchronization.
- The owner cannot be suspended.
- Another account cannot use an invitation.
