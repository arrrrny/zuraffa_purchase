import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase_android/zuraffa_purchase_android.dart';
import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show PurchaseRequest, PurchaseState;

class _ScriptedClient implements StoreClient {
  _ScriptedClient({
    this.available = true,
    this.catalog = const [],
    this.outcome,
    this.startError,
  });

  bool available;
  final List<StoreProduct> catalog;
  final StoreTransaction? outcome;
  final Object? startError;
  final StreamController<List<StoreTransaction>> _controller =
      StreamController<List<StoreTransaction>>.broadcast();
  final List<String> completed = <String>[];

  @override
  Stream<List<StoreTransaction>> get transactionStream => _controller.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> productIds) async => [
    for (final product in catalog)
      if (productIds.contains(product.id)) product,
  ];

  @override
  Future<void> startPurchase(StorePurchaseRequest request) async {
    final error = startError;
    if (error != null) throw error;
    final transaction = outcome;
    if (transaction != null) _controller.add([transaction]);
  }

  @override
  Future<void> restore({String? applicationUserName}) async {}

  @override
  Future<void> complete(String transactionId) async {
    completed.add(transactionId);
  }
}

const _product = StoreProduct(
  id: 'pro.monthly',
  title: 'Pro monthly',
  description: 'monthly plan',
  priceMicros: 4990000,
  currency: 'USD',
  period: 'P1M',
);

const _request = PurchaseRequest(productId: 'pro.monthly');

PurchaseStoreAdapter _adapter(_ScriptedClient client) => PurchaseStoreAdapter(
  port: StoreApiPurchasePort(store: createAndroidPurchaseStore(client: client)),
);

void main() {
  group('android store-adapter contract', () {
    test(
      'a purchased transaction settles as purchased with derived expiry',
      () async {
        final client = _ScriptedClient(
          catalog: const [_product],
          outcome: const StoreTransaction(
            transactionId: 'tx-1',
            productId: 'pro.monthly',
            status: StoreTransactionStatus.purchased,
            purchasedAt: 1000,
          ),
        );

        final result = await _adapter(client)
            .purchase(_request, ZfaContext.root());

        expect(result.valueOrNull!.state, PurchaseState.purchased);
        expect(
          result.valueOrNull!.expiresAt,
          1000 + const Duration(days: 31).inMilliseconds,
        );
      },
    );

    test('a cancelled sheet is a typed cancelled failure', () async {
      final client = _ScriptedClient(
        catalog: const [_product],
        outcome: const StoreTransaction(
          transactionId: 'tx-2',
          productId: 'pro.monthly',
          status: StoreTransactionStatus.cancelled,
          purchasedAt: 1000,
        ),
      );

      final result = await _adapter(client)
          .purchase(_request, ZfaContext.root());

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test(
      'a failed transaction is a typed failure, never a raw exception',
      () async {
        final client = _ScriptedClient(
          catalog: const [_product],
          outcome: const StoreTransaction(
            transactionId: 'tx-3',
            productId: 'pro.monthly',
            status: StoreTransactionStatus.failed,
            purchasedAt: 1000,
            errorMessage: 'billing failed',
          ),
        );

        final result = await _adapter(client)
            .purchase(_request, ZfaContext.root());

        expect(result.isErr, isTrue);
        expect(result.errorOrNull, isA<AppFailure>());
      },
    );

    test('a plan change the store cannot make is a policy denial', () async {
      final client = _ScriptedClient(
        catalog: const [_product],
        startError: PurchaseException.planChangeUnsupported('no path'),
      );

      final result = await _adapter(client)
          .purchase(_request, ZfaContext.root());

      expect(result.errorOrNull, isA<PolicyDeniedFailure>());
    });

    test('an unreachable store is a typed unavailable failure', () async {
      final client = _ScriptedClient(
        available: false,
        catalog: const [_product],
      );

      final result = await _adapter(client)
          .fetchProducts(const ['pro.monthly'], ZfaContext.root());

      expect(result.errorOrNull, isA<NetworkFailure>());
    });

    test('finish acknowledges the transaction through the adapter', () async {
      final client = _ScriptedClient();

      final result = await _adapter(client)
          .finishPurchase('tx-1', ZfaContext.root());

      expect(result.isOk, isTrue);
      expect(client.completed, ['tx-1']);
    });
  });
}
