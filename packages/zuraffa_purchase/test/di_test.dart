import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart'
    show CancellationToken, CancelledFailure, ZfaBootstrapBuilder, ZfaContext;
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show PurchaseRequest;

void main() {
  tearDown(zuraffaPurchasePlatformRegistry.resetForTesting);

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
      final products = await module.port.products(const [
        'pro.monthly',
      ], ZfaContext.root());
      expect(products.valueOrNull!.single.id, 'pro.monthly');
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

      final result = await module.port.products(const [
        'pro.monthly',
      ], ZfaContext.root());
      expect(
        result.errorOrNull?.code,
        'purchase_not_wired',
        reason: 'an unwired port answers a typed failure instead of hanging',
      );
    });

    test(
      'a default module resolves the registered platform store lazily',
      () async {
        final fake = _FakePlatform();
        zuraffaPurchasePlatformRegistry.register(fake);

        final module = PurchaseModule(
          restoreAccountId: 'acct-1',
          purchaseTimeout: const Duration(seconds: 9),
        );

        final result = await module.port.products(const [
          'pro.monthly',
        ], ZfaContext.root());

        expect(result.isOk, isTrue);
        expect(result.valueOrNull, isEmpty);
        expect(fake.calls, 1);
        expect(fake.lastPurchaseTimeout, const Duration(seconds: 9));
        expect(fake.lastRestoreAccountId, 'acct-1');

        await module.stop();
        expect(fake.store.disposed, 1);
      },
    );

    test(
      'a default module resolves a platform registered after construction',
      () async {
        final module = PurchaseModule();
        final fake = _FakePlatform();
        zuraffaPurchasePlatformRegistry.register(fake);

        final result = await module.port.products(const [
          'pro.monthly',
        ], ZfaContext.root());

        expect(result.isOk, isTrue);
        expect(fake.calls, 1);
      },
    );

    test('an injected port wins over the store', () {
      final port = StoreApiPurchasePort(store: RecordingStoreApi());

      final module = PurchaseModule(store: RecordingStoreApi(), port: port);

      expect(identical(module.port, port), isTrue);
    });

    test('stop disposes the store it owns', () async {
      final store = _DisposableStore();
      final module = PurchaseModule(store: store);

      await module.stop();

      expect(
        store.disposed,
        1,
        reason: 'the store owns the event queue; stop must release it',
      );
      await module.stop();
      expect(
        store.disposed,
        1,
        reason: 'a second stop must not release the store again',
      );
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
      final context = ZfaContext.root();
      for (final result in [
        await port.products(const ['pro.monthly'], context),
        await port.purchase(
          const PurchaseIntent(productId: 'pro.monthly'),
          context,
        ),
        await port.restore(context),
        await port.finish('tx-1', context),
      ]) {
        expect(result.errorOrNull?.code, 'purchase_not_wired');
      }
    });
  });

  group('PurchaseNotWired', () {
    test('points at PurchaseModule', () {
      expect(
        const PurchaseNotWired().toString(),
        'PurchaseNotWired: no store was registered — compose a PurchaseModule '
        'with a store before using the port.',
      );
    });
  });
}

/// A store that records its disposals.
final class _DisposableStore extends StoreApi {
  int disposed = 0;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> productIds) async =>
      const [];

  @override
  Future<StoreTransaction> purchase(StorePurchaseRequest request) async =>
      StoreTransaction(
        transactionId: 'tx-1',
        productId: request.productId,
        status: StoreTransactionStatus.purchased,
        purchasedAt: 0,
      );

  @override
  Future<List<StoreTransaction>> restore() async => const [];

  @override
  Future<void> complete(String transactionId) async {}

  @override
  Stream<List<StoreTransaction>> get transactions => const Stream.empty();

  @override
  Future<void> dispose() async => disposed++;
}

/// A platform that records the arguments it is asked for and returns a
/// disposable store — the composition the platform adapters install through
/// `registerWith()`.
final class _FakePlatform implements ZuraffaPurchasePlatform {
  int calls = 0;
  Duration? lastPurchaseTimeout;
  String? lastRestoreAccountId;
  final _DisposableStore store = _DisposableStore();

  @override
  StoreApi createStore({
    Duration purchaseTimeout = const Duration(minutes: 2),
    Duration restoreQuietPeriod = const Duration(seconds: 2),
    Duration restoreTimeout = const Duration(minutes: 1),
    String? restoreAccountId,
  }) {
    calls++;
    lastPurchaseTimeout = purchaseTimeout;
    lastRestoreAccountId = restoreAccountId;
    return store;
  }

  @override
  Future<void> dispose() async {}
}
