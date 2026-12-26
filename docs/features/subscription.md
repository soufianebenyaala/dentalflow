# Subscription

Task: T0022. Designs: MSub, DSub.

## Purpose

Fund the product while leaving people access to their data.

## Requirements

- **Blocked:** the brief describes a free and a premium plan, the design a trial then "Solo" and "Cabinet" without prices. The owner decides.
- Limits are checked by the server. The interface only explains them.
- The end of a trial never blocks reading or exporting data.
- Payment in Tunisia, and the store rules for digital subscriptions, are to be studied.

## Domain

- **Entities:** `Plan`, `Subscription`, `Entitlement`
- **Use cases:** `CheckEntitlement`
- **Repository contract:** `SubscriptionRepository`

## Data

- **Sources:** To define
- **Tables:** To define with the decision

## Presentation

- **State:** `SubscriptionCubit`
- **Navigation:** `/subscription`

## Tests

- Reaching a limit offline does not lose the record.
- An expired trial can still read and export.
