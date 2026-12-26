# 0005: The server numbers invoices and receipts

**Context.** The design proposes a number while the invoice is being written, also offline. Numbers must follow each other without a gap or a duplicate. Two offline devices cannot agree on the next one.

**Decision.** An invoice is a draft without a number. Issuing it is a change of status, sent like any other. The server assigns the number, the total and the VAT in the same transaction. Receipts are numbered when the payment arrives. The number restarts each year for each practice.

**Consequences.** Offline, the interface says the number will come with synchronization, and a print is marked provisional. The number field of the design becomes read only. Numbers follow the order of arrival on the server, which can differ from the invoice dates. Confirm with an accountant that this is acceptable.
