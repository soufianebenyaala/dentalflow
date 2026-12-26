# Offline first

The application works from its local database, with or without a network. Being offline is a normal state, shown calmly and never blocking.

## Reading and writing

1. A screen watches a query on the local database.
2. Saving writes the record **and** its queue entry in the same local transaction. Either both exist or neither.
3. The interface updates from the local database at once.
4. The [sync engine](synchronization.md) sends the entry when it can and stores the confirmed server version.

## What works offline

| Available | Needs the network |
| --- | --- |
| Patients, alerts, agenda, consultations, odontogram, plans, prescriptions, stock | Creating an account, first sign-in on a device, password recovery |
| Preparing and issuing an invoice, recording a payment | The final invoice and receipt numbers, assigned on synchronization |
| Taking and viewing documents kept on the device | Files marked "En ligne seulement" |
| Reports computed from local records | Creating a practice, inviting people, changing roles |

An invoice issued offline shows "Numéro attribué à la synchronisation". A paper printed at that moment is marked provisional.

## Local storage

- Drift over SQLite, encrypted with SQLite3MultipleCiphers. A random 256-bit key per account is kept in the system key store.
- One database file per account, so two people sharing a computer never see each other's data.
- Files are kept in the application folder and are covered in T0015.

## Signing in offline

The first sign-in on a device needs the network. Afterwards:

- The session token lasts about an hour and is renewed when there is a network. **Work continues with an expired token**: reading and saving are local. Sending waits for a renewed session.
- If the server refuses to renew the session (password changed, account removed, session revoked), the application asks to sign in again. The waiting changes stay on the device and are sent after the **same** account signs in.
- The local code or biometrics open the application after a restart or an idle period. The code is not the account password. It is stored as a salted slow hash, attempts are slowed down, and after ten failures the full sign-in is required.

Limits to know:

- An offline device cannot learn that access was removed. It keeps what it had until its next contact.
- Anyone with the device and the code can read the local data. The code protects against casual access, the system lock and disk encryption protect against theft.
- A wrong device clock affects the dates typed on it. The order of changes comes from the server, never from clocks.

## Signing out

If changes are waiting, sign-out explains how many and offers to synchronize first. Local data is erased only after an explicit choice.

## Recovery

| Situation | Result |
| --- | --- |
| The application stops while saving | The transaction is complete or absent |
| It stops while sending | The operation is sent again with the same identifier, applied once |
| A record is refused by the server | It stays in the queue as "À réessayer" with its reason, nothing is deleted |
| The device is lost | What was synchronized is on the server. What was not is lost: the waiting count is therefore always visible |
| The key store is erased | The local file cannot be read. It is set aside, not deleted, and data is downloaded again |
| The server is restored from a backup | Devices notice and download again, their queue is kept |
