Get from zero to your first purchase in under five minutes. This page walks through installing the federated packages, registering the platform adapter, wiring dependencies, and completing a purchase with proper transaction finishing.

## Prerequisites
Before you begin, ensure your development environment meets these requirements:

| Requirement | Version | Purpose |
|-------------|---------|---------|
| Dart SDK | ^3.11.0 | Core language and runtime |
| Flutter | Compatible with Dart 3.11+ | UI framework (if building a Flutter app) |
| Platform | macOS, iOS, or Android | One of the supported target platforms |

The purchase system uses a federated architecture: you install the app-facing package plus one platform adapter that matches your deployment target. The dependency graph flows in one direction—adapters depend on the shared platform core, which the app-facing package sits above—so there are no circular dependencies.

Sources: [pubspec.yaml](packages/zuraffa_purchase/pubspec.yaml#L9-L11), [README.md](README.md#L14-L38)

## Install the Packages
Add the app-facing package and your platform adapter to your `pubspec.yaml`. Choose the adapter that matches your target platform:

```yaml
dependencies:
  zuraffa_purchase: ^7.6.1
  zuraffa_purchase_macos: ^7.6.1  # for macOS
  # OR
  zuraffa_purchase_ios: ^7.6.1    # for iOS
  # OR
  zuraffa_purchase_android: ^7.6.1  # for Android
```

Run `dart pub get` or `flutter pub get` to fetch the dependencies.

The table below shows which adapter to use for each platform:

| Platform | Adapter Package | Store Backend |
|----------|----------------|---------------|
| macOS | `zuraffa_purchase_macos` | StoreKit via `in_app_purchase_storekit` |
| iOS | `zuraffa_purchase_ios` | StoreKit via `in_app_purchase_storekit` |
| Android | `zuraffa_purchase_android` | Play Billing via `in_app_purchase_android` |

Sources: [README.md](README.md#L25-L31), [pubspec.yaml](packages/zuraffa_purchase/pubspec.yaml#L12-L20)

## Register Dependencies
The purchase system uses dependency injection through `get_it`. Registration happens in two phases: first the platform adapter puts the store on the locator, then the purchase family wires over it.

```dart
import 'package:zuraffa/zuraffa.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase_macos/zuraffa_purchase_macos.dart';

void main() {
  // Step 1: Register the platform store (macOS shown; use iOS/Android as needed)
  registerMacosPurchaseDependencies(getIt);
  
  // Step 2: Wire the purchase service over the store
  registerPurchaseDependencies(getIt);
  
  // Your app starts here
  runApp(MyApp());
}
```

The registration order is flexible—the purchase port resolves the store lazily when first used, not when registered. This means a mis-registered adapter surfaces immediately at the first purchase call as a typed `PurchaseNotWired` failure, never as a silent no-op.

The platform registration functions accept optional timeout and restore configuration parameters:

| Parameter | Default | Purpose |
|-----------|---------|---------|
| `purchaseTimeout` | 2 minutes | Maximum time to wait for a purchase to complete |
| `restoreQuietPeriod` | 2 seconds | Quiet window after restore starts before considering it settled |
| `restoreTimeout` | 1 minute | Maximum time for a restore operation |
| `restoreAccountId` | null | Optional account identifier for restore filtering |

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L39-L82), [register.dart](packages/zuraffa_purchase_macos/lib/src/register.dart#L6-L32), [README.md](packages/zuraffa_purchase/README.md#L10-L35)

## Make Your First Purchase
Once dependencies are registered, resolve the `PurchaseService` from the locator and use it to query products and launch purchases.

```dart
final service = getIt<PurchaseService>();

// Query available products
final products = await service.products(['pro.monthly']);
print('Available: ${products.map((p) => p.title).join(', ')}');

// Launch a purchase
final outcome = await service.purchase(
  const PurchaseIntent(productId: 'pro.monthly'),
);

// Check the result
if (outcome.status == PurchaseStatus.purchased) {
  print('Purchased: ${outcome.productId}');
  
  // Finish the transaction to acknowledge it on the store
  if (outcome.pendingFinish) {
    await service.finish(outcome.transactionId);
  }
}
```

The `PurchaseOutcome` tells you whether the purchase completed, was cancelled, failed, or is pending. Always call `finish` when `pendingFinish` is true—this acknowledges the transaction on the store and prevents duplicate deliveries.

Sources: [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L1-L35), [purchase_outcome.dart](packages/zuraffa_purchase/lib/src/purchase_outcome.dart#L1-L64), [purchase_intent.dart](packages/zuraffa_purchase/lib/src/purchase_intent.dart#L1-L19)

## Handle Typed Failures
Every purchase operation can raise a `PurchaseException` with a stable machine-readable code. The exception carries a `recoverable` flag so your app knows whether to retry.

```dart
try {
  final outcome = await service.purchase(
    const PurchaseIntent(productId: 'pro.monthly'),
  );
  // Handle success
} on PurchaseException catch (e) {
  switch (e.code) {
    case 'cancelled':
      // User dismissed the purchase sheet
      break;
    case 'product_unavailable':
      // Product not configured in the store
      break;
    case 'store_unavailable':
      // Store cannot be reached at all
      break;
    case 'store_error':
      // Store answered with an error (may be recoverable)
      break;
    case 'timeout':
      // Store did not settle in time
      break;
    case 'pending':
      // Purchase is deferred (parental approval, payment retry)
      break;
    default:
      // Handle plan change errors or unknown codes
  }
  
  if (e.recoverable) {
    // Show retry option to user
  }
}
```

The complete error taxonomy includes these codes:

| Code | Meaning | Recoverable |
|------|---------|-------------|
| `cancelled` | User dismissed the sheet | yes |
| `product_unavailable` | Store does not offer the product | no |
| `store_unavailable` | Store cannot be reached | no |
| `store_error` | Store answered with an error | yes (default) |
| `timeout` | Store did not settle in time | yes |
| `pending` | Purchase is deferred | yes |
| `plan_change_unsupported` | Store cannot replace subscription | no |
| `plan_change_unknown` | Subscription being replaced is unknown | yes |

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L1-L127), [purchase_status.dart](packages/zuraffa_purchase/lib/src/purchase_status.dart#L1-L21)

## Test Without a Device
The `RecordingStoreApi` is a supported test double that lets you drive the purchase flow without a physical device or platform adapter. It records every call and scripts outcomes through callbacks.

```dart
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

final store = RecordingStoreApi(
  catalog: [
    StoreProduct(
      id: 'pro.monthly',
      title: 'Pro Monthly',
      description: 'Monthly subscription',
      priceMicros: 4990000,  // $4.99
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

registerPurchaseDependencies(getIt, store: store);

final service = getIt<PurchaseService>();
final products = await service.products(['pro.monthly']);
// Test proceeds normally
```

Call `store.dispose()` when done to release resources.

Sources: [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L1-L101), [README.md](packages/zuraffa_purchase/README.md#L43-L72)

## Project Structure at a Glance
The federated monorepo organizes packages in a directed acyclic graph:

```mermaid
graph TD
    A[zuraffa_purchase<br/>App-facing domain] --> B[zuraffa_purchase_platform<br/>Shared store core]
    B --> C[zuraffa_purchase_macos<br/>macOS adapter]
    B --> D[zuraffa_purchase_ios<br/>iOS adapter]
    B --> E[zuraffa_purchase_android<br/>Android adapter]
    A -.depends on.-> F[zuraffa_subscriptions<br/>Subscription seam]
```

Your app imports `zuraffa_purchase` and exactly one platform adapter. The platform adapter registers a `StoreApi` implementation on the locator; the purchase package wires `PurchaseService` and `PurchaseSubscriptionStore` over it.

Sources: [README.md](README.md#L23-L38), [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L1-L40)

## Next Steps
Now that you have a working purchase flow, continue with these topics:

- **[Integrating with Zuraffa Subscriptions](3-integrating-with-zuraffa-subscriptions)** — Learn how `PurchaseSubscriptionStore` adapts purchases to the subscription entitlement system
- **[Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration)** — Deep dive into the DI seams and lazy store resolution
- **[Querying Products and Launching Purchases](5-querying-products-and-launching-purchases)** — Advanced purchase patterns including plan changes and proration
- **[Restoring and Finishing Transactions](6-restoring-and-finishing-transactions)** — Handle restore flows and the quiet-window settlement algorithm
- **[Running Tests and Mutation Verification](8-running-tests-and-mutation-verification)** — Execute the test suite and mutation gates for local development

For a complete reference on the domain model and error handling, see **[Purchase Domain Entities and Value Objects](13-purchase-domain-entities-and-value-objects)** and **[Typed Failure Taxonomy and Error Translation](14-typed-failure-taxonomy-and-error-translation)**.