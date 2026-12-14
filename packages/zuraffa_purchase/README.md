# zuraffa_purchase

Typed in-app purchases for the Zuraffa ecosystem: a pure-Dart purchase port
behind a service, with federated adapters that talk to StoreKit and Play
Billing through `package:in_app_purchase`.

Part of the [zuraffa_purchase](https://github.com/arrrrny/zuraffa_purchase) federated monorepo, built on the
[Zuraffa](https://pub.dev/packages/zuraffa) framework.

## Use

Build the family's module with the adapter of the running platform
(`zuraffa_purchase_{macos,ios,android}`). The adapter composes its store into
a `PurchaseModule`, a Zuraffa v8 composition unit. There is no service
locator: the app keeps the module and reads its services as getters.

```dart
import 'package:zuraffa_core/zuraffa_core.dart' show ZfaContext;
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase_macos/zuraffa_purchase_macos.dart';

final purchase = createMacosPurchaseModule();

// The app's bootstrap drives the module's start and stop. Driven by hand:
await purchase.start(ZfaContext.root());

final service = purchase.service;

final products = await service.products(['pro.monthly']);
final outcome = await service.purchase(
  const PurchaseIntent(productId: 'pro.monthly'),
);
if (outcome.pendingFinish) {
  await service.finish(outcome.transactionId);
}
```

An app that drives the store itself hands it to the module with
`PurchaseModule(store: myStore)`, or replaces the port outright with
`PurchaseModule(port: myPort)`.

Without a wired store every call surfaces the typed `PurchaseNotWired`
failure — a host that never built the module with an adapter sees it at the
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
final purchase = PurchaseModule(
  store: RecordingStoreApi(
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
  ),
);
```

A store that holds a subscription to the platform's stream releases it
through `dispose()` — the hook on the `StoreApi` contract.

### Handing the store to `zuraffa_subscriptions`

`PurchaseStoreAdapter` implements the `SubscriptionStorePort` of
[`zuraffa_subscriptions`](https://pub.dev/packages/zuraffa_subscriptions), so
an app derives entitlements from real store transactions without writing its
own adapter. The module exposes it as `purchase.subscriptionStore`:

```dart
import 'package:zuraffa_purchase_macos/zuraffa_purchase_macos.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart';

final purchase = createMacosPurchaseModule();
final subscriptions = SubscriptionsModule(
  store: purchase.subscriptionStore,
);
```

`PurchaseSubscriptionStore`, the v7 adapter over the raw port API, is kept
only as the migration record.

### Entitlements

On top of the purchase flow the package models entitlement state:

- `EntitlementDocument` is the normalized, receipt-free entitlement state. It
  changes through typed `EntitlementPatch`es (`GrantEntitlement`,
  `RevokeEntitlement`, `ExpireEntitlement`, `RestoreEntitlements`).
- `EntitlementProjection` is the `ZfaStore`-backed projection of that
  document; an `EntitlementLeafHandle` wakes only the leaf it is subscribed
  to.
- `PurchaseJournal` and `PurchaseLedger` apply store purchases to the
  document once per transaction id, across restarts, through a
  `PurchaseJournalStorage` (`FilePurchaseJournalStorage`,
  `InMemoryPurchaseJournalStorage`).
- `MockPurchaseStore` is the deterministic store double for pending, success,
  restore, cancellation, expiration and failure scenarios.
- `UiEntitlementLeaf`, `UiScreenDocument` and `TelemetryEvent` are the
  receipt-free projections a UI and telemetry consume.

## Develop

```bash
dart pub get
dart test
```
