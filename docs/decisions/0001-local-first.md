# 0001: Screens read only the local database

**Context.** A practice must keep working without a network, and screens must be fast.

**Decision.** Every read is a local query that is watched. Every write is a local transaction that also adds a queue entry. Only the sync engine talks to the data API.

**Consequences.** One path to test, online or not. The first download of a practice takes time. Local data must be encrypted. Rules enforced by the server can refuse a change after the person has moved on, so refusals need a visible place.
