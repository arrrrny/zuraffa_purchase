## 8.0.0-dev.82 - 2027-01-02

- Lockstep 8.0.0-dev.82 release: `zorphy`/`zorphy_annotation ^5.0.1`, `zuraffa_core ^8.0.0-dev.82`, `zuraffa_ci ^1.5.16`, `zuraffa_mutation_gate ^0.20.7`, `zuraffa_mutation_test ^2.0.13`, Dart `^3.14.0`.

## 8.0.0-dev.72 - 2026-12-30

Release 8.0.0-dev.72: core/codegen 8.0.0-dev.72, zorphy 3.11.8, zuraffa_ci 1.5.13, mutation_test 2.0.11, mutation_gate 0.20.2

## 8.0.0-dev.70 - 2026-12-28

Mono-version alignment to 8.0.0-dev.70 (zuraffa_core ^8.0.0-dev.70, zorphy 3.11.7, zuraffa_ci 1.5.12, mutation_gate 0.20.1, mutation_test 2.0.9).

## 8.0.0-dev.66 - 2026-12-25

8.0.0-dev.66 train line (core/codegen/zuraffa/flutter dev.66), zorphy 3.11.4, mutation_gate 0.19.0, mutation_test 2.0.7, zuraffa_ci 1.5.8.

## 8.0.0-dev.63 - 2026-12-23

dev.63 release: zorphy 3.11.2, zuraffa_ci 1.5.7, mutation_test 2.0.5, mutation_gate 0.18.7

## 8.0.0-dev.61 - 2026-12-23

dev.61 release: zorphy 3.11.1, zuraffa_ci 1.5.5, mutation_test 2.0.4, mutation_gate 0.18.6

## 8.0.0-dev.60 - 2026-12-22

dev.60 release: zorphy 3.11.0, zuraffa_ci 1.5.4, mutation_test 2.0.3, mutation_gate 0.18.5

## 8.0.0-dev.59 - 2026-12-22

dev.59 release: zorphy 3.11.0, zuraffa_ci 1.5.4, mutation_test 2.0.3, mutation_gate 0.18.5

## 8.0.0-dev.58 - 2026-12-21

- Mono-version fleet alignment to 8.0.0-dev.58; internal dependencies refreshed; xml override 7.1.0.

## 8.0.0-dev.47 - 2026-12-17

8.0.0-dev.47: zorphy 3.9.6 line alignment

## 8.0.0-dev.46 - 2026-12-17

8.0.0-dev.46: carry the closed-upstream fix #2156 so locked consumers can proceed

## 8.0.0-dev.45 - 2026-12-17

Zuraffa 8.0.0-dev.45: zorphy ^3.9.5, zuraffa_core ^8.0.0-dev.45

## 8.0.0-dev.1

The Zuraffa v8 migration (arrrrny/zuraffa_purchase#11).

- Migrated to the v8 kernel (`zuraffa`/`zuraffa_core` 8,
  `zuraffa_subscriptions` 8): `PurchaseModule extends ZfaModule` replaces the
  GetIt composition root.
- Added `PurchaseStoreAdapter`, the v8 `SubscriptionStorePort`: trailing
  `ZfaContext` and typed `Result<T, AppFailure>` answers, with purchase
  failures restated in the kernel vocabulary.
- Added the normalized `EntitlementDocument` with typed `EntitlementPatch`es
  and per-leaf change tracking, the `ZfaStore`-backed
  `EntitlementProjection`, and the restart-safe
  `PurchaseJournal`/`PurchaseLedger` that never applies a transaction twice.
- Added the deterministic `MockPurchaseStore` (pending, success, restore,
  cancellation, expiration, failure) and receipt-free UI/telemetry
  projections (`PurchaseUiScreenDocument`, `PurchaseTelemetryEvent`).
- Added legacy purchase-result migration fixtures onto the public v8
  contracts.

### Breaking changes

- `EntitlementDocument.empty` is now the top-level
  `emptyEntitlementDocument()` (a static factory cannot be added to a
  generated archetype class).
- The projection types are `Purchase`-prefixed to stop shadowing `zuraffa_ui`:
  `UiScreenDocument` → `PurchaseUiScreenDocument`, `TelemetryEvent` →
  `PurchaseTelemetryEvent`, `UiEntitlementLeaf` → `PurchaseUiEntitlementLeaf`.
- Archetypes are constructible only through `fromTrusted` / `fromWire`; their
  public constructors are gone.
- `PurchaseJournalStorage.read` returns
  `Future<ZorphyBoundaryResult<PurchaseJournalSnapshot>?>` and `write` takes a
  `PurchaseJournalSnapshot` instead of raw JSON.
- `LegacyPurchaseResult.fromJson` is now `fromWire`.
- `LegacyPurchaseResult.pendingFinish` is `bool?` (an unknown pending state is
  no longer coerced to `false` at the boundary).

## 7.6.1 - 2026-11-20

- Fleet alignment to 7.6.1 and pub.dev 160/160 pana compliance.

## 7.3.9 - 2026-11-08

* fix(purchase): arm the purchase wait before startPurchase — StoreKit 2 delivers the transaction while the purchase call is in flight, and the broadcast event queue dropped it, hanging every purchase at its timeout (the Pro→Max upgrade hang)
* fix(fleet): post-upgrade verification fixes (changelog heading format, workspace member overrides, hard-coded version pins)
* fix(fleet): regenerate pubspecs via fleet_pubspec_tool (section-safe overrides)
* fix: address review comments on #7
* fix: address review comments on #2
* fix: address review comments on #5
* fix: keep the contract-lane hand-step marker single-copy (arrrrny/zuraffa#1984)
* fix: address review comments on #4

# Changelog

## 7.3.2 - 2026-10-31

Mono-version fleet alignment to 7.3.2: outbound send port lands in zuraffa_intents (shareText/shareFiles behind ShareIntentService); the whole family ships at one version.

## Unreleased

- The `PurchaseException` codes are now one condition each. `store_error` is
  the store answering with an error, while `store_unavailable` stays the
  store that cannot be reached at all; the two no longer share a code with
  opposite recoverability. `timeout` is the store that did not settle in
  time, `plan_change_unsupported` the store that cannot replace a
  subscription, and `plan_change_unknown` a subscription being replaced that
  the store client does not know. `PurchaseException.storeUnavailable` is now
  an alias of `storeError` — the name survives, the code did not.
- `StoreApi` grew a `dispose()` lifecycle hook, so a store that holds a
  subscription to the platform's stream can release it. The default
  implementation does nothing.
- `PurchaseSubscriptionStore` resolves the billing period per product:
  `billingPeriods` names the cycle length of a product id, and the fallback
  `billingPeriod` no longer decides the lifetime of every plan on its own.
- The purchase path makes two round trips to the store instead of three: the
  store reuses the product details the catalog query already resolved instead
  of asking the store for the product a second time. The port still asks the
  store whether it offers the product — the store reports a product it does
  not offer, and the domain contract depends on that answer.
- The port looks the store up when it is used, not when it is resolved, so
  registering the platform adapter after the port no longer pins the app to
  an unwired port for the lifetime of the process.
- `RecordingStoreApi` is a supported part of the public API, not an
  implementation detail: it is the scriptable store double an app uses to
  drive the store in its own tests.

## 0.1.1

- `PurchaseSubscriptionStore` now speaks the port's own error vocabulary: a
  `PurchaseException` raised by the purchase port leaves the adapter as a
  `SubscriptionException` carrying the same machine code and message. A
  consumer that catches `on SubscriptionException` — as `zuraffa_subscriptions`
  documents the port — now catches the failure too. Any other error
  propagates unchanged, and an unrecognised purchase-domain code surfaces as
  `store_unavailable`.
- `ScriptedPurchasePort` — the scriptable double for the purchase port seam,
  the twin of `RecordingStoreApi` on the store seam. A consumer can now drive
  the purchase domain, including its failure paths, without a device and
  without a platform adapter.

## 0.1.0

- Initial release of the app-facing purchase domain: `PurchasePort`,
  `PurchaseService`, `CatalogProduct`, `PurchaseOutcome`, `PurchaseStatus`,
  `PurchaseIntent` and the typed `PurchaseException` taxonomy.
- `StoreApiPurchasePort` adapts the store seam (`StoreApi`) to the port, and
  `RecordingStoreApi` is the scriptable test double the package ships for
  apps that want to drive the store in tests.
- `PurchaseSubscriptionStore` implements the `SubscriptionStorePort` of
  `zuraffa_subscriptions`, so a consuming app hands a real store straight to
  `SubscriptionService` instead of writing its own adapter.
- `registerPurchaseDependencies` wires the port, the service and the
  subscription store as lazy singletons; the registration order does not
  matter, and an unwired store surfaces the typed `PurchaseNotWired` failure.
