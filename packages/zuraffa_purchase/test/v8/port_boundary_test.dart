import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show SubscriptionException;

/// A store whose catalog call runs [onQuery].
final class _ScriptedStore extends StoreApi {
  _ScriptedStore(this.onQuery);

  final Future<List<StoreProduct>> Function() onQuery;

  /// How many times the store was asked to purchase — the assertion the
  /// abort-checkpoint test reads: zero means the store was never charged.
  int purchaseCalls = 0;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> productIds) => onQuery();

  @override
  Future<StoreTransaction> purchase(StorePurchaseRequest request) async {
    purchaseCalls++;
    return StoreTransaction(
      transactionId: 'tx-$purchaseCalls',
      productId: request.productId,
      status: StoreTransactionStatus.purchased,
      purchasedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  @override
  Future<List<StoreTransaction>> restore() async => const [];

  @override
  Future<void> complete(String transactionId) async {}

  @override
  Stream<List<StoreTransaction>> get transactions => const Stream.empty();
}

/// A port whose products call runs [onProducts].
final class _ScriptedPort implements PurchasePort {
  _ScriptedPort(this.onProducts);

  final Future<Result<List<CatalogProduct>, AppFailure>> Function() onProducts;

  @override
  Future<Result<List<CatalogProduct>, AppFailure>> products(
    List<String> productIds,
    ZfaContext context,
  ) => onProducts();

  @override
  Future<Result<PurchaseOutcome, AppFailure>> purchase(
    PurchaseIntent intent,
    ZfaContext context,
  ) async => throw UnimplementedError();

  @override
  Future<Result<List<PurchaseOutcome>, AppFailure>> restore(
    ZfaContext context,
  ) async => throw UnimplementedError();

  @override
  Future<Result<void, AppFailure>> finish(
    String transactionId,
    ZfaContext context,
  ) async => throw UnimplementedError();
}

void main() {
  group('StoreApiPurchasePort boundary', () {
    test('a cancelled context short-circuits before the store', () async {
      final token = CancellationToken()..cancel();
      final port = StoreApiPurchasePort(
        store: _ScriptedStore(
          () async => fail('the store must not be reached'),
        ),
      );

      final result = await port.products(const [
        'pro.monthly',
      ], ZfaContext.root(cancellation: token));

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('an abort that arrives during the call wins over its value', () async {
      final token = CancellationToken();
      final port = StoreApiPurchasePort(
        store: _ScriptedStore(() async {
          token.cancel();
          return const [];
        }),
      );

      final result = await port.products(const [
        'pro.monthly',
      ], ZfaContext.root(cancellation: token));

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('an abort that lands during the purchase preflight does not reach the store', () async {
      final token = CancellationToken();
      final store = _ScriptedStore(() async {
        token.cancel();
        return const [
          StoreProduct(
            id: 'pro.monthly',
            title: 'Monthly',
            description: 'Monthly plan',
            priceMicros: 1000000,
            currency: 'USD',
            period: 'P1M',
          ),
        ];
      });
      final port = StoreApiPurchasePort(store: store);

      final result = await port.purchase(
        const PurchaseIntent(productId: 'pro.monthly'),
        ZfaContext.root(cancellation: token),
      );

      expect(result.errorOrNull, isA<CancelledFailure>());
      expect(store.purchaseCalls, 0);
    });

    test('an AppFailure thrown by the store crosses as itself', () async {
      final failure = AppFailure.unexpected(message: 'boom', code: 'boom');
      final port = StoreApiPurchasePort(
        store: _ScriptedStore(() async => throw failure),
      );

      final result = await port.products(const [
        'pro.monthly',
      ], ZfaContext.root());

      expect(result.errorOrNull, same(failure));
    });

    test('an unknown error is a typed unexpected failure', () async {
      final port = StoreApiPurchasePort(
        store: _ScriptedStore(() async => throw StateError('boom')),
      );

      final result = await port.products(const [
        'pro.monthly',
      ], ZfaContext.root());

      expect(result.errorOrNull, isA<UnexpectedFailure>());
      expect(result.errorOrNull?.message, contains('boom'));
    });

    test('an unwired port answers the typed not-wired failure', () async {
      final result = await const StoreApiPurchasePort().products(const [
        'pro.monthly',
      ], ZfaContext.root());

      expect(result.errorOrNull?.code, 'purchase_not_wired');
    });
  });

  group('PurchaseStoreAdapter boundary', () {
    test('a cancelled context short-circuits before the port', () async {
      final token = CancellationToken()..cancel();
      final adapter = PurchaseStoreAdapter(
        port: _ScriptedPort(() async => fail('the port must not be reached')),
      );

      final result = await adapter.fetchProducts(const [
        'pro.monthly',
      ], ZfaContext.root(cancellation: token));

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('an abort that arrives during the call wins over its value', () async {
      final token = CancellationToken();
      final adapter = PurchaseStoreAdapter(
        port: _ScriptedPort(() async {
          token.cancel();
          return const Ok([]);
        }),
      );

      final result = await adapter.fetchProducts(const [
        'pro.monthly',
      ], ZfaContext.root(cancellation: token));

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('a PurchaseException raised by a port is restated', () async {
      final adapter = PurchaseStoreAdapter(
        port: _ScriptedPort(() async => throw PurchaseException.cancelled()),
      );

      final result = await adapter.fetchProducts(const [
        'pro.monthly',
      ], ZfaContext.root());

      expect(result.errorOrNull?.code, 'cancelled');
    });

    test('a SubscriptionException raised by a port is restated', () async {
      final adapter = PurchaseStoreAdapter(
        port: _ScriptedPort(
          () async => throw SubscriptionException.storeUnavailable('down'),
        ),
      );

      final result = await adapter.fetchProducts(const [
        'pro.monthly',
      ], ZfaContext.root());

      expect(result.errorOrNull?.code, 'store_unavailable');
    });

    test('an AppFailure raised by a port crosses as itself', () async {
      final failure = AppFailure.unexpected(message: 'boom', code: 'boom');
      final adapter = PurchaseStoreAdapter(
        port: _ScriptedPort(() async => throw failure),
      );

      final result = await adapter.fetchProducts(const [
        'pro.monthly',
      ], ZfaContext.root());

      expect(result.errorOrNull, same(failure));
    });
  });
}
