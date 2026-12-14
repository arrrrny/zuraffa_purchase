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
