# Bug Assessment: StoreKit 2 error paths leak a platform exception and drop the pending finish

- **Slug**: storekit-error-paths
- **Created**: 2026-12-15
- **Source**: https://github.com/arrrrny/zuraffa_purchase/issues/31 (host: github.com — URL trust policy: allowlisted)
- **Verdict**: valid
- **Severity**: medium

## Report (summarized)

From the hardware verification of #25 on macOS 26.7.3 (StoreKit Testing session):

1. A failed/cancelled purchase surfaces `PlatformException(unknown, StoreKitError,
   Stacktrace: [in_app_purchase_storekit wrapError … SK2Product.purchase …])`
   instead of a `PurchaseException` with the `cancelled` code.
   Measured: `CHECK cancelled: FAIL - the store leaked PlatformException(unknown): StoreKitError`
2. On relaunch, the transaction left unfinished by the previous run is
   re-delivered and `restore()` returns it, but with `pendingFinish=false`, so
   the app cannot acknowledge it.
   Measured: `CHECK relaunch restore: INFO - …:restored#1 pendingFinish=false`,
   `CHECK relaunch replays unfinished transaction: FAIL - …`

## Symptom

A purchase that StoreKit aborts escapes the typed port vocabulary as a raw
plugin exception, and a replayed unfinished transaction is reported as already
acknowledged. Expected: a typed `PurchaseException` (code `cancelled`) for the
aborted purchase, and `pendingFinish=true` for the replayed transaction.

## Reproduction

1. Run the #25 verification app on macOS with the StoreKit Testing session
   (`failTransactionsEnabled` + `failureError = .paymentCancelled`).
2. Trigger a purchase: `in_app_purchase_storekit`'s `SK2Product.purchase`
   throws and the error crosses the port unchanged.
3. Relaunch with an unfinished transaction left by the previous run: the
   startup replay and `restore()` both report it as `restored` with
   `pendingFinish=false`.

Hardware reproduction needs macOS + Xcode; on this Linux host the two code
paths are exercised through the package's plugin doubles instead.

## Suspected Code Paths

- `packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart:startPurchase`
  — `purchases.buyNonConsumable` is awaited without a `PlatformException`
  handler, so the plugin's exception leaves the port.
- `packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart:_map`
  and `complete` — both read `PurchaseDetails.pendingCompletePurchase` directly.
  `in_app_purchase_storekit`'s `SK2PurchaseDetails.pendingCompletePurchase`
  is `status == PurchaseStatus.purchased`, and `restore()` re-delivers current
  entitlements with status `restored` (native `restorePurchases` sends
  `Transaction.currentEntitlements` as `.restored`), so a replayed unfinished
  transaction is reported as needing no finish.

## Root Cause Hypothesis

High confidence. Two independent gaps in the `in_app_purchase` transport:
(1) no normalization of the platform error the StoreKit 2 purchase call throws
(the Swift error is forwarded as `PlatformException(code: "\(error)", message:
"\(type(of: error))")` by the plugin's Pigeon `wrapError`, which for the
cancelled test-session purchase is `unknown` / `StoreKitError`);
(2) `pendingCompletePurchase` is narrower than "the store is still waiting for
this transaction", so restored transactions are never flagged nor finished.

## Proposed Remediation

**Preferred**:

- Catch `PlatformException` around the purchase call in
  `InAppPurchaseStoreClient.startPurchase` and map it to the domain's typed
  failure: the StoreKit 2 cancellation shape (`unknown` / `StoreKitError`) is
  `PurchaseException` code `cancelled`; every other platform error is
  `store_error`. Nothing leaks.
- Introduce `_needsFinish(PurchaseDetails)` = `pendingCompletePurchase ||
  (status == restored && purchaseID != null)` and use it in both `_map` and
  `complete`. Finishing an already-finished transaction is a no-op on the
  store, so marking every restored entitlement is safe and matches Apple's
  "finish everything you deliver" rule.

**Alternatives**:
- Extend the `StoreErrorFactory` seam to platform errors and keep the mapping in
  the macOS adapter. More faithful to the dialect layering, but a bigger API
  change for one classification; the transport already owns the plugin's
  exception shape.

**Files likely to change**:
- `packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart`
- `packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart`

**Tests to add or update**:
- a purchase that throws `PlatformException(unknown, StoreKitError)` raises a
  `PurchaseException` with code `cancelled`, never the platform exception;
- any other platform error maps to `store_error`;
- a transaction delivered as `restored` is mapped with `needsFinish: true`;
- `complete()` acknowledges a restored transaction.

## Risks & Considerations

- `StoreKitError.unknown` is the only Dart-side distinction the plugin gives
  for the aborted purchase; a genuine unclassified StoreKit 2 error is
  therefore reported as `cancelled` (recoverable) rather than a store error.
  The alternative is leaking an untyped exception, which the port contract
  forbids.
- Flagging every restored entitlement as pending finish makes the app call
  finish again for already-finished current entitlements; the native finish is
  a no-op when the transaction is no longer found, so this is harmless.
- The macOS hardware path cannot be re-verified on this host (Linux, no
  StoreKit).

## Open Questions

- None: the issue names both expected outcomes and the measured evidence.
