import 'package:test/test.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

void main() {
  group('MockPurchaseStore', () {
    Future<StoreTransaction> buy(MockPurchaseStore store) =>
        store.purchase(const StorePurchaseRequest(productId: 'pro.monthly'));

    test('success settles a purchased transaction', () async {
      final store = MockPurchaseStore();
      final transaction = await buy(store);

      expect(transaction.status, StoreTransactionStatus.purchased);
      expect(transaction.purchasedAt, store.now);
      expect(transaction.expiresAt, isNotNull);
      expect(transaction.needsFinish, isTrue);
    });

    test('pending settles a deferred transaction without expiry', () async {
      final store = MockPurchaseStore(scenario: MockPurchaseScenario.pending);
      final transaction = await buy(store);

      expect(transaction.status, StoreTransactionStatus.pending);
      expect(transaction.expiresAt, isNull);
    });

    test('restore settles a restored transaction', () async {
      final store = MockPurchaseStore(scenario: MockPurchaseScenario.restore);
      final transaction = await buy(store);

      expect(transaction.status, StoreTransactionStatus.restored);
    });

    test('cancellation settles a cancelled transaction', () async {
      final store = MockPurchaseStore(
        scenario: MockPurchaseScenario.cancellation,
      );
      final transaction = await buy(store);

      expect(transaction.status, StoreTransactionStatus.cancelled);
    });

    test('expiration settles a purchase whose expiry already passed', () async {
      final store = MockPurchaseStore(
        scenario: MockPurchaseScenario.expiration,
      );
      final transaction = await buy(store);

      expect(transaction.status, StoreTransactionStatus.purchased);
      expect(transaction.expiresAt, lessThan(store.now));
    });

    test(
      'failure settles a failed transaction with the store detail',
      () async {
        final store = MockPurchaseStore(scenario: MockPurchaseScenario.failure);
        final transaction = await buy(store);

        expect(transaction.status, StoreTransactionStatus.failed);
        expect(transaction.errorMessage, isNotEmpty);
      },
    );

    test('two stores with the same inputs are deterministic', () async {
      final a = await buy(MockPurchaseStore());
      final b = await buy(MockPurchaseStore());

      expect(a.transactionId, b.transactionId);
      expect(a.purchasedAt, b.purchasedAt);
      expect(a.expiresAt, b.expiresAt);
    });

    test('a script drives one scenario per purchase', () async {
      final store = MockPurchaseStore()
        ..script([MockPurchaseScenario.pending, MockPurchaseScenario.success]);

      expect((await buy(store)).status, StoreTransactionStatus.pending);
      expect((await buy(store)).status, StoreTransactionStatus.purchased);
    });

    test('restore replays the owned purchases', () async {
      final store = MockPurchaseStore(scenario: MockPurchaseScenario.restore);
      await buy(store);

      final restored = await store.restore();
      expect(restored.single.status, StoreTransactionStatus.restored);
    });
  });
}
