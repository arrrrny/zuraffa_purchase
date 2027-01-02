# zuraffa_purchase_platform_interface

The kernel-only platform contract of the `zuraffa_purchase` family: the
`StoreApi` contract, the `StoreClient` transport seam, and the
`ZuraffaPurchasePlatform` port with its `zuraffaPurchasePlatformRegistry`
registry every OS adapter registers through. It depends on `zuraffa_core` only —
no Flutter and no `in_app_purchase`. The `in_app_purchase`-backed client, the
event queue and the `StoreApi` flow live in `packages/zuraffa_purchase`.

Part of the [zuraffa_purchase](https://github.com/arrrrny/zuraffa_purchase) federated monorepo, built on the
[Zuraffa](https://pub.dev/packages/zuraffa) framework.

## Use

Most apps never import this package directly — they import the adapter for
their platform (`zuraffa_purchase_macos`, `zuraffa_purchase_ios`,
`zuraffa_purchase_android`) and let it compose the store into the family's
`PurchaseModule`.

Reach for it directly when you drive the store yourself:

```dart
import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

// The barrel exports the kernel contract only — no in_app_purchase types:
//   StoreApi, StoreProduct, StoreTransaction, StorePurchaseRequest,
//   StoreTransactionStatus, StoreClient, ZuraffaPurchasePlatform,
//   zuraffaPurchasePlatformRegistry.

// Read the platform implementation the active OS adapter registered:
final ZuraffaPurchasePlatform platform = zuraffaPurchasePlatformRegistry.port;
final StoreApi store = platform.createStore();
```

`ZuraffaPurchasePlatform` is the port every OS adapter registers through, and
`zuraffaPurchasePlatformRegistry` (a `ZfaPlatformPortRegistry` from
`zuraffa_core`) resolves it — lazily on first read, resettable in tests with
`resetForTesting()`.

The `in_app_purchase`-backed client and the `StoreApi` flow —
`InAppPurchaseStoreApi`, with its purchase-timeout and quiet-window semantics —
live in `packages/zuraffa_purchase`: an app composes it through
`PurchaseModule(store: ...)` or an adapter's `createIosPurchaseModule()`,
`createMacosPurchaseModule()` or `createAndroidPurchaseModule()`, which register
`ZuraffaPurchasePlatform` through their `registerWith()`.

## Develop

```bash
flutter pub get
flutter test
```
