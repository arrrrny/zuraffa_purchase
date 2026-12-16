import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

void main() {
  final context = ZfaContext.root();

  group('ScriptedPurchasePort', () {
    test('offers the catalog, filtered by the requested ids', () async {
      final port = ScriptedPurchasePort(
        catalog: const [
          CatalogProduct(
            id: 'pro.monthly',
            title: 'Pro monthly',
            description: 'monthly plan',
            priceMicros: 4990000,
            currency: 'USD',
          ),
          CatalogProduct(
            id: 'boost.one',
            title: 'Boost',
            description: 'one-off boost',
            priceMicros: 999000,
            currency: 'USD',
          ),
        ],
      );

      final products = (await port.products([
        'pro.monthly',
        'ghost.product',
      ], context)).valueOrNull!;

      expect(products.map((product) => product.id), ['pro.monthly']);
    });

    test('answers a purchase with the scripted outcome', () async {
      final port = ScriptedPurchasePort(
        outcome: const PurchaseOutcome(
          transactionId: 'tx-1',
          productId: 'pro.monthly',
          status: PurchaseStatus.purchased,
          purchasedAt: 1700000000000,
        ),
      );

      final outcome = (await port.purchase(
        const PurchaseIntent(productId: 'pro.monthly'),
        context,
      )).valueOrNull!;

      expect(outcome.transactionId, 'tx-1');
      expect(outcome.status, PurchaseStatus.purchased);
    });

    test('records the purchase intents it was asked to purchase', () async {
      final port = ScriptedPurchasePort();

      await port.purchase(
        const PurchaseIntent(
          productId: 'pro.monthly',
          appAccountId: 'user-1',
          oldPurchaseId: 'tx-0',
        ),
        context,
      );

      expect(port.purchaseIntents, hasLength(1));
      expect(port.purchaseIntents.single.productId, 'pro.monthly');
      expect(port.purchaseIntents.single.appAccountId, 'user-1');
      expect(port.purchaseIntents.single.oldPurchaseId, 'tx-0');
    });

    test(
      'answers an unscripted purchase with its documented default',
      () async {
        final port = ScriptedPurchasePort();

        final outcome = (await port.purchase(
          const PurchaseIntent(productId: 'pro.monthly'),
          context,
        )).valueOrNull!;

        expect(outcome.transactionId, 'tx-1');
        expect(outcome.productId, 'pro.monthly');
        expect(outcome.status, PurchaseStatus.purchased);
        expect(outcome.purchasedAt, 0);
      },
    );

    test('replays the scripted purchases on restore', () async {
      final port = ScriptedPurchasePort(
        restored: const [
          PurchaseOutcome(
            transactionId: 'tx-1',
            productId: 'pro.monthly',
            status: PurchaseStatus.restored,
            purchasedAt: 1,
          ),
        ],
      );

      final purchases = (await port.restore(context)).valueOrNull!;

      expect(purchases.map((purchase) => purchase.transactionId), ['tx-1']);
    });

    test('records the transaction ids it was asked to finish', () async {
      final port = ScriptedPurchasePort();

      await port.finish('tx-1', context);

      expect(port.finishedTransactionIds, ['tx-1']);
    });

    test('answers the scripted failure instead of a value', () async {
      final port = ScriptedPurchasePort(failure: PurchaseException.cancelled());

      for (final result in [
        await port.products(const ['pro.monthly'], context),
        await port.purchase(
          const PurchaseIntent(productId: 'pro.monthly'),
          context,
        ),
        await port.restore(context),
        await port.finish('tx-1', context),
      ]) {
        expect(result.errorOrNull?.code, 'cancelled');
      }
      // A finish that failed did not finish anything.
      expect(port.finishedTransactionIds, isEmpty);
    });
  });
}
