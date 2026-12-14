import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart';

import 'purchase_exception.dart';
import 'purchase_failure_mapping.dart';
import 'purchase_intent.dart';
import 'purchase_outcome.dart';
import 'purchase_port.dart';
import 'purchase_status.dart';

/// The v8 capability-port adapter: a [SubscriptionStorePort] over the
/// purchase port.
///
/// This is the piece that lets `zuraffa_subscriptions` use a real store
/// without knowing anything about StoreKit or Play Billing:
///
/// ```dart
/// final module = PurchaseModule(store: androidStore);
/// final subs = SubscriptionsModule(store: module.subscriptionStore);
/// ```
///
/// It maps the purchase domain onto the subscription domain: products become
/// subscription products, and outcomes become store purchases with the expiry
/// derived from the billing period of the product.
///
/// The v8 capability contract is honoured in full: every method takes the
/// ambient [ZfaContext] as its trailing argument and answers a typed
/// [Result] — a purchase-domain [PurchaseException] is restated as an
/// [AppFailure] at this boundary, never thrown through it.
final class PurchaseStoreAdapter implements SubscriptionStorePort {
  /// The purchase port the store transactions come from.
  final PurchasePort port;

  /// The billing-cycle length used to derive the expiry of a purchase the
  /// store does not date itself, and of a product [billingPeriods] does not
  /// name. One monthly cycle by default.
  final Duration billingPeriod;

  /// The billing-cycle length per product id.
  ///
  /// A store that reports the expiry of a purchase itself — which the
  /// platform adapters do, from the billing period the store reports for
  /// the product — never needs this. It is the fallback for a store that
  /// does not: one global period cannot be right for more than one plan, so
  /// a yearly plan is named here instead of expiring after a month.
  final Map<String, Duration> billingPeriods;

  /// The injectable clock (epoch ms) — the fallback timestamp when the store
  /// reports no purchase date.
  final int Function()? now;

  const PurchaseStoreAdapter({
    required this.port,
    this.billingPeriod = const Duration(days: 31),
    this.billingPeriods = const {},
    this.now,
  });

  @override
  Future<Result<List<Product>, AppFailure>> fetchProducts(
    List<String> productIds,
    ZfaContext context,
  ) => _guard(context, () async {
    final products = await port.products(productIds);
    return [
      for (final product in products)
        Product.fromTrusted(
          id: product.id,
          storeId: product.id,
          title: product.title,
          description: product.description,
          priceMicros: product.priceMicros,
          currency: product.currency,
          period: product.period ?? _label(_periodOf(product.id)),
        ),
    ];
  });

  @override
  Future<Result<StorePurchase, AppFailure>> purchase(
    PurchaseRequest request,
    ZfaContext context,
  ) => _guard(
    context,
    () async => _map(
      await port.purchase(
        PurchaseIntent(
          productId: request.productId,
          appAccountId: request.appAccountUserId,
          oldPurchaseId: request.oldPurchaseId,
        ),
      ),
    ),
  );

  @override
  Future<Result<List<StorePurchase>, AppFailure>> restore(ZfaContext context) =>
      _guard(context, () async {
        final outcomes = await port.restore();
        return [for (final outcome in outcomes) _map(outcome)];
      });

  @override
  Future<Result<void, AppFailure>> finishPurchase(
    String transactionId,
    ZfaContext context,
  ) => _guard(context, () => port.finish(transactionId));

  /// Runs [action] under the v8 boundary discipline: the context's abort wins,
  /// a purchase-domain failure is restated as an [AppFailure], and anything
  /// else is a typed unexpected failure rather than a raw escape.
  Future<Result<T, AppFailure>> _guard<T>(
    ZfaContext context,
    Future<T> Function() action,
  ) async {
    final abort = context.abortFailure;
    if (abort != null) return Err(abort);
    try {
      return Ok(await action());
    } on PurchaseException catch (error) {
      return Err(purchaseFailureToAppFailure(error));
    } on SubscriptionException catch (error) {
      return Err(error.toAppFailure());
    } on AppFailure catch (failure) {
      return Err(failure);
    } on Object catch (error) {
      return Err(AppFailure.unexpected(message: '$error'));
    }
  }

  /// The billing-cycle length of [productId].
  Duration _periodOf(String productId) =>
      billingPeriods[productId] ?? billingPeriod;

  /// The ISO-8601 label of [period] — `P1M` for a month, `P1Y` for a year.
  String _label(Duration period) {
    final days = period.inDays;
    // Compare the quotient against the day count instead of testing the
    // remainder: a remainder test is invariant under a negated divisor
    // (Dart's `%` is Euclidean), so it leaves an equivalent mutant.
    final years = days ~/ 365;
    if (days > 0 && years * 365 == days) return 'P${years}Y';
    final months = days ~/ 31;
    if (days > 0 && months * 31 == days) return 'P${months}M';
    return 'P${days}D';
  }

  StorePurchase _map(PurchaseOutcome outcome) {
    final pending = outcome.status == PurchaseStatus.pending;
    return StorePurchase(
      transactionId: outcome.transactionId,
      productId: outcome.productId,
      state: _mapState(outcome.status),
      purchasedAt: outcome.purchasedAt,
      // A pending purchase has no expiry: it has not happened yet.
      expiresAt: pending
          ? null
          : outcome.expiresAt ??
                outcome.purchasedAt +
                    _periodOf(outcome.productId).inMilliseconds,
      pendingFinish: outcome.pendingFinish,
      receipt: outcome.receipt,
    );
  }

  PurchaseState _mapState(PurchaseStatus status) => switch (status) {
    PurchaseStatus.purchased => PurchaseState.purchased,
    PurchaseStatus.restored => PurchaseState.restored,
    PurchaseStatus.pending => PurchaseState.pending,
    PurchaseStatus.cancelled => PurchaseState.cancelled,
    PurchaseStatus.failed => PurchaseState.failed,
  };
}
