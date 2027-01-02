# Workaround: `unused-now-clock`

- **Issue**: https://github.com/arrrrny/zuraffa_purchase/issues/72
- **Owning repo**: `arrrrny/zuraffa_purchase`
- **Status**: Active workaround (tracked for `/skill:workaround-whole unused-now-clock`)

## Why

`PurchaseStoreAdapter.now` (`packages/zuraffa_purchase/lib/src/purchase_store_adapter.dart:55`),
`PurchaseSubscriptionStore.now` (`packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart:56`),
and `PurchaseModule` (`packages/zuraffa_purchase/lib/src/di.dart:82`) accept and
document `int Function()? now` as the fallback timestamp when the store reports
no purchase date, but neither adapter reads `now`. Because
`PurchaseOutcome.purchasedAt` is non-nullable, the example cannot verify the
documented fallback-clock behavior.

## What

- `packages/zuraffa_purchase/example/test/example_verification_test.dart`:
  passes `now: () => 5000` to `PurchaseStoreAdapter` and asserts the product
  mapping and purchase conversion without asserting that `now()` replaces
  `purchasedAt`. Tagged inline with `WORKAROUND(unused-now-clock)`.

## Proper Implementation Plan

1. Decide in `arrrrny/zuraffa_purchase#72` whether `now` should be consulted
   when a store omits `purchasedAt` or deprecated/removed across `PurchaseModule`,
   `PurchaseStoreAdapter`, and `PurchaseSubscriptionStore`.
2. Add a unit test in `packages/zuraffa_purchase/test/` asserting the decided
   behavior.
3. Update `packages/zuraffa_purchase/example/test/example_verification_test.dart`
   and remove this workaround directory.

## Exit Criteria

- `arrrrny/zuraffa_purchase#72` is closed/merged.
- `example_verification_test.dart` asserts the canonical `now` contract with no
  `WORKAROUND(unused-now-clock)` comment remaining.
