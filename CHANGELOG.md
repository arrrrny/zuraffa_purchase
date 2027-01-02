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

The Zuraffa v8 migration of the purchase family (arrrrny/zuraffa_purchase#11):
the family moves to the v8 kernel (`zuraffa`/`zuraffa_core` 8,
`zuraffa_subscriptions` 8), composes through `ZfaModule` instead of a GetIt
locator, and models entitlement state as normalized documents with
`ZfaStore`-backed reactive projections and a restart-safe transaction
journal. Hardware and pub.dev publishing remain on the post-merge release
train.

### Breaking changes

- Removed the GetIt registration functions `registerPurchaseDependencies`,
  `registerAndroidPurchaseDependencies`, `registerIosPurchaseDependencies`
  and `registerMacosPurchaseDependencies`. Compose a `PurchaseModule`
  instead (`createAndroidPurchaseModule()`, `createIosPurchaseModule()` or
  `createMacosPurchaseModule()` for a platform store).
- The SDK floor moved from `^3.11.0` to `^3.13.0`.
- `PurchaseSubscriptionStore` no longer implements `SubscriptionStorePort`;
  `PurchaseStoreAdapter` (exposed as `PurchaseModule.subscriptionStore`) is
  the v8 contract.

## 7.6.1 - 2026-11-20

7.6.1: pub.dev score improvements across the fleet — added a pana-recognized example/README.md to 12 packages (zuraffa_observability, session, storage, graphql, minio, tui, ffi, vendure, flutter, inappwebview, ocr, purchase); cleared all analyzer infos in zuraffa and zuraffa_flutter (deprecated flutter/material.dart -> material_ui, withOpacity -> withValues) for 50/50 static analysis.

## 7.6.0 - 2026-11-19

Fleet release 7.6.0: zuraffa_observability moves its OTel base to dartastic_opentelemetry with a sealed test-capture seam + facade re-exports (issue #4); zuraffa_vendure + zuraffa_graphql adopt graphql_plus ^5.3.0; fleet-wide zorphy/zorphy_annotation raised to ^2.5.1 with all entities regenerated from scratch.

## 7.5.0 - 2026-11-15

Release 7.5.0: Signal-backed view-state migration template with SignalScope ownership (#2076); signal listener/subscription cleanup on eager-delivery throw (#2081, #2083); UseCase/StreamUseCase catch-all SEVERE logs now carry the cause (#2077, #2079); dependencies upgraded and pinned to latest resolvable.

## 7.4.2 - 2026-11-13

- Mono-version fleet alignment to 7.4.2; internal dependencies refreshed; xml override 7.1.0.

## 7.4.1 - 2026-11-11

Fleet release 7.4.1: core adds zfa tunnel (Cloudflare-hosted MCP servers), MCP streamable-HTTP transport with usecase tools, blocking lifecycle hooks (#2032), typed tool param coercion (#2061); whole fleet mono-aligned to 7.4.1.

## 7.3.9 - 2026-11-08

* fix(purchase): arm the purchase wait before startPurchase — StoreKit 2 delivers the transaction while the purchase call is in flight, and the broadcast event queue dropped it, hanging every purchase at its timeout (the Pro→Max upgrade hang)
* fix(fleet): post-upgrade verification fixes (changelog heading format, workspace member overrides, hard-coded version pins)
* fix(fleet): regenerate pubspecs via fleet_pubspec_tool (section-safe overrides)
* fix: address review comments on #7
* fix: address review comments on #2
* fix: address review comments on #5
* fix: keep the contract-lane hand-step marker single-copy (arrrrny/zuraffa#1984)
* fix: address review comments on #4

## 7.3.8 - 2026-11-07

- Mono-version fleet alignment to 7.3.8; internal dependencies refreshed; xml override 7.1.0.

## 7.3.7 - 2026-11-07

- Mono-version fleet alignment to 7.3.7; internal dependencies refreshed; xml override 7.1.0.

## 7.3.6 - 2026-11-02

- Mono-version fleet alignment to 7.3.6; internal dependencies refreshed; xml override 7.1.0.

## 7.3.2 - 2026-10-31

Mono-version fleet alignment to 7.3.2: outbound send port lands in zuraffa_intents (shareText/shareFiles behind ShareIntentService); the whole family ships at one version.

## 7.3.0 - 2026-10-28

- Mono-version fleet alignment: the whole zuraffa family ships at 7.3.0 together with the core.
- `zuraffa` dependency constraints unified to ^7.3.0; cross-family constraints move with the release.
- Fleet-wide `dependency_overrides: xml: 7.1.0`; README install guides refreshed to 7.3.0.

## 7.2.0 - 2026-10-28

- Mono-version fleet alignment: the whole zuraffa family now ships at the same version as the core.
- `zuraffa` dependency constraint unified to ^7.2.0 across the fleet.
- zuraffa_storage now wraps the maintained `zuraffa_minio` fork instead of the abandoned `minio` package (xml 7 compatible).
- Fleet-wide `dependency_overrides: xml: 7.1.0` policy; README install guides refreshed to the release version.

# Changelog

## Unreleased

### Fixed

- A purchase now resolves on the terminal transaction of *its own* request.
  The store accepts the request first, the wait starts from the sequence the
  store had reached by then, and a restored or a deferred transaction does
  not settle it — so a purchase never resolves on a transaction the store
  replayed from an earlier session.
- A purchase that asks to replace a subscription is either replaced by the
  store or refused with `plan_change_unsupported` or `plan_change_unknown`.
  It is never bought as a second purchase, which would leave the user with
  both entitlements and charge them twice.
- A purchase that never settles fails with the typed `timeout` failure
  instead of an unreachable-store failure: the sheet was opened and the store
  never answered, which is a different condition with a different retry
  decision.
- The `PurchaseException` codes are one condition each. `store_error` is the
  store answering with an error, `store_unavailable` is the store that
  cannot be reached at all, and the two no longer share a code with opposite
  recoverability.
- Finishing a purchase is idempotent: a transaction the store does not know,
  a deferred one and one the store no longer waits for are no-ops, and a
  transaction is never finished twice.
- The billing period of a product is read from the store itself — `P1M` for a
  monthly plan, `P1Y` for a yearly one — so the expiry of a purchase is the
  purchase date plus the real period instead of a fixed month.
- The purchase path makes two round trips to the store instead of three: the
  store reuses the product details the catalog query already resolved.
- The store looks the port up when it is used, not when it is resolved, so
  registering the platform adapter after the port no longer pins the app to
  an unwired port for the lifetime of the process.
- `StoreApi` grew a `dispose()` lifecycle hook, so a store that holds a
  subscription to the platform's stream can release it.

### Changed

- The shared core no longer depends on `in_app_purchase_storekit`. The
  store-specific knowledge — the billing period of a product, the
  plan-change purchase parameter, the native error taxonomy — reaches it
  through three seams the platform adapter supplies, so an Android consumer
  does not pull a StoreKit implementation it can never use.
- `IosPurchaseException`, `MacosPurchaseException` and
  `AndroidPurchaseException` are now `PurchaseException`s — the typed failure
  the domain speaks — instead of separate types.

## 0.1.1

### Added

- `ScriptedPurchasePort` — the scriptable double for the purchase port seam,
  the twin of `RecordingStoreApi` on the store seam. A consumer can now drive
  the purchase domain, including its failure paths, without a device and
  without a platform adapter.

### Notes

- `PurchaseSubscriptionStore` now speaks the port's own error vocabulary: a
  `PurchaseException` raised by the purchase port leaves the adapter as a
  `SubscriptionException` carrying the same machine code and message. A
  consumer that catches `on SubscriptionException` — as
  `zuraffa_subscriptions` documents the port — now catches the failure too.
  Any other error propagates unchanged, and an unrecognised purchase-domain
  code surfaces as `store_unavailable`.

## 0.1.0

### Added

- The federated `zuraffa_purchase` family: the app-facing package, the shared
  `zuraffa_purchase_platform` store core, and the Android, iOS and macOS
  adapters.
- The purchase domain: `PurchasePort`, `PurchaseService`, `PurchaseIntent`,
  `CatalogProduct`, `PurchaseOutcome`, `PurchaseStatus` and the typed
  `PurchaseException` taxonomy.
- The store seam: `StoreApi`, `StoreApiPurchasePort` and `RecordingStoreApi`,
  the scriptable double the package ships for apps that drive the store in
  tests.
- `PurchaseSubscriptionStore` implements the `SubscriptionStorePort` of
  `zuraffa_subscriptions`, so a consuming app hands a real store straight to
  `SubscriptionService` instead of writing its own adapter.
- `registerPurchaseDependencies` wires the port, the service and the
  subscription store as lazy singletons. Registration order does not matter,
  and an unwired store surfaces the typed `PurchaseNotWired` failure.
- The `in_app_purchase`-backed adapters for Android (Play Billing), iOS
  (StoreKit) and macOS (StoreKit), each with its own exception classifier for
  the native failure codes.

### Notes

- The adapters pin `in_app_purchase_storekit: ^0.4.15`, past 0.4.13, so a
  consuming app's iOS and macOS builds carry none of the StoreKit 1
  deprecation warnings.
- A purchase resolves on the terminal transaction for the requested product, a
  restore settles after a quiet window, and a purchase that never settles
  fails with a typed, named timeout instead of hanging.
