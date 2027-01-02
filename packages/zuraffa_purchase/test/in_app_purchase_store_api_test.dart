import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_purchase/flutter.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

/// A scriptable [StoreClient] — the transport seam the store flow runs over.
class FakeStoreClient implements StoreClient {
  final StreamController<List<StoreTransaction>> _controller =
      StreamController<List<StoreTransaction>>.broadcast();

  bool available = true;
  List<StoreProduct> catalog = const [];
  List<StoreTransaction> restored = const [];
  Object? startPurchaseError;
  Object? restoreError;

  /// Transactions emitted while [startPurchase] is in flight — the
  /// StoreKit 2 shape, where the store reports the purchase before the
  /// purchase call returns.
  List<StoreTransaction> emitOnStart = const [];
  final List<StorePurchaseRequest> purchaseRequests = [];
  final List<String> completed = [];
  int queryCalls = 0;

  @override
  Stream<List<StoreTransaction>> get transactionStream => _controller.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> productIds) async {
    queryCalls++;
    return [
      for (final product in catalog)
        if (productIds.contains(product.id)) product,
    ];
  }

  @override
  Future<void> startPurchase(StorePurchaseRequest request) async {
    purchaseRequests.add(request);
    final emitted = emitOnStart;
    if (emitted.isNotEmpty) _controller.add(emitted);
    final error = startPurchaseError;
    if (error != null) throw error;
  }

  @override
  Future<void> restore({String? applicationUserName}) async {
    final error = restoreError;
    if (error != null) throw error;
  }

  @override
  Future<void> complete(String transactionId) async {
    completed.add(transactionId);
  }

  void emit(List<StoreTransaction> transactions) =>
      _controller.add(transactions);

  Future<void> close() => _controller.close();
}

StoreTransaction _transaction(
  String id, {
  String productId = 'pro.monthly',
  StoreTransactionStatus status = StoreTransactionStatus.purchased,
}) => StoreTransaction(
  transactionId: id,
  productId: productId,
  status: status,
  purchasedAt: 0,
);

void main() {
  late FakeStoreClient client;

  setUp(() {
    client = FakeStoreClient();
  });

  tearDown(() async {
    await client.close();
  });

  group('InAppPurchaseStoreApi', () {
    test('reports the store availability', () async {
      final store = InAppPurchaseStoreApi(client: client);
      expect(await store.isAvailable(), isTrue);

      client.available = false;
      expect(await store.isAvailable(), isFalse);
    });

    test('queries the catalog through the client', () async {
      client.catalog = const [
        StoreProduct(
          id: 'pro.monthly',
          title: 'Pro monthly',
          description: 'monthly plan',
          priceMicros: 4990000,
          currency: 'USD',
        ),
      ];
      final store = InAppPurchaseStoreApi(client: client);

      final products = await store.queryProducts({'pro.monthly', 'ghost'});

      expect(products, hasLength(1));
      expect(products.single.id, 'pro.monthly');
    });

    test('resolves the purchase with the terminal transaction', () async {
      final store = InAppPurchaseStoreApi(
        client: client,
        purchaseTimeout: const Duration(seconds: 5),
      );

      final pending = store.purchase(
        const StorePurchaseRequest(productId: 'pro.monthly'),
      );
      await Future<void>.delayed(Duration.zero);
      client.emit([_transaction('tx-1')]);

      final transaction = await pending;
      expect(transaction.transactionId, 'tx-1');
      expect(client.purchaseRequests.single.productId, 'pro.monthly');
    });

    test('settles when the store reports the transaction while the purchase '
        'is still starting (StoreKit 2)', () async {
      // StoreKit 2 delivers the purchased transaction while
      // SK2Product.purchase is still in flight. The wait must be armed
      // before startPurchase, or the broadcast queue drops the event and
      // the purchase hangs until its timeout (the Pro→Max upgrade hang).
      client.emitOnStart = [_transaction('tx-sk2')];
      final store = InAppPurchaseStoreApi(
        client: client,
        purchaseTimeout: const Duration(seconds: 5),
      );

      final transaction = await store.purchase(
        const StorePurchaseRequest(productId: 'pro.monthly'),
      );

      expect(transaction.transactionId, 'tx-sk2');
      expect(client.purchaseRequests.single.productId, 'pro.monthly');
    });

    test('settles when the store reports a restored transaction after startPurchase', () async {
      // A re-buy of an already-owned product (or any path where the store
      // reports the live purchase as restored) must settle the wait with
      // that transaction instead of burning the whole purchaseTimeout and
      // throwing a misleading timeout.
      final store = InAppPurchaseStoreApi(
        client: client,
        purchaseTimeout: const Duration(seconds: 5),
      );

      final pending = store.purchase(
        const StorePurchaseRequest(productId: 'pro.monthly'),
      );
      await Future<void>.delayed(Duration.zero);
      client.emit([
        _transaction('tx-restored', status: StoreTransactionStatus.restored),
      ]);

      final transaction = await pending;
      expect(transaction.transactionId, 'tx-restored');
      expect(transaction.status, StoreTransactionStatus.restored);
    });

    test('does not settle on a pending transaction', () async {
      final store = InAppPurchaseStoreApi(
        client: client,
        purchaseTimeout: const Duration(milliseconds: 120),
      );

      final pending = store.purchase(
        const StorePurchaseRequest(productId: 'pro.monthly'),
      );
      await Future<void>.delayed(Duration.zero);
      client.emit([
        _transaction('tx-pending', status: StoreTransactionStatus.pending),
      ]);

      await expectLater(
        pending,
        throwsA(
          isA<PurchaseException>().having(
            (error) => error.code,
            'code',
            'timeout',
          ),
        ),
      );
    });

    test(
      'fails with a typed timeout when the purchase never settles',
      () async {
        final store = InAppPurchaseStoreApi(
          client: client,
          purchaseTimeout: const Duration(milliseconds: 80),
        );

        await expectLater(
          store.purchase(const StorePurchaseRequest(productId: 'pro.monthly')),
          throwsA(
            isA<PurchaseException>()
                .having((error) => error.code, 'code', 'timeout')
                .having((error) => error.recoverable, 'recoverable', isTrue),
          ),
        );
      },
    );

    test('propagates a store failure that happens while starting', () async {
      client.startPurchaseError = StateError('the store is unreachable');
      final store = InAppPurchaseStoreApi(
        client: client,
        purchaseTimeout: const Duration(seconds: 5),
      );

      await expectLater(
        store.purchase(const StorePurchaseRequest(productId: 'pro.monthly')),
        throwsA(isA<StateError>()),
      );
    });

    test('settles the restore after the quiet window', () async {
      final store = InAppPurchaseStoreApi(
        client: client,
        restoreQuietPeriod: const Duration(milliseconds: 80),
        restoreTimeout: const Duration(seconds: 5),
      );

      final pending = store.restore();
      client.emit([_transaction('tx-1')]);
      client.emit([
        _transaction('tx-2', status: StoreTransactionStatus.restored),
      ]);

      final transactions = await pending;
      expect(
        transactions.map((transaction) => transaction.transactionId).toList(),
        ['tx-1', 'tx-2'],
      );
    });

    test('settles an empty restore when the store stays quiet', () async {
      final store = InAppPurchaseStoreApi(
        client: client,
        restoreQuietPeriod: const Duration(milliseconds: 60),
        restoreTimeout: const Duration(seconds: 5),
      );

      expect(await store.restore(), isEmpty);
    });

    test('propagates a store failure that happens while restoring', () async {
      client.restoreError = StateError('the store is unreachable');
      final store = InAppPurchaseStoreApi(
        client: client,
        restoreQuietPeriod: const Duration(milliseconds: 60),
        restoreTimeout: const Duration(seconds: 5),
      );

      await expectLater(store.restore(), throwsA(isA<StateError>()));
    });

    test('asks the client to complete the transaction', () async {
      final store = InAppPurchaseStoreApi(client: client);

      await store.complete('tx-1');

      expect(client.completed, ['tx-1']);
    });

    test('publishes the store transactions on its own stream', () async {
      final store = InAppPurchaseStoreApi(client: client);

      final published = store.transactions.first;
      client.emit([_transaction('tx-1')]);

      final batch = await published;
      expect(batch.single.transactionId, 'tx-1');
    });

    test(
      'a restored transaction resolves its expiry from the store period',
      () async {
        client.catalog = [
          StoreProduct(
            id: 'pro.yearly',
            title: 'Pro yearly',
            description: 'd',
            priceMicros: 1,
            currency: 'USD',
            period: 'P1Y',
          ),
        ];
        final store = InAppPurchaseStoreApi(
          client: client,
          restoreQuietPeriod: const Duration(milliseconds: 80),
          restoreTimeout: const Duration(seconds: 5),
        );

        final pending = store.restore();
        client.emit([
          StoreTransaction(
            transactionId: 'tx-yearly',
            productId: 'pro.yearly',
            status: StoreTransactionStatus.restored,
            purchasedAt: 1000,
          ),
        ]);

        final transactions = await pending;
        expect(transactions.single.expiresAt, 1000 + 365 * 24 * 60 * 60 * 1000);
      },
    );

    test(
      'a restored transaction without a store period stays expiry-less',
      () async {
        client.catalog = [
          StoreProduct(
            id: 'pro.once',
            title: 'Pro once',
            description: 'd',
            priceMicros: 1,
            currency: 'USD',
            period: null,
          ),
        ];
        final store = InAppPurchaseStoreApi(
          client: client,
          restoreQuietPeriod: const Duration(milliseconds: 80),
          restoreTimeout: const Duration(seconds: 5),
        );

        final pending = store.restore();
        client.emit([
          StoreTransaction(
            transactionId: 'tx-once',
            productId: 'pro.once',
            status: StoreTransactionStatus.restored,
            purchasedAt: 2000,
          ),
        ]);

        final transactions = await pending;
        expect(transactions.single.expiresAt, isNull);
      },
    );

    test('the resolved period is queried once per product', () async {
      client.catalog = [
        StoreProduct(
          id: 'pro.yearly',
          title: 'Pro yearly',
          description: 'd',
          priceMicros: 1,
          currency: 'USD',
          period: 'P1Y',
        ),
      ];
      final store = InAppPurchaseStoreApi(
        client: client,
        restoreQuietPeriod: const Duration(milliseconds: 80),
        restoreTimeout: const Duration(seconds: 5),
      );

      final pending = store.restore();
      client.emit([
        StoreTransaction(
          transactionId: 'tx-a',
          productId: 'pro.yearly',
          status: StoreTransactionStatus.restored,
          purchasedAt: 1000,
        ),
        StoreTransaction(
          transactionId: 'tx-b',
          productId: 'pro.yearly',
          status: StoreTransactionStatus.restored,
          purchasedAt: 2000,
        ),
      ]);

      final transactions = await pending;
      expect(transactions, hasLength(2));
      expect(client.queryCalls, 1);
    });
  });
}
