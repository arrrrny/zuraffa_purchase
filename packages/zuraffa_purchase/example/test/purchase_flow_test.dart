import 'package:flutter_test/flutter_test.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase_example/src/purchase_flow.dart';

/// A port that answers with the outcome it was built for, so the flow's
/// finish/pending decisions are asserted without a store.
class _OutcomePort implements PurchasePort {
  _OutcomePort(this.outcome);

  final PurchaseOutcome outcome;
  final List<String> finished = <String>[];

  @override
  Future<List<CatalogProduct>> products(List<String> productIds) async =>
      const [];

  @override
  Future<PurchaseOutcome> purchase(PurchaseIntent intent) async => outcome;

  @override
  Future<List<PurchaseOutcome>> restore() async => [outcome];

  @override
  Future<void> finish(String transactionId) async => finished.add(transactionId);
}

PurchaseOutcome _outcome(PurchaseStatus status) => PurchaseOutcome(
  transactionId: 'tx-1',
  productId: 'pro.monthly',
  status: status,
  purchasedAt: 0,
  pendingFinish: true,
);

void main() {
  group('PurchaseFlow', () {
    test('finishes a purchased outcome', () async {
      final port = _OutcomePort(_outcome(PurchaseStatus.purchased));
      final flow = PurchaseFlow(
        module: PurchaseModule(port: port),
        productId: 'pro.monthly',
        log: (_) {},
      );

      await flow.buy();

      expect(port.finished, ['tx-1']);
    });

    test('does not finish a pending outcome', () async {
      final port = _OutcomePort(_outcome(PurchaseStatus.pending));
      final flow = PurchaseFlow(
        module: PurchaseModule(port: port),
        productId: 'pro.monthly',
        log: (_) {},
      );

      await flow.buy();

      expect(port.finished, isEmpty);
    });

    test('leaves the outcome unfinished when asked to', () async {
      final port = _OutcomePort(_outcome(PurchaseStatus.purchased));
      final flow = PurchaseFlow(
        module: PurchaseModule(port: port),
        productId: 'pro.monthly',
        log: (_) {},
      );

      await flow.buy(finishWhenOwned: false);

      expect(port.finished, isEmpty);
    });
  });
}
