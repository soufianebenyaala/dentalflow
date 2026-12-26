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

- **Entities:** `InventoryItem`, `StockMovement`, `StockLevel`, `Supplier`
- **Use cases:** `RecordMovement`
- **Repository contract:** `InventoryRepository`, `SupplierRepository`

## Data

- **Sources:** Drift tables and the sync queue. No direct network call
- **Tables:** `inventory_items`, `inventory_movements`, `suppliers`

## Presentation

- **State:** `InventoryCubit`, `InventoryItemCubit`
- **Navigation:** `/inventory`, `/inventory/:itemId`

## Tests

- Level equals the sum of movements, confirmed and waiting.
- Two devices using the last box offline: level below zero is shown to correct.
- State at exactly the threshold.
