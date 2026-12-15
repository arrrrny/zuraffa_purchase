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

```bash
# iOS simulator
flutter run -d <simulator> --dart-define=EXAMPLE_MODE=verify

# the relaunch half, against the unfinished transaction the first run left
flutter run -d <simulator> --dart-define=EXAMPLE_MODE=relaunch

# macOS (StoreKitTest ships with the Xcode macOS platform)
flutter run -d macos --dart-define=EXAMPLE_MODE=verify
```

Each run prints `CHECK <name>: PASS|FAIL|SKIP` lines and a
`VERIFY SUMMARY`. The `.storekit` catalog is
`assets/Products.storekit` (product `dev.zuzu.purchase.example.pro.monthly`).
