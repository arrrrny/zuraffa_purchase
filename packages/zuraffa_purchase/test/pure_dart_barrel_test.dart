import 'package:test/test.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

/// Regression for issue #77.
///
/// The main barrel `package:zuraffa_purchase/zuraffa_purchase.dart` must be
/// importable by a pure-Dart VM consumer. This file imports ONLY the main
/// barrel and only pure-Dart symbols (the domain + [PurchaseModule] DI) — it
/// never touches the Flutter adapter. If the barrel ever re-exports the
/// Flutter/in_app_purchase adapter again, this file stops compiling on a pure
/// Dart VM with `Dart library 'dart:ui' is not available on this platform`.
void main() {
  group('pure-Dart barrel (issue #77)', () {
    test('constructs PurchaseModule from the barrel on a pure Dart VM', () {
      final module = PurchaseModule();
      expect(module, isA<PurchaseModule>());
      expect(module.id, 'zuraffa_purchase');
    });

    test('exposes the pure DI + facades from the barrel', () {
      final module = PurchaseModule();
      expect(module.service, isA<PurchaseService>());
      expect(module.subscriptionStore, isA<PurchaseStoreAdapter>());
    });

    test('pure domain value objects are reachable from the barrel', () {
      const product = CatalogProduct(
        id: 'pro.monthly',
        title: 'Pro monthly',
        description: 'monthly plan',
        priceMicros: 4990000,
        currency: 'USD',
        period: 'P1M',
      );
      expect(product.id, 'pro.monthly');
      expect(product.priceMicros, 4990000);
    });
  });
}
