import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart' show ZfaContext;
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

void main() {
  const product = StoreProduct(
    id: 'pro.monthly',
    title: 'Pro monthly',
    description: 'monthly plan',
    priceMicros: 4990000,
    currency: 'USD',
  );

  test('a failed transaction raises a store error with its detail', () async {
    final port = StoreApiPurchasePort(
      store: RecordingStoreApi(
        catalog: const [product],
        onPurchase: (request) async => StoreTransaction(
          transactionId: 'tx-1',
          productId: request.productId,
          status: StoreTransactionStatus.failed,
          purchasedAt: 1,
          errorMessage: 'card declined',
        ),
      ),
    );

    final result = await port.purchase(
      const PurchaseIntent(productId: 'pro.monthly'),
      ZfaContext.root(),
    );
    expect(result.errorOrNull?.code, 'store_error');
    expect(result.errorOrNull?.message, contains('card declined'));
  });

  test(
    'a failed transaction without a detail still names the failure',
    () async {
      final port = StoreApiPurchasePort(
        store: RecordingStoreApi(
          catalog: const [product],
          onPurchase: (request) async => StoreTransaction(
            transactionId: 'tx-1',
            productId: request.productId,
            status: StoreTransactionStatus.failed,
            purchasedAt: 1,
          ),
        ),
      );

      final result = await port.purchase(
        const PurchaseIntent(productId: 'pro.monthly'),
        ZfaContext.root(),
      );
      expect(result.errorOrNull?.message, contains('the purchase failed'));
    },
  );

  test(
    'a failed transaction with an empty detail still names the failure',
    () async {
      final port = StoreApiPurchasePort(
        store: RecordingStoreApi(
          catalog: const [product],
          onPurchase: (request) async => StoreTransaction(
            transactionId: 'tx-1',
            productId: request.productId,
            status: StoreTransactionStatus.failed,
            purchasedAt: 1,
            errorMessage: '',
          ),
        ),
      );

      final result = await port.purchase(
        const PurchaseIntent(productId: 'pro.monthly'),
        ZfaContext.root(),
      );
      expect(result.errorOrNull?.code, 'store_error');
      expect(result.errorOrNull?.message, contains('the purchase failed'));
      expect(result.errorOrNull?.message, isNot(endsWith(': ')));
    },
  );
}
