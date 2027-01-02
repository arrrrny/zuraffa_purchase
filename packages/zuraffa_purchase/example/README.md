# zuraffa_purchase example

In-app purchase usage and offline verification for the `zuraffa_purchase` family: compose `PurchaseModule` over a store or port, query products, launch purchases, restore entitlements, persist journals, project UI/telemetry safely, and adapt to `zuraffa_subscriptions`.

## Offline Verification (Headless)

All `REQ-01..REQ-07` checks run completely offline and deterministically via fakes and temp directories:

```bash
cd packages/zuraffa_purchase/example
flutter analyze --fatal-infos
flutter test --concurrency=2 test/purchase_flow_test.dart test/example_verification_test.dart
```

(Resolved via the root workspace `pubspec.yaml`; run `flutter pub get` from the repository root first if needed.)

### Sibling Package Examples

- `packages/zuraffa_purchase_platform_interface/example` (`REQ-08`): `dart run bin/zuraffa_purchase_platform_interface_example.dart`
- `packages/zuraffa_purchase_android/example` (`REQ-09`): `flutter test --concurrency=2 test/example_verification_test.dart`
- `packages/zuraffa_purchase_ios/example` (`REQ-10` iOS): `flutter test --concurrency=2 test/example_verification_test.dart`
- `packages/zuraffa_purchase_macos/example` (`REQ-10` macOS): `flutter test --concurrency=2 test/example_verification_test.dart`

## Feature × Public Surface × Assertion Table

| Req | Feature Area | Public Surface | Assertions |
| --- | ------------ | -------------- | ---------- |
| `REQ-01` | Purchase flow & `PurchaseModule` | `CatalogProduct`, `PurchaseException`, `PurchaseIntent`, `PurchaseModule`, `PurchaseOutcome`, `PurchasePort`, `PurchaseService`, `PurchaseStatus` | Catalog/buy/finish/restore via `PurchaseFlow` & `PurchaseModule(store:/port:)`, all `PurchaseStatus` & `PurchaseException` factories, unwired `PurchaseModule()` yields `purchase_not_wired`, idempotent `stop()` |
| `REQ-02` | Entitlement document, patches & projection | `EntitlementField`, `EntitlementLeaf`, `EntitlementPatch`, `GrantEntitlement`, `RevokeEntitlement`, `ExpireEntitlement`, `RestoreEntitlements`, `EntitlementEntry`, `EntitlementDocument`, `EntitlementDocumentDomain`, `emptyEntitlementDocument`, `EntitlementLeafHandle`, `EntitlementProjection` | Unknown product expire/revoke safe no-op, nullable `expiresAt` clearing via `copyWith`, grant/expire/restore/revoke transitions, wire round-trip, reactive `watch` notifications |
| `REQ-03` | Legacy purchase migration | `LegacyPurchaseResult`, `LegacyPurchaseResultDomain` | All 5 legacy statuses + missing receipt, wire round-trip, no receipt leaked into entitlement doc, malformed wire returns `BoundaryErr` |
| `REQ-04` | Mock, scripted, recording & unwired doubles | `MockPurchaseScenario`, `MockPurchaseStore`, `UnwiredPurchasePort`, `PurchaseNotWired`, `RecordingStoreApi`, `ScriptedPurchasePort` | Every `MockPurchaseScenario`, `.script(...)`, recording call capture, `ScriptedPurchasePort` success/failure/escape, `UnwiredPurchasePort` fails with `purchase_not_wired` |
| `REQ-05` | Journal, ledger, storage & snapshot | `PurchaseJournalStorage`, `InMemoryPurchaseJournalStorage`, `FilePurchaseJournalStorage`, `PurchaseJournal`, `PurchaseLedger`, `PurchaseJournalSnapshot` | Temp-dir persistence & fresh-instance replay, strict wire round-trip, idempotent duplicate tx IDs, corrupt JSON returns `BoundaryErr` and `open` throws `StateError` |
| `REQ-06` | UI projection, telemetry & PII safety | `PurchaseUiEntitlementLeaf`, `PurchaseUiScreenDocument`, `PurchaseTelemetryEvent`, `PurchaseTelemetryProjection`, `PurchaseTelemetrySafety`, `PurchaseUiScreenSafety`, `assertNoSensitiveFields` | Safe wire round-trip via `toSafeWire()`, `assertNoSensitiveFields` passes safe maps and throws `ArgumentError` on top-level/nested/list sensitive keys |
| `REQ-07` | Store adapter, legacy bridge, IAP client, helpers & event queue | `PurchaseStoreAdapter`, `PurchaseSubscriptionStore`, `StoreApiPurchasePort`, `InAppPurchaseStoreClient`, `InAppPurchaseStoreApi`, `StorePeriodResolver`, `StorePurchaseParamBuilder`, `StoreErrorFactory`, `storePeriodDuration`, `StoreEvent`, `PendingStoreEvent`, `StoreEventQueue` | `storePeriodDuration`, fake `InAppPurchasePlatform` (`TargetPlatform.fuchsia`) client/api lifecycle, error factory & `StoreKitError` cancellation mapping, `StoreEventQueue` seq/filtering/cancel, v8 & legacy bridges |

## Known Gaps & Workarounds

| Issue | Summary | Workaround |
| ----- | ------- | ---------- |
| [arrrrny/zuraffa_purchase#72](https://github.com/arrrrny/zuraffa_purchase/issues/72) | `PurchaseStoreAdapter.now` and `PurchaseSubscriptionStore.now` are documented as fallback clock but never read | `WORKAROUND(unused-now-clock)` in `test/example_verification_test.dart`; see `.workarounds/unused-now-clock/workaround.md` |
| [arrrrny/zuraffa_purchase#73](https://github.com/arrrrny/zuraffa_purchase/issues/73) | Pre-existing `unnecessary_import` in `packages/zuraffa_purchase/test/v8/purchase_journal_test.dart` against `zuraffa_core 8.0.0-dev.68` breaks root `dart analyze --fatal-infos` | Not modified here (package `test/` is out of scope for example build) |

## Buy a product

```dart
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

Future<void> buy() async {
  final module = PurchaseModule(store: RecordingStoreApi());
  final service = module.service;
  final context = ZfaContext.root();

  final products = await service.products(['premium'], context);
  if (products.isEmpty) return;
  final purchase = await service.purchase(
    PurchaseIntent(productId: products.first.id),
    context,
  );
  print('purchased: ${purchase.productId}');
}
```

## Restore purchases

```dart
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

Future<void> restore() async {
  final module = PurchaseModule(store: RecordingStoreApi());
  final context = ZfaContext.root();
  final restored = await module.service.restore(context);
  print('restored: ${restored.length}');
}
```

## The runnable app

This directory is also a runnable Flutter app that composes the v8
composition root of the host platform:

- iOS: `createIosPurchaseModule()`
- macOS: `createMacosPurchaseModule()`
- Android: `createAndroidPurchaseModule()`

Its flow is the one a real app drives: load the catalog, launch a purchase,
finish the transaction when the store says the user owns it, restore what the
account already owns. Buttons on the home screen run each step; the log shows
the `PurchaseOutcome` / `PurchaseException` the family reported.

### Hardware verification (arrrrny/zuraffa_purchase#25)

On iOS and macOS the app carries a small native harness over Apple's
`SKTestSession` (StoreKit Testing), so purchases, Ask to Buy approvals,
restores, finishes and relaunch replays run against the real StoreKit stack
without a store account.

The harness only becomes available under its XCTest host, so the verification
runs through `xcodebuild test`; a plain `flutter run` starts the app with the
harness disabled and records no `CHECK` lines (its buttons still drive the
purchase flow by hand).

```bash
# iOS simulator
xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,name=<simulator>' \
  -only-testing:RunnerTests/StoreKitVerificationTests/testStoreKitVerification

# macOS (StoreKitTest ships with the Xcode macOS platform)
xcodebuild test -workspace macos/Runner.xcworkspace -scheme Runner \
  -destination 'platform=macOS' \
  -only-testing:RunnerTests/StoreKitVerificationTests/testStoreKitVerification
```

The relaunch half runs against the unfinished transaction the first run left
behind. The XCTest host picks the phase from:

- macOS: `echo relaunch > "$TMPDIR/phase.txt"` before the run (the `PHASE`
  environment variable is the fallback);
- iOS: the `PHASE` environment variable set in the Runner scheme's Test action
  (Product → Scheme → Edit Scheme → Test → Arguments → Environment Variables).

Each run prints `CHECK <name>: PASS|FAIL|SKIP` lines and a
`VERIFY SUMMARY`. The `.storekit` catalog is
`assets/Products.storekit` (product `dev.zuzu.purchase.example.pro.monthly`).
