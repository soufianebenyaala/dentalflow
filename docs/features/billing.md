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
- **Use cases:** `IssueInvoice`, `RecordPayment`, `ReversePayment`, `CancelInvoice`
- **Repository contract:** `InvoiceRepository`, `PaymentRepository`

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `invoices`, `invoice_items`, `payments`

## Presentation

- **State:** `InvoiceListCubit`, `InvoiceEditorCubit`, `PaymentCubit`
- **Navigation:** `/invoices`, `/invoices/:invoiceId`, `/payments`

## Tests

- VAT included in 235,000 DT at 7 % is 15,374 DT.
- An invoice issued offline has no number until it is synchronized.
- Two devices paying the same balance offline: the second is refused and shown.
- State from the amounts, including after a reversal.
