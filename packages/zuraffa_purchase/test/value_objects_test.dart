import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

void main() {
  group('CatalogProduct', () {
    const product = CatalogProduct(
      id: 'pro.monthly',
      title: 'Pro monthly',
      description: 'monthly plan',
      priceMicros: 4990000,
      currency: 'USD',
      period: 'P1M',
    );

    test('two products with the same fields are equal', () {
      expect(
        product,
        const CatalogProduct(
          id: 'pro.monthly',
          title: 'Pro monthly',
          description: 'monthly plan',
          priceMicros: 4990000,
          currency: 'USD',
          period: 'P1M',
        ),
      );
      expect(
        product.hashCode,
        const CatalogProduct(
          id: 'pro.monthly',
          title: 'Pro monthly',
          description: 'monthly plan',
          priceMicros: 4990000,
          currency: 'USD',
          period: 'P1M',
        ).hashCode,
      );
    });

    test('a product equals itself', () {
      expect(product, product);
    });

    test('a product does not equal an object of another type', () {
      expect(
        product,
        isNot(
          equals(
            const CatalogProduct(
              id: 'pro.monthly',
              title: 'Pro monthly',
              description: 'monthly plan',
              priceMicros: 4990000,
              currency: 'USD',
              period: 'P1M',
            ).toString(),
          ),
        ),
      );
    });

    test('a product differing in any one field is not equal', () {
      expect(
        product,
        isNot(
          equals(
            const CatalogProduct(
              id: 'pro.other',
              title: 'Pro monthly',
              description: 'monthly plan',
              priceMicros: 4990000,
              currency: 'USD',
              period: 'P1M',
            ),
          ),
        ),
        reason: 'the id is part of the identity',
      );
      expect(
        product,
        isNot(
          equals(
            const CatalogProduct(
              id: 'pro.monthly',
              title: 'Other title',
              description: 'monthly plan',
              priceMicros: 4990000,
              currency: 'USD',
              period: 'P1M',
            ),
          ),
        ),
        reason: 'the title is part of the identity',
      );
      expect(
        product,
        isNot(
          equals(
            const CatalogProduct(
              id: 'pro.monthly',
              title: 'Pro monthly',
              description: 'other description',
              priceMicros: 4990000,
              currency: 'USD',
              period: 'P1M',
            ),
          ),
        ),
        reason: 'the description is part of the identity',
      );
      expect(
        product,
        isNot(
          equals(
            const CatalogProduct(
              id: 'pro.monthly',
              title: 'Pro monthly',
              description: 'monthly plan',
              priceMicros: 1,
              currency: 'USD',
              period: 'P1M',
            ),
          ),
        ),
        reason: 'the price is part of the identity',
      );
      expect(
        product,
        isNot(
          equals(
            const CatalogProduct(
              id: 'pro.monthly',
              title: 'Pro monthly',
              description: 'monthly plan',
              priceMicros: 4990000,
              currency: 'EUR',
              period: 'P1M',
            ),
          ),
        ),
        reason: 'the currency is part of the identity',
      );
      expect(
        product,
        isNot(
          equals(
            const CatalogProduct(
              id: 'pro.monthly',
              title: 'Pro monthly',
              description: 'monthly plan',
              priceMicros: 4990000,
              currency: 'USD',
              period: 'P1Y',
            ),
          ),
        ),
        reason: 'the billing period is part of the identity',
      );
    });

    test('describes itself with its id, price and currency', () {
      expect(product.toString(), 'CatalogProduct(pro.monthly, 4990000 USD)');
    });
  });

  group('PurchaseException', () {
    test('a timeout carries its code, detail and recoverability', () {
      final error = PurchaseException.timeout('the sheet never closed');

      expect(error.code, 'timeout');
      expect(error.message, contains('the sheet never closed'));
      expect(error.recoverable, isTrue);
    });

    test('an unknown plan change is named and recoverable', () {
      final error = PurchaseException.planChangeUnknown('old transaction');

      expect(error.code, 'plan_change_unknown');
      expect(error.recoverable, isTrue);
    });

    test('describes itself with its code, recoverability and message', () {
      expect(
        PurchaseException.cancelled().toString(),
        'PurchaseException(cancelled, recoverable: true): '
        'The purchase was cancelled by the user.',
      );
    });
  });

  group('StoreApi', () {
    test('the default dispose is a no-op', () async {
      await const _MinimalStore().dispose();
    });
  });

  group('PurchasePort', () {
    test('a subclass can be constructed over the const super', () {
      expect(const _MinimalPort(), isA<PurchasePort>());
    });
  });

  group('PurchaseOutcome', () {
    const outcome = PurchaseOutcome(
      transactionId: 'tx-1',
      productId: 'pro.monthly',
      status: PurchaseStatus.purchased,
      purchasedAt: 1700000000000,
      expiresAt: 1700000000000 + 2678400000,
      pendingFinish: true,
      receipt: 'receipt-abc',
    );

    test('two outcomes with the same fields are equal', () {
      expect(
        outcome,
        const PurchaseOutcome(
          transactionId: 'tx-1',
          productId: 'pro.monthly',
          status: PurchaseStatus.purchased,
          purchasedAt: 1700000000000,
          expiresAt: 1700000000000 + 2678400000,
          pendingFinish: true,
          receipt: 'receipt-abc',
        ),
      );
      expect(
        outcome.hashCode,
        const PurchaseOutcome(
          transactionId: 'tx-1',
          productId: 'pro.monthly',
          status: PurchaseStatus.purchased,
          purchasedAt: 1700000000000,
          expiresAt: 1700000000000 + 2678400000,
          pendingFinish: true,
          receipt: 'receipt-abc',
        ).hashCode,
      );
    });

    test('an outcome equals itself', () {
      expect(outcome, outcome);
    });

    test('an outcome differing in any one field is not equal', () {
      expect(
        outcome,
        isNot(
          equals(
            const PurchaseOutcome(
              transactionId: 'tx-2',
              productId: 'pro.monthly',
              status: PurchaseStatus.purchased,
              purchasedAt: 1700000000000,
              expiresAt: 1700000000000 + 2678400000,
              pendingFinish: true,
              receipt: 'receipt-abc',
            ),
          ),
        ),
        reason: 'the transaction id is part of the identity',
      );
      expect(
        outcome,
        isNot(
          equals(
            const PurchaseOutcome(
              transactionId: 'tx-1',
              productId: 'pro.other',
              status: PurchaseStatus.purchased,
              purchasedAt: 1700000000000,
              expiresAt: 1700000000000 + 2678400000,
              pendingFinish: true,
              receipt: 'receipt-abc',
            ),
          ),
        ),
        reason: 'the product id is part of the identity',
      );
      expect(
        outcome,
        isNot(
          equals(
            const PurchaseOutcome(
              transactionId: 'tx-1',
              productId: 'pro.monthly',
              status: PurchaseStatus.cancelled,
              purchasedAt: 1700000000000,
              expiresAt: 1700000000000 + 2678400000,
              pendingFinish: true,
              receipt: 'receipt-abc',
            ),
          ),
        ),
        reason: 'the status is part of the identity',
      );
      expect(
        outcome,
        isNot(
          equals(
            const PurchaseOutcome(
              transactionId: 'tx-1',
              productId: 'pro.monthly',
              status: PurchaseStatus.purchased,
              purchasedAt: 1700000000001,
              expiresAt: 1700000000000 + 2678400000,
              pendingFinish: true,
              receipt: 'receipt-abc',
            ),
          ),
        ),
        reason: 'the purchase date is part of the identity',
      );
      expect(
        outcome,
        isNot(
          equals(
            const PurchaseOutcome(
              transactionId: 'tx-1',
              productId: 'pro.monthly',
              status: PurchaseStatus.purchased,
              purchasedAt: 1700000000000,
              expiresAt: 1700000000000 + 2678400001,
              pendingFinish: true,
              receipt: 'receipt-abc',
            ),
          ),
        ),
        reason: 'the expiry is part of the identity',
      );
      expect(
        outcome,
        isNot(
          equals(
            const PurchaseOutcome(
              transactionId: 'tx-1',
              productId: 'pro.monthly',
              status: PurchaseStatus.purchased,
              purchasedAt: 1700000000000,
              expiresAt: 1700000000000 + 2678400000,
              pendingFinish: false,
              receipt: 'receipt-abc',
            ),
          ),
        ),
        reason: 'the pending flag is part of the identity',
      );
      expect(
        outcome,
        isNot(
          equals(
            const PurchaseOutcome(
              transactionId: 'tx-1',
              productId: 'pro.monthly',
              status: PurchaseStatus.purchased,
              purchasedAt: 1700000000000,
              expiresAt: 1700000000000 + 2678400000,
              pendingFinish: true,
              receipt: 'other-receipt',
            ),
          ),
        ),
        reason: 'the receipt is part of the identity',
      );
    });

    test('describes itself with its transaction id, product id and status', () {
      expect(
        outcome.toString(),
        'PurchaseOutcome(tx-1, pro.monthly, purchased)',
      );
    });
  });
}

/// The smallest [StoreApi]: it inherits the default no-op [dispose].
final class _MinimalStore extends StoreApi {
  const _MinimalStore();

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
}

/// The smallest [PurchasePort], constructed through an explicit super call.
final class _MinimalPort extends PurchasePort {
  const _MinimalPort() : super();

  @override
  Future<Result<List<CatalogProduct>, AppFailure>> products(
    List<String> productIds,
    ZfaContext context,
  ) async => const Ok([]);

  @override
  Future<Result<PurchaseOutcome, AppFailure>> purchase(
    PurchaseIntent intent,
    ZfaContext context,
  ) async => const Ok(
    PurchaseOutcome(
      transactionId: 'tx-1',
      productId: 'pro.monthly',
      status: PurchaseStatus.purchased,
      purchasedAt: 0,
    ),
  );

  @override
  Future<Result<List<PurchaseOutcome>, AppFailure>> restore(
    ZfaContext context,
  ) async => const Ok([]);

  @override
  Future<Result<void, AppFailure>> finish(
    String transactionId,
    ZfaContext context,
  ) async => const Ok(null);
}
