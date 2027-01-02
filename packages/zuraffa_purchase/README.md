# zuraffa_purchase

Typed in-app purchases for the Zuraffa ecosystem: a platform-neutral purchase port
behind a service, with federated adapters that talk to StoreKit and Play
Billing through `package:in_app_purchase`.

Part of the [zuraffa_purchase](https://github.com/arrrrny/zuraffa_purchase) federated monorepo, built on the
[Zuraffa](https://pub.dev/packages/zuraffa) framework.

## Use

Compose the purchase family into a module over a store, then read the
app-facing service off it:

```dart
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

Future<void> main() async {
  final module = PurchaseModule(store: RecordingStoreApi());
  final service = module.service;
  final context = ZfaContext.root();

  final products = await service.products(['pro.monthly'], context);
  if (products.isEmpty) return;
  final outcome = await service.purchase(
    PurchaseIntent(productId: products.first.id),
    context,
  );
  if (outcome.pendingFinish) {
    await service.finish(outcome.transactionId, context);
  }
}
```

`RecordingStoreApi` is the scriptable store double described below. On a
device, the platform adapter builds the same module over the real store:
`createMacosPurchaseModule()`, `createIosPurchaseModule()` or
`createAndroidPurchaseModule()`.

Without a store composed into the module every call surfaces the typed
`PurchaseNotWired` failure — a missing or mismatched store shows up at the
first purchase, never as a silent no-op.

Failures are typed: `PurchaseException` carries a stable machine `code`
(`cancelled`, `product_unavailable`, `store_unavailable`, `store_error`,
`timeout`, `pending`, `plan_change_unsupported`, `plan_change_unknown`) and a
`recoverable` flag. Every condition has its own code, so a caller that
branches on the code can always tell them apart.

### Driving the store in a test

`RecordingStoreApi` is a supported part of the API, not an implementation
detail: it is the scriptable store double an app uses to drive the store
without a device and without a platform adapter. Every call is recorded and
the outcome is scripted by the caller.

```dart
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

RecordingStoreApi scriptedStore() => RecordingStoreApi(
  catalog: const [
    StoreProduct(
      id: 'pro.monthly',
      title: 'Pro monthly',
      description: 'monthly plan',
      priceMicros: 4990000,
      currency: 'USD',
    ),
  ],
  onPurchase: (request) async => StoreTransaction(
    transactionId: 'tx-1',
    productId: request.productId,
    status: StoreTransactionStatus.purchased,
    purchasedAt: 1700000000000,
  ),
);
```

A store that holds a subscription to the platform's stream releases it
through `dispose()` — the hook on the `StoreApi` contract.

### Handing the store to `zuraffa_subscriptions`

`PurchaseStoreAdapter` implements the `SubscriptionStorePort` of
[`zuraffa_subscriptions`](https://pub.dev/packages/zuraffa_subscriptions), so
an app derives entitlements from real store transactions without writing its
own adapter. The module exposes it as `subscriptionStore`:

```dart
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart';

SubscriptionsModule wireSubscriptions() {
  final purchase = PurchaseModule(store: RecordingStoreApi());
  return SubscriptionsModule(store: purchase.subscriptionStore);
}
```

The v7 `PurchaseSubscriptionStore` is kept only as the migration record; it
no longer implements `SubscriptionStorePort`.

## Develop

```bash
dart pub get
dart test
```
