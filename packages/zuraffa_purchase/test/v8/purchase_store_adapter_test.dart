import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show PurchaseRequest, PurchaseState;

void main() {
  const request = PurchaseRequest(productId: 'pro.monthly');

  PurchaseStoreAdapter adapter({
    Object? failure,
    PurchaseOutcome? outcome,
    List<PurchaseOutcome> restored = const [],
  }) => PurchaseStoreAdapter(
    port: ScriptedPurchasePort(
      failure: failure,
      outcome:
          outcome ??
          const PurchaseOutcome(
            transactionId: 'tx-1',
            productId: 'pro.monthly',
            status: PurchaseStatus.purchased,
            purchasedAt: 1000,
          ),
      restored: restored,
    ),
    billingPeriod: const Duration(days: 31),
  );

  test(
    'a success maps to a purchased store purchase with derived expiry',
    () async {
      final result = await adapter().purchase(request, ZfaContext.root());
      final purchase = result.valueOrNull!;

      expect(purchase.state, PurchaseState.purchased);
      expect(purchase.transactionId, 'tx-1');
      expect(
        purchase.expiresAt,
        1000 + const Duration(days: 31).inMilliseconds,
      );
    },
  );

  test('a pending outcome maps to pending without an expiry', () async {
    final result = await adapter(
      outcome: const PurchaseOutcome(
        transactionId: 'tx-pending',
        productId: 'pro.monthly',
        status: PurchaseStatus.pending,
        purchasedAt: 1000,
      ),
    ).purchase(request, ZfaContext.root());

    expect(result.valueOrNull!.state, PurchaseState.pending);
    expect(result.valueOrNull!.expiresAt, isNull);
  });

  test('a restore maps every replayed outcome', () async {
    final result = await adapter(
      restored: const [
        PurchaseOutcome(
          transactionId: 'tx-r1',
          productId: 'pro.monthly',
          status: PurchaseStatus.restored,
          purchasedAt: 1,
        ),
        PurchaseOutcome(
          transactionId: 'tx-r2',
          productId: 'pro.yearly',
          status: PurchaseStatus.restored,
          purchasedAt: 2,
        ),
      ],
    ).restore(ZfaContext.root());

    expect(result.valueOrNull!.map((p) => p.transactionId), ['tx-r1', 'tx-r2']);
  });

  test('a cancelled purchase is a typed cancelled failure', () async {
    final result = await adapter(failure: PurchaseException.cancelled())
        .purchase(request, ZfaContext.root());

    expect(result.errorOrNull, isA<CancelledFailure>());
  });

  test('a store error is a typed failure, never a raw exception', () async {
    final result = await adapter(failure: PurchaseException.storeError('boom'))
        .purchase(request, ZfaContext.root());

    expect(result.isErr, isTrue);
    expect(result.errorOrNull, isA<AppFailure>());
  });

  test('an unsupported plan change is a policy denial', () async {
    final result = await adapter(
      failure: PurchaseException.planChangeUnsupported('no replacement'),
    ).purchase(request, ZfaContext.root());

    expect(result.errorOrNull, isA<PolicyDeniedFailure>());
  });

  test('an aborted context fails before the store is called', () async {
    final cancellation = CancellationToken()..cancel();
    final port = ScriptedPurchasePort();
    final result = await PurchaseStoreAdapter(port: port)
        .purchase(request, ZfaContext.root(cancellation: cancellation));

    expect(result.errorOrNull, isA<CancelledFailure>());
    expect(port.purchaseIntents, isEmpty);
  });

  test('finish acknowledges the transaction through the port', () async {
    final port = ScriptedPurchasePort();
    final result = await PurchaseStoreAdapter(port: port)
        .finishPurchase('tx-1', ZfaContext.root());

    expect(result.isOk, isTrue);
    expect(port.finishedTransactionIds, ['tx-1']);
  });
}
