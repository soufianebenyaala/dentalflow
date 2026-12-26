# Billing: invoices and payments

Task: T0016. Designs: MInvoices, MInvoice, MInvoiceNew, MPayments, MReceipt, DInvoices, DInvoiceNew, DPayments.

## Purpose

Invoice treatments, take payments and know what is owed.

## Requirements

- Draft with items from the catalogue or a plan.
- Issue: number, total and VAT set by the server, then locked.
- Payments in cash, card, cheque or transfer, partial allowed. Overpayment refused.
- Balance and state: unpaid, partial, paid.
- Receipt and invoice as PDF.
- Mistakes: reverse the payment, cancel the invoice with a reason.
- VAT rate, prefix and footer in settings.

## Domain

- **Entities:** `Invoice`, `InvoiceItem`, `Payment`, `Money`
- **Rules:** in `Invoice`, checked again by `LocalInvoiceRepository` and the server
- **Repository contract:** `InvoiceRepository`

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `invoices`, `invoice_items`, `payments`

## Choices

- The total, the tax and the balance are always added up from the lines and the payments. The columns of the server are not known yet for what was made offline.
- An invoice made offline is locked at once and waits for its number. It cannot be printed before, so that no paper exists without a number.
- A receipt can be printed before it has its number, and says so.
- A payment refused by the server, for example because the invoice was paid on another device, stays visible and does not count.
- A payment is never changed or deleted. Its reversal is a second entry.
- A finished treatment is on one invoice only. The device checks it, and the server checks it again when the invoice is issued. Cancelling the invoice frees it.
- Exported tables open in French versions of Excel. A name that looks like a formula is neutralized.
- The invoice keeps the VAT rate of the day it was issued.

## Limits

- What Tunisian law requires on an invoice was not verified. An accountant must confirm it before real use.
- All the invoices of the practice are read at once. To measure with several years of data (T0024).

## Presentation

- **State:** `BillingCubit` (lists, payments, reversals), `InvoiceEditorCubit`
- **Navigation:** `/invoices`, `/invoices/new`, `/invoices/:invoiceId`, `/invoices/:invoiceId/edit`, `/payments`, `/payments/:paymentId`, and a tab of the patient record

## Tests

- VAT included in 235,000 DT at 7 % is 15,374 DT.
- An invoice issued offline has no number until it is synchronized.
- Two devices paying the same balance offline: the second is refused and shown.
- State from the amounts, including after a reversal.
