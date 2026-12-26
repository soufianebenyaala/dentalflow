# Inventory

Task: T0018. Designs: MInventory, MProduct, MProductNew, DInventory.

## Purpose

Know what is left and what to order.

## Requirements

- Products with category, threshold, supplier, expiry and price.
- Stock changes only through movements: received, used, correction.
- State: in stock, low, out. Alert on the dashboard.
- Suppliers and order preparation (no design yet).

## Domain

- **Entities:** `Product`, `StockMovement`, `StockLevel`
- **Rules:** in `Product` and `MovementReason`
- **Repository contract:** `InventoryRepository`

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `inventory_items`, `inventory_movements`, `suppliers`

## Choices

- The stock is always the sum of the movements known on the device. The column of the server does not know those made offline yet.
- A product is low below its threshold, not at it. At zero it has run out, whatever its threshold.
- The reason follows the direction: more is a reception, less is a use. A correction does both.
- The quantity can be typed, because a delivery is rarely one box.
- A movement is never changed or deleted. One refused by the server is struck through and does not count.
- The supplier is written in the form. A known name is found whatever its capitals, otherwise it is added.
- The expiry is the last day of the month printed on the box.
- An order brings the stock to twice the threshold. The list is exported for the supplier, nothing is sent from the app.
- Deleting a product hides it. Its movements stay.

## Limits

- One expiry for a product, not one for each box received.
- No page for the phone and the e-mail of a supplier, because there is no design for it.

## Presentation

- **State:** `InventoryCubit` (list, writing), `StockCountCubit` (the movement being prepared)
- **Navigation:** `/inventory`, `/inventory/new`, `/inventory/:productId`, `/inventory/:productId/edit`

## Tests

- Level equals the sum of movements, confirmed and waiting.
- Two devices using the last box offline: level below zero is shown to correct.
- State at exactly the threshold.
