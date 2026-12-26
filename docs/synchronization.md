# Synchronization

A queue on each device, two functions on the server. Implemented in `supabase/migrations/*_sync.sql` and `lib/core/sync/`. Why it is custom: [ADR-0003](decisions/0003-custom-sync.md).

```mermaid
sequenceDiagram
  participant D as Device
  participant S as Supabase
  D->>D: save record + queue entry (one transaction)
  D->>S: sync_push(up to 50 operations, in order)
  S-->>D: applied / conflict / rejected, with the server row
  D->>D: store server row, remove or mark the entry
  loop each table
    D->>S: sync_pull(table, cursor)
    S-->>D: changed rows, new cursor
  end
```

## Queue

| Column | Meaning |
| --- | --- |
| `op_id` | UUID, the idempotency key |
| `seq` | Local order |
| `practice_id`, `entity_table`, `entity_id` | Target |
| `kind` | `insert` or `update`. A deletion is an update of `deleted_at` |
| `patch` | Only the fields that changed |
| `base` | The values those fields had before the change |
| `status` | `pending`, `conflict`, `rejected` |
| `conflict_fields` | The fields to choose, for a conflict |
| `error_code`, `error_message`, `attempts` | Failure tracking |

Editing the same record again before it is sent adds an entry whose base is the previous local value. Entries are not merged, because the first may already be on its way. One exception: a text saved while it is typed (`mergeWithLast`) joins the last entry of the queue, when that entry is about the same record and was never sent. Taking a batch counts the attempt in the same transaction, so an entry never grows on its way.

**Shadow.** While a record has waiting entries, its last server version is kept in `sync_shadows`. The visible record is that version with the waiting changes on top. The shadow is what a conflict is compared with, and what comes back when a refused change is given up.

**Batches.** Up to 50 entries leave in order. A batch stops before the second change of the same record, since that change and those after it may depend on the first answer.

## Push

`sync_push(ops)` runs with the rights of the caller: row level security applies to each operation.

- **Idempotent.** An accepted `op_id` is recorded in the same transaction. Sending it again returns the first answer.
- **Independent.** One refused operation does not undo the others. A temporary database error aborts the whole call, which is retried.
- **Field-level comparison.** For each changed field, the server compares its current value with `base`. If somebody else changed that field to something different, the operation is a conflict and nothing is written. Changes to different fields of the same record merge without a question.
- **Nothing dropped.** An unknown or protected field refuses the operation instead of being ignored.

Answers: `applied`, `conflict` (with fields), `rejected` (with a code).

| Code | Meaning | Device |
| --- | --- | --- |
| `42501` | No right on the record, or it does not exist | Shown as refused |
| `23514`, `23502`, `23503`, `22023` | Invalid data | Shown as refused, can be corrected |
| `DF001`, `DF003` | Protected field | Application error, reported |
| `DF002` | The record is locked | Shown, suggests a correction record |
| `DF004`, `DF005` | Billing rule, overpayment | Shown in the invoice |

While an entry of a record is in conflict or refused, later entries of that record wait. Records that depend on it may be refused in turn. Once the first problem is solved, the entries refused after it are sent again by themselves.

## Pull

`sync_pull(practice, table, cursor)` returns rows ordered by `(sync_xid, id)`. `sync_xid` is the transaction that last wrote the row. Rows from transactions newer than the oldest one still open are held back until the next call. A clock or a sequence could skip a row written by a slow transaction; this cannot. `supabase/tests/run_local.sh` proves it with two connections.

A pulled row never replaces a waiting change. It becomes the new shadow, its other fields appear at once, and the waiting entry is settled by the next push. A row with a lower version than the local one is ignored.

**Epoch.** Every answer carries an identifier of the database history. After restoring a backup, run `update private.sync_epoch set epoch = gen_random_uuid()`. Devices then forget their cursors and download everything again. Records created after the backup remain on the devices that had them, but the server does not know them any more: they are kept rather than deleted.

**Access changes.** When the role or permissions of the member change, the device clears the tables it may no longer read and downloads the ones it gained.

## Conflict rules

| Record | Rule |
| --- | --- |
| Patients, alerts, appointments, plans, catalogue, settings | Different fields merge. Same field: the person chooses |
| Draft consultations and prescriptions | Same, and both texts are shown |
| Finalized consultations and prescriptions | Locked. A correction is a new record |
| Tooth findings | Each finding is its own record, so two people adding findings never conflict |
| Issued invoices | Locked, except cancellation with a reason |
| Payments, stock movements | Append only. A mistake is reversed by a new record |
| Stock level, balances, totals, numbers | Computed by the server, never sent |
| Two appointments at the same time | Both kept, the agenda shows the overlap |
| Deleted on one side, edited on the other | The edit is applied to the deleted record, which stays deleted. The other fields remain in the record and can be restored |

The person chooses between "Cet appareil" and the other version. Keeping their own sends a new operation based on the server value. The version not kept stays in `sync_conflicts`, readable by its author for 30 days. The clean-up job is part of T0024.

## When it runs

At launch, after each save (short delay), when connectivity returns, every few minutes while open, and on "Synchroniser maintenant". Not in the background yet (T0027): iOS decides alone when such work runs, and desktop systems run it only while the application is open. Nothing is lost meanwhile, as the queue is on the device.

**A network is not a success.** Connectivity only triggers an attempt. The status says "À jour" only after a push that left nothing waiting and a pull that completed.

## Retry

Network errors, timeouts, 429 and 5xx answers: 2 s, 4 s, 8 s and so on up to 5 minutes, with random variation. Never abandoned. `rejected` entries are not retried alone: a person corrects or retries them. An expired session pauses the queue.

## States shown

| State | Condition |
| --- | --- |
| À jour | Nothing waiting, last cycle complete |
| 3 en attente | Entries waiting, no problem |
| Synchronisation | A cycle is running |
| Hors ligne | No connection |
| À réessayer | A refused entry, or repeated failures |
| 1 conflit | A choice is needed |

Order of priority when several apply: conflict, retry, offline, running, waiting, up to date.

## Limits

- `sync_operations` grows with use. Entries older than 90 days can be removed, since no device retries for that long without having pulled (T0024).
- Pull is per table. Records of different tables may arrive in different calls, so the interface tolerates a missing parent for a moment.

## Files

The content of documents does not travel in the queue. After each successful cycle, `FileTransfer` sends the files whose record is on the server, one at a time, then writes `uploaded_at` through the queue. Details: [documents](features/documents.md).
