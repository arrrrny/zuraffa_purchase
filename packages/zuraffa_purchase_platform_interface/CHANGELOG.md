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

- Zuraffa v8 migration (arrrrny/zuraffa_purchase#11): the shared store core
  builds against the v8 purchase contract and is composed into the family's
  `PurchaseModule` by each platform adapter.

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

- The store-specific knowledge the shared core cannot hold itself moved into
  three seams the platform adapter supplies: `StorePeriodResolver` reads the
  billing period of a product, `StorePurchaseParamBuilder` builds the
  purchase parameter — including the plan change — and `StoreErrorFactory`
  maps a native store error onto the domain's typed failure. The core no
  longer depends on `in_app_purchase_storekit`, so an Android consumer does
  not pull a StoreKit implementation it can never use.
- A purchase that replaces a subscription is either replaced by the store or
  refused. It is never bought as a second purchase: the store that cannot
  replace a subscription raises `plan_change_unsupported`, and a subscription
  the store client does not know raises `plan_change_unknown`.
- A purchase waits for the terminal transaction of *its own* request. The
  store accepts the request first, the wait starts from the sequence the
  store had reached by then, and a restored or a deferred transaction does not
  settle it — so a purchase never resolves on a transaction the store
  replayed from an earlier session.
- A purchase that never settles fails with the typed `timeout` failure
  instead of an unreachable-store failure: the sheet was opened and the store
  never answered, which is a different condition with a different retry
  decision.
- Finishing a purchase is idempotent. A transaction the store does not know,
  a deferred one and one the store no longer waits for are no-ops, and a
  transaction is never finished twice.
- `StoreApi.dispose()` releases the store's subscription to the platform's
  stream, and the event queue's diagnostic buffer is bounded, so a
  long-lived app does not keep every transaction it ever saw.
- The `InAppPurchaseStoreClient` reuses the product details the catalog
  query already resolved, so buying a product the app just listed does not
  query the store for it a second time.
- `InAppPurchaseStoreClient` gained a test suite of its own: the price and
  currency mapping, the derived transaction id, the error classification, the
  idempotent finishing, the yearly expiry and the plan-change paths are all
  covered.

## 0.1.1

- No code change: released in lockstep with the `zuraffa_purchase` family so
  the in-family version constraints stay aligned across the five packages.

## 0.1.0

- Initial release of the shared store core: the `StoreClient` transport seam,
  the `in_app_purchase`-backed `InAppPurchaseStoreClient`, the `StoreEventQueue`
  and the `InAppPurchaseStoreApi` flow.
- A purchase resolves on the terminal transaction for the requested product, a
  restore settles after a quiet window, and a purchase that never settles fails
  with a typed, named timeout instead of hanging.
- The adapters pin `in_app_purchase_storekit: ^0.4.15`, so an app's build
  carries none of the StoreKit 1 deprecation warnings.
