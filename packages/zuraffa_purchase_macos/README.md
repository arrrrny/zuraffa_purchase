# zuraffa_purchase_macos

The macOS adapter of the `zuraffa_purchase` family: StoreKit, reached
through `package:in_app_purchase` (`in_app_purchase_storekit`).

Part of the [zuraffa_purchase](https://github.com/arrrrny/zuraffa_purchase) federated monorepo, built on the
[Zuraffa](https://pub.dev/packages/zuraffa) framework.

## Use

Compose the macOS store into the purchase family's module — one call, no
service locator:

```dart
import 'package:zuraffa_core/zuraffa_core.dart' show ZfaContext;
import 'package:zuraffa_purchase_macos/zuraffa_purchase_macos.dart';

final purchase = createMacosPurchaseModule();

// The app's bootstrap drives the module's start and stop. Driven by hand:
await purchase.start(ZfaContext.root());
```

Afterwards the app reads `purchase.service` (the app-facing purchase
facade) and `purchase.subscriptionStore` (what `zuraffa_subscriptions`
consumes) off the module. The adapter accepts a `store:` of the app's own
and tunes the platform store through `purchaseTimeout`,
`restoreQuietPeriod`, `restoreTimeout` and `restoreAccountId`. Native
failures are classified into a typed taxonomy (`MacosPurchaseException`) with
a `recoverable` flag.

The adapter pins `in_app_purchase_storekit: ^0.4.15` — past 0.4.13, so the
app's macOS build carries none of the StoreKit 1 deprecation warnings
(`SKPaymentTransaction`, `SKPayment`, `SKProduct`).

## Develop

```bash
flutter pub get
flutter test
```
