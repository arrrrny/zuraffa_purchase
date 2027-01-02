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

- Zuraffa v8 migration (arrrrny/zuraffa_purchase#11):
  `createMacosPurchaseModule` replaces the GetIt registration and composes
  the StoreKit store into the family's `PurchaseModule`.
- Contract tests cover the v8 store adapter's success, cancelled, failed,
  plan-change-unsupported and store-unavailable paths.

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

- The adapter hands the shared core the StoreKit-specific knowledge it cannot
  hold itself: `storekitPeriod` reads the billing period of a product, so a
  monthly plan reads `P1M` and a yearly one `P1Y`, and
  `storekitPurchaseParam` builds the purchase parameter. The shared core no
  longer depends on `in_app_purchase_storekit`.
- A purchase that asks to replace a subscription is refused with
  `plan_change_unsupported`. The App Store has no product-change path in
  `in_app_purchase_storekit`: buying the target plan as a second purchase
  would leave the user with both entitlements and charge them twice.
- `MacosPurchaseException` is now a `PurchaseException` — the typed failure
  the domain speaks — instead of a separate type, so a native StoreKit
  failure reaches the caller as a typed failure with its own code.

## 0.1.1

- No code change: released in lockstep with the `zuraffa_purchase` family so
  the in-family version constraints stay aligned across the five packages.

## 0.1.0

- Initial release of the macOS adapter: StoreKit, reached through
  `package:in_app_purchase` and `in_app_purchase_storekit`.
- `registerMacosPurchaseDependencies` registers the `StoreApi` on the locator;
  `registerPurchaseDependencies` then wires the purchase port, the service and
  the subscription store over it.
- `MacosPurchaseException` classifies the native failure codes and marks the
  recoverable ones.
- `in_app_purchase_storekit` is pinned to `^0.4.15`, past 0.4.13, so the app's
  macOS build carries none of the StoreKit 1 deprecation warnings.
