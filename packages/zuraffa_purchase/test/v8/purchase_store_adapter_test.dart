import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show PurchaseRequest, PurchaseState, SubscriptionException;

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
  test('a cancelled outcome maps to the cancelled state', () async {
    final result = await adapter(
      outcome: const PurchaseOutcome(
        transactionId: 'tx-c',
        productId: 'pro.monthly',
        status: PurchaseStatus.cancelled,
        purchasedAt: 1,
      ),
    ).purchase(request, ZfaContext.root());

    expect(result.valueOrNull!.state, PurchaseState.cancelled);
  });

  test('a failed outcome maps to the failed state', () async {
    final result = await adapter(
      outcome: const PurchaseOutcome(
        transactionId: 'tx-f',
        productId: 'pro.monthly',
        status: PurchaseStatus.failed,
        purchasedAt: 1,
      ),
    ).purchase(request, ZfaContext.root());

    expect(result.valueOrNull!.state, PurchaseState.failed);
  });

  test('a subscription exception is restated as its AppFailure', () async {
    final result = await adapter(
      failure: SubscriptionException('store_unavailable', 'down'),
    ).purchase(request, ZfaContext.root());

    expect(result.isErr, isTrue);
    expect(result.errorOrNull, isA<AppFailure>());
  });

  test('an AppFailure from the port is preserved', () async {
    final failure = AppFailure.unexpected(message: 'boom');
    final result = await adapter(failure: failure)
        .purchase(request, ZfaContext.root());

    expect(result.errorOrNull, same(failure));
  });

  test('an untyped error becomes an unexpected failure', () async {
    final result = await adapter(failure: StateError('boom'))
        .purchase(request, ZfaContext.root());

    expect(result.errorOrNull, isA<UnexpectedFailure>());
  });

  test('a product without a store period falls back to a day label', () async {
    final labelAdapter = PurchaseStoreAdapter(
      port: ScriptedPurchasePort(
        catalog: const [
          CatalogProduct(
            id: 'pro.weekly',
            title: 'Pro weekly',
            description: 'weekly plan',
            priceMicros: 100,
            currency: 'USD',
          ),
        ],
      ),
      billingPeriod: const Duration(days: 7),
    );

    final result = await labelAdapter.fetchProducts(const [
      'pro.weekly',
    ], ZfaContext.root());

    expect(result.valueOrNull!.single.period, 'P7D');
  });
  test('a store that dates nothing falls back to one monthly cycle', () async {
    final result = await PurchaseStoreAdapter(
      port: ScriptedPurchasePort(
        outcome: const PurchaseOutcome(
          transactionId: 'tx-1',
          productId: 'pro.monthly',
          status: PurchaseStatus.purchased,
          purchasedAt: 1000,
        ),
      ),
    ).purchase(request, ZfaContext.root());

    expect(
      result.valueOrNull!.expiresAt,
      1000 + const Duration(days: 31).inMilliseconds,
    );
  });

  group('the ISO-8601 period label', () {
    Future<String?> labelFor(Duration period) async {
      final result = await PurchaseStoreAdapter(
        port: ScriptedPurchasePort(
          catalog: const [
            CatalogProduct(
              id: 'pro.plan',
              title: 'Pro',
              description: 'plan',
              priceMicros: 100,
              currency: 'USD',
            ),
          ],
        ),
        billingPeriod: period,
      ).fetchProducts(const ['pro.plan'], ZfaContext.root());
      return result.valueOrNull!.single.period;
    }

    test('a year is labelled in years', () async {
      expect(await labelFor(const Duration(days: 365)), 'P1Y');
    });

    test('two years carry the multiplier', () async {
      expect(await labelFor(const Duration(days: 730)), 'P2Y');
    });

    test('a month is labelled in months', () async {
      expect(await labelFor(const Duration(days: 31)), 'P1M');
    });

    test('two months carry the multiplier', () async {
      expect(await labelFor(const Duration(days: 62)), 'P2M');
    });

    test('a period that is neither stays in days', () async {
      expect(await labelFor(const Duration(days: 7)), 'P7D');
    });

    test('a degenerate period is never promoted', () async {
      expect(await labelFor(Duration.zero), 'P0D');
    });
  });
}
