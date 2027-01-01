import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show EntitlementState;

void main() {
  final fixtures = (jsonDecode(
    File('test/v8/fixtures/legacy_purchase_results.json').readAsStringSync(),
  ) as List).cast<Map<String, Object?>>();

  test('the fixtures cover every legacy status', () {
    expect(
      fixtures
          .map((raw) => LegacyPurchaseResult.fromWire(raw).getOrThrow().status)
          .toSet(),
      {'purchased', 'restored', 'pending', 'cancelled', 'failed'},
    );
  });

  test('every legacy fixture maps onto the public v8 contract', () {
    expect(fixtures, isNotEmpty);
    for (final raw in fixtures) {
      final legacy = LegacyPurchaseResult.fromWire(raw).getOrThrow();
      final outcome = legacy.toPurchaseOutcome();

      expect(outcome.productId, raw['product_id']);
      expect(outcome.transactionId, raw['transaction_id']);
      expect(outcome.purchasedAt, raw['purchased_at']);
      expect(outcome.receipt, raw['receipt']);

      final document = emptyEntitlementDocument(
        'user-1',
        now: outcome.purchasedAt,
      ).apply(legacy.toEntitlementPatch());

      final wire = jsonEncode(document.toWire());
      expect(
        wire,
        isNot(contains('receipt')),
        reason: 'the normalized document drops the store payload',
      );
      expect(
        wire,
        isNot(contains(legacy.receipt!)),
        reason: 'the receipt value never reaches the document',
      );

      final granted =
          outcome.status == PurchaseStatus.purchased ||
          outcome.status == PurchaseStatus.restored;
      expect(
        document.grants(outcome.productId),
        granted,
        reason:
            'only a completed legacy result grants an active entitlement '
            '(${legacy.status})',
      );

      final expectedState =
          outcome.status == PurchaseStatus.purchased ||
              outcome.status == PurchaseStatus.restored
          ? EntitlementState.active
          : EntitlementState.pending;
      expect(
        document.entries[outcome.productId]?.state,
        expectedState,
        reason:
            'a completed legacy result grants an active entitlement while '
            'every other outcome parks a pending entry (${legacy.status})',
      );
    }
  });

  test('a legacy result with no receipt still maps', () {
    final legacy = LegacyPurchaseResult.fromWire({
      'status': 'pending',
      'product_id': 'pro.monthly',
      'transaction_id': 'tx-2',
      'purchased_at': 10,
    }).getOrThrow();

    expect(legacy.toPurchaseOutcome().status, PurchaseStatus.pending);
    expect(legacy.toPurchaseOutcome().receipt, isNull);
  });
}
