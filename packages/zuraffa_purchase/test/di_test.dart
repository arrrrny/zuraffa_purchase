import 'package:test/test.dart';
import 'package:zuraffa/zuraffa.dart' show ZfaContext;
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

void main() {
  group('PurchaseModule', () {
    test('exposes the family over the store it is handed', () async {
      final store = RecordingStoreApi(
        catalog: const [
          StoreProduct(
            id: 'pro.monthly',
            title: 'Pro monthly',
            description: 'monthly plan',
            priceMicros: 4990000,
            currency: 'USD',
          ),
        ],
      );

      final module = PurchaseModule(store: store);

      expect(module.port, isA<StoreApiPurchasePort>());
      expect(module.service, isA<PurchaseService>());
      expect(module.subscriptionStore, isA<PurchaseStoreAdapter>());
      final products = await module.port.products(const ['pro.monthly']);
      expect(products.single.id, 'pro.monthly');
    });

    test('the v8 store adapter speaks the subscription contract', () async {
      final module = PurchaseModule(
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
        ),
      );

      final result = await module.subscriptionStore.fetchProducts(const [
        'pro.monthly',
      ], ZfaContext.root());

      expect(result.isOk, isTrue);
      expect(result.valueOrNull!.single.id, 'pro.monthly');
    });

    test('no store is a typed failure, not a hang', () async {
      final module = PurchaseModule();

      await expectLater(
        module.port.products(const ['pro.monthly']),
        throwsA(isA<PurchaseNotWired>()),
        reason: 'an unwired port fails loudly instead of hanging',
      );
    });

    test('an injected port wins over the store', () {
      final port = StoreApiPurchasePort(store: RecordingStoreApi());

      final module = PurchaseModule(store: RecordingStoreApi(), port: port);

      expect(identical(module.port, port), isTrue);
    });

    test('the module starts and stops idempotently', () async {
      final module = PurchaseModule(store: RecordingStoreApi());

      final started = await module.start(ZfaContext.root());
      expect(started.isOk, isTrue);
      await module.stop();
      await module.stop();
    });
  });

  group('PurchaseNotWired', () {
    test('names the composition call that fixes it', () {
      expect(
        const PurchaseNotWired().toString(),
        'PurchaseNotWired: no store was wired — build the module with a '
        'platform adapter (createAndroidPurchaseModule, '
        'createIosPurchaseModule, createMacosPurchaseModule) or hand a store '
        'to PurchaseModule before using the port.',
      );
    });
  });
}
