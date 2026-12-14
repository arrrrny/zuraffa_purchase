import 'package:test/test.dart';
import 'package:zuraffa/zuraffa.dart' show ZfaContext;
import 'package:zuraffa_core/zuraffa_core.dart'
    show CancellationToken, CancelledFailure, ZfaBootstrapBuilder;
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show PurchaseRequest;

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

  test('names itself and the module it depends on', () {
    final module = PurchaseModule(store: RecordingStoreApi());

    expect(module.id, 'zuraffa_purchase');
    expect(module.dependsOn, {'zuraffa_subscriptions'});
  });

  test('registers its failure classifier', () {
    final module = PurchaseModule(store: RecordingStoreApi());
    final builder = ZfaBootstrapBuilder();

    module.configure(builder);
    final classifier = builder.failureClassifiers.single;

    expect(
      classifier(PurchaseException.cancelled(), StackTrace.empty),
      isA<CancelledFailure>(),
    );
    expect(classifier(StateError('other'), StackTrace.empty), isNull);
  });

  test('an aborted context fails the start', () async {
    final module = PurchaseModule(store: RecordingStoreApi());
    final cancellation = CancellationToken()..cancel();

    final started = await module.start(
      ZfaContext.root(cancellation: cancellation),
    );

    expect(started.isErr, isTrue);
  });

  test('the subscription adapter falls back to one monthly cycle', () async {
    final module = PurchaseModule(
      port: ScriptedPurchasePort(
        outcome: const PurchaseOutcome(
          transactionId: 'tx-1',
          productId: 'pro.monthly',
          status: PurchaseStatus.purchased,
          purchasedAt: 1000,
        ),
      ),
    );

    final result = await module.subscriptionStore.purchase(
      const PurchaseRequest(productId: 'pro.monthly'),
      ZfaContext.root(),
    );

    expect(
      result.valueOrNull!.expiresAt,
      1000 + const Duration(days: 31).inMilliseconds,
    );
  });

  group('UnwiredPurchasePort', () {
    const port = UnwiredPurchasePort();

    test('every call is the typed failure', () async {
      await expectLater(
        port.products(const ['pro.monthly']),
        throwsA(isA<PurchaseNotWired>()),
      );
      await expectLater(
        port.purchase(const PurchaseIntent(productId: 'pro.monthly')),
        throwsA(isA<PurchaseNotWired>()),
      );
      await expectLater(port.restore(), throwsA(isA<PurchaseNotWired>()));
      await expectLater(port.finish('tx-1'), throwsA(isA<PurchaseNotWired>()));
    });
  });

  group('PurchaseNotWired', () {
    test('names the registration call that fixes it', () {
      expect(
        const PurchaseNotWired().toString(),
        'PurchaseNotWired: no store was registered — call the platform '
        "adapter's register*PurchaseDependencies before using the port.",
      );
    });
  });
}
