# 0006: Fixed roles, adjustable permissions

**Context.** The brief suggests `roles` and `permissions` tables. The design has three roles and nine permissions switched per role.

**Decision.** Roles and permission keys are database types. `role_permissions` holds the switches of each practice. The owner is a flag on a member and always has every right.

**Consequences.** Simple policies, evaluated once per query. A practice cannot invent a role. Adding one is a migration.
