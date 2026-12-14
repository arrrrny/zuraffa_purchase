# zuraffa_purchase

In-app purchases for Zuraffa/Flutter — query products, launch the native
purchase flow, and restore purchases across the App Store and Play Billing.

## Buy a product

```dart
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase_ios/zuraffa_purchase_ios.dart';

Future<void> buy() async {
  final purchase = createIosPurchaseModule();
  final products = await purchase.service.products(['premium']);
  if (products.isEmpty) return;
  final outcome = await purchase.service.purchase(
    const PurchaseIntent(productId: 'premium'),
  );
  if (outcome.pendingFinish) {
    await purchase.service.finish(outcome.transactionId);
  }
}
```

## Restore purchases

```dart
final purchase = createIosPurchaseModule();
final restored = await purchase.service.restore();
```
