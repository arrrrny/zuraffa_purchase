import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart';

import 'billing_period_label.dart';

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
  /// reports no purchase date (`purchasedAt == 0`).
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
    final products = await port.products(productIds, context);
    return products.map(
      (products) => [
        for (final product in products)
          Product.fromTrusted(
            id: product.id,
            storeId: product.id,
            title: product.title,
            description: product.description,
            priceMicros: product.priceMicros,
            currency: product.currency,
            period: product.period ?? billingPeriodLabel(_periodOf(product.id)),
          ),
      ],
    );
  });

  @override
  Future<Result<StorePurchase, AppFailure>> purchase(
    PurchaseRequest request,
    ZfaContext context,
  ) => _guard(context, () async {
    final outcome = await port.purchase(
      PurchaseIntent(
        productId: request.productId,
        appAccountId: request.appAccountUserId,
        oldPurchaseId: request.oldPurchaseId,
      ),
      context,
    );
    return outcome.map(_map);
  });

  @override
  Future<Result<List<StorePurchase>, AppFailure>> restore(ZfaContext context) =>
      _guard(context, () async {
        final outcomes = await port.restore(context);
        return outcomes.map(
          (outcomes) => [for (final outcome in outcomes) _map(outcome)],
        );
      });

  @override
  Future<Result<void, AppFailure>> finishPurchase(
    String transactionId,
    ZfaContext context,
  ) => _guard(context, () => port.finish(transactionId, context));

  /// Runs [action] under the v8 boundary discipline: the context's abort wins,
  /// a purchase-domain failure is restated as an [AppFailure], and anything
  /// else is a typed unexpected failure rather than a raw escape.
  Future<Result<T, AppFailure>> _guard<T>(
    ZfaContext context,
    Future<Result<T, AppFailure>> Function() action,
  ) async {
    final abort = context.abortFailure;
    if (abort != null) return Err(abort);
    try {
      final result = await action();
      final postflight = context.abortFailure;
      return postflight != null ? Err(postflight) : result;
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

  StorePurchase _map(PurchaseOutcome outcome) {
    final pending = outcome.status == PurchaseStatus.pending;
    // The store reports no purchase date (0): fall back to the injected
    // clock, matching the documented contract of [now].
    final purchasedAt = outcome.purchasedAt == 0
        ? now?.call() ?? 0
        : outcome.purchasedAt;
    return StorePurchase(
      transactionId: outcome.transactionId,
      productId: outcome.productId,
      state: _mapState(outcome.status),
      purchasedAt: purchasedAt,
      // A pending purchase has no expiry: it has not happened yet.
      expiresAt: pending
          ? null
          : outcome.expiresAt ??
                purchasedAt + _periodOf(outcome.productId).inMilliseconds,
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
