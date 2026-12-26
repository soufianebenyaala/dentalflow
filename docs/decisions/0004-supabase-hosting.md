# 0004: Where health data is hosted

**State: open. The owner decides, with legal advice.**

**Context.** The project requires Supabase. Its cloud has no region in Tunisia. Two public guides linked to the Tunisian authority (INPDP) say:

- processing health data needs a declaration and a prior authorization ([physicians](https://rm.coe.int/protection-des-donnees-personnelles-guide-pratique-a-destination-des-m/1680a8dd33));
- hosting outside the national territory is not allowed, and the host in Tunisia must be accredited ([health research](https://rm.coe.int/guide-de-sensibilisation-a-la-protection-des-donnees-personnelles-dans/1680a8dd2f)).

These are secondary sources, read on 2026-12-26 through an automatic summary. The second is about research. The rule for a private practice using cloud software must be confirmed with the INPDP or a lawyer.

**Options.**

| Option | For | Against |
| --- | --- | --- |
| A. Supabase self-hosted with an accredited host in Tunisia | Answers the hosting rule directly. Same code and migrations | We operate it: updates, backups, monitoring |
| B. Supabase cloud in Europe, with an authorization | Nothing to operate | May be refused, and takes an unknown time |
| C. Local only at first, no cloud | No transfer | No sharing between devices, a lost device is lost data |

**Recommendation.** Develop on the hosted project with invented data, ask the question now, and plan for A.

**Until then.** No real patient data on the hosted project.
