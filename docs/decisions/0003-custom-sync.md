# 0003: Own synchronization protocol

**Context.** The project needs a queue, retries, conflict choices shown to people and no silent loss.

**Options.**

1. A synchronization service such as PowerSync. Proven, but another company would process health data, it has its own cost, and conflict choices would still have to be written.
2. Reading tables by `updated_at`. Simple, but it can skip rows written by slow transactions and trusts clocks.
3. Two database functions and a queue on the device.

**Decision.** Option 3. Push compares each changed field with the value the device started from. Pull uses transaction identifiers.

**Consequences.** No extra service, works on a self-hosted Supabase, access rules apply as they are. We own the correctness, so the protocol has tests on both sides. A long transaction in the database delays what devices receive.
