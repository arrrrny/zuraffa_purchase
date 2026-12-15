# zuraffa_purchase example

In-app purchase usage for the Zuraffa ecosystem: compose the purchase module
over a store, then query products, launch a purchase, and restore what the
user already owns.

## Buy a product

```dart
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

Future<void> buy() async {
  final module = PurchaseModule(store: RecordingStoreApi());
  final service = module.service;

  final products = await service.products(['premium']);
  if (products.isEmpty) return;
  final purchase = await service.purchase(
    PurchaseIntent(productId: products.first.id),
  );
  print('purchased: ${purchase.productId}');
}
```

## Restore purchases

```dart
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

Future<void> restore() async {
  final module = PurchaseModule(store: RecordingStoreApi());
  final restored = await module.service.restore();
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
