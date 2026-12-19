import 'dart:async';

import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

/// The deterministic scenarios a [MockPurchaseStore] can play.
enum MockPurchaseScenario {
  /// StoreKit / Play deferred the purchase (approval, payment retry).
  pending,

  /// The store completed the purchase.
  success,

  /// The store replayed an owned purchase.
  restore,

  /// The user dismissed the purchase sheet.
  cancellation,

  /// The purchase completed but its entitlement already expired.
  expiration,

  /// The store answered with an error.
  failure,
}

/// A deterministic, scriptable [StoreApi] for the v8 contract tests.
///
/// Every scenario settles fixed values (ids, timestamps, expiry), so two
/// stores built with the same inputs agree. A [script] overrides the scenario
/// per purchase, one entry per call, which is the mock-first stand-in until
/// `MockScenarioPolicy` ships (`arrrrny/zuraffa_codegen#589`).
final class MockPurchaseStore implements StoreApi {
  MockPurchaseStore({
    this.scenario = MockPurchaseScenario.success,
    this.catalog = defaultMockCatalog,
    this.now = 1700000000000,
    this.available = true,
  });

  /// The scenario the store plays when its script is empty.
  MockPurchaseScenario scenario;

  /// The catalog the store offers.
  final List<StoreProduct> catalog;

  /// The pinned clock (epoch ms).
  final int now;

  /// Whether the store reports itself reachable.
  bool available;

  /// The product id the default catalog carries.
  static const monthlyProductId = 'pro.monthly';

  /// A one-product catalog.
  static const defaultMockCatalog = <StoreProduct>[
    StoreProduct(
      id: monthlyProductId,
      title: 'Pro monthly',
      description: 'monthly plan',
      priceMicros: 4990000,
      currency: 'USD',
      period: 'P1M',
    ),
  ];

  final List<MockPurchaseScenario> _script = <MockPurchaseScenario>[];
  final List<StoreTransaction> _owned = <StoreTransaction>[];
  final StreamController<List<StoreTransaction>> _controller =
      StreamController<List<StoreTransaction>>.broadcast();
  int _sequence = 0;

  /// The purchase requests the store received, in order.
  final List<StorePurchaseRequest> requests = <StorePurchaseRequest>[];

  /// The transaction ids acknowledged with [complete], in order.
  final List<String> completed = <String>[];

  /// Queues one scenario per upcoming purchase.
  void script(List<MockPurchaseScenario> scenarios) =>
      _script.addAll(scenarios);

  MockPurchaseScenario get _next =>
      _script.isEmpty ? scenario : _script.removeAt(0);

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> productIds) async => [
    for (final product in catalog)
      if (productIds.contains(product.id)) product,
  ];

  @override
  Future<StoreTransaction> purchase(StorePurchaseRequest request) async {
    requests.add(request);
    final transaction = _settle(request, _next);
    if (transaction.status != StoreTransactionStatus.failed &&
        transaction.status != StoreTransactionStatus.cancelled) {
      _owned.add(transaction);
    }
    _controller.add([transaction]);
    return transaction;
  }

  @override
  Future<List<StoreTransaction>> restore() async {
    final replayed = [
      for (final transaction in _owned)
        StoreTransaction(
          transactionId: transaction.transactionId,
          productId: transaction.productId,
          status: StoreTransactionStatus.restored,
          purchasedAt: transaction.purchasedAt,
          expiresAt: transaction.expiresAt,
          needsFinish: transaction.needsFinish,
        ),
    ];
    _controller.add(replayed);
    return replayed;
  }

  @override
  Future<void> complete(String transactionId) async {
    completed.add(transactionId);
  }

  @override
  Stream<List<StoreTransaction>> get transactions => _controller.stream;

  @override
  Future<void> dispose() => _controller.close();

  StoreTransaction _settle(
    StorePurchaseRequest request,
    MockPurchaseScenario scenario,
  ) {
    final id = 'mock-tx-${_sequence++}';
    final month = const Duration(days: 31).inMilliseconds;
    return switch (scenario) {
      MockPurchaseScenario.pending => StoreTransaction(
        transactionId: id,
        productId: request.productId,
        status: StoreTransactionStatus.pending,
        purchasedAt: now,
      ),
      MockPurchaseScenario.success => StoreTransaction(
        transactionId: id,
        productId: request.productId,
        status: StoreTransactionStatus.purchased,
        purchasedAt: now,
        expiresAt: now + month,
        needsFinish: true,
      ),
      MockPurchaseScenario.restore => StoreTransaction(
        transactionId: id,
        productId: request.productId,
        status: StoreTransactionStatus.restored,
        purchasedAt: now,
        expiresAt: now + month,
      ),
      MockPurchaseScenario.cancellation => StoreTransaction(
        transactionId: id,
        productId: request.productId,
        status: StoreTransactionStatus.cancelled,
        purchasedAt: now,
      ),
      MockPurchaseScenario.expiration => StoreTransaction(
        transactionId: id,
        productId: request.productId,
        status: StoreTransactionStatus.purchased,
        purchasedAt: now,
        // Already past: the entitlement is expired on arrival.
        expiresAt: now - 1,
      ),
      MockPurchaseScenario.failure => StoreTransaction(
        transactionId: id,
        productId: request.productId,
        status: StoreTransactionStatus.failed,
        purchasedAt: now,
        errorMessage: 'mock store failure',
      ),
    };
  }
}
