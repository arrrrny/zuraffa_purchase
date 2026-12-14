# zuraffa_purchase_android

The Android adapter of the `zuraffa_purchase` family: Play Billing, reached
through `package:in_app_purchase` (`in_app_purchase_android`).

Part of the [zuraffa_purchase](https://github.com/arrrrny/zuraffa_purchase) federated monorepo, built on the
[Zuraffa](https://pub.dev/packages/zuraffa) framework.

## Use

Compose the Android store into the purchase family's module — one call, no
service locator:

```dart
import 'package:zuraffa_core/zuraffa_core.dart' show ZfaContext;
import 'package:zuraffa_purchase_android/zuraffa_purchase_android.dart';

final purchase = createAndroidPurchaseModule();

// The app's bootstrap drives the module's start and stop. Driven by hand:
await purchase.start(ZfaContext.root());
```

Afterwards the app reads `purchase.service` (the app-facing purchase
facade) and `purchase.subscriptionStore` (what `zuraffa_subscriptions`
consumes) off the module. The adapter accepts a `store:` of the app's own
and tunes the platform store through `purchaseTimeout`,
`restoreQuietPeriod`, `restoreTimeout` and `restoreAccountId`. Native
failures are classified into a typed taxonomy (`AndroidPurchaseException`)
with a `recoverable` flag.

The adapter pins `in_app_purchase_android: ^0.5.5`, so the app's Android build
resolves the current Play Billing implementation.

## Develop

```bash
flutter pub get
flutter test
```
