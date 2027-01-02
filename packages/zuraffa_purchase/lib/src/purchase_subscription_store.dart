import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart';

import 'billing_period_label.dart';

import 'purchase_exception.dart';

import 'purchase_intent.dart';
import 'purchase_outcome.dart';
import 'purchase_port.dart';
import 'purchase_status.dart';
import 'port_code_vocabulary.dart';

/// The legacy (v7) subscription store mapping over the purchase port.
///
/// Retained as the migration record: its behavior is what the v8 contract
/// in [PurchaseStoreAdapter] replaces. It speaks the old raw-value API (no
/// [ZfaContext], exceptions instead of [Result]), so it no longer implements
/// the v8 `SubscriptionStorePort`.
///
/// The legacy path for consumers still on the v7 port: it maps the purchase
/// domain onto the subscription domain without knowing anything about
/// StoreKit or Play Billing.
///
/// ```dart
/// // Legacy (v7) path only:
/// final module = PurchaseModule(store: store);
/// final legacy = PurchaseSubscriptionStore(port: module.port);
/// ```
///
/// It maps the purchase domain onto the subscription domain: products become
/// subscription products, and outcomes become store purchases with the expiry
/// derived from the billing period of the product.
class PurchaseSubscriptionStore {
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

  const PurchaseSubscriptionStore({
    required this.port,
    this.billingPeriod = const Duration(days: 31),
    this.billingPeriods = const {},
    this.now,
  });

  Future<List<Product>> fetchProducts(List<String> productIds) async {
    final products = await _translate(
      () => port.products(productIds, _context),
    );
    return [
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
    ];
  }

  Future<StorePurchase> purchase(PurchaseRequest request) async {
    final outcome = await _translate(
      () => port.purchase(
        PurchaseIntent(
          productId: request.productId,
          appAccountId: request.appAccountUserId,
          oldPurchaseId: request.oldPurchaseId,
        ),
        _context,
      ),
    );
    return _map(outcome);
  }

  Future<List<StorePurchase>> restore() async {
    final outcomes = await _translate(() => port.restore(_context));
    return [for (final outcome in outcomes) _map(outcome)];
  }

  Future<void> finishPurchase(String transactionId) =>
      _translate(() => port.finish(transactionId, _context));

  /// The context the legacy path mints for itself.
  ///
  /// The v7 API has no ambient context to thread; the v8 port requires one,
  /// so the legacy adapter runs its calls under a root context. A caller on
  /// the v8 path uses [PurchaseStoreAdapter] and passes its own.
  static final ZfaContext _context = ZfaContext.root();

  /// Runs [action] and restates a purchase-domain failure in the port's own
  /// vocabulary.
  ///
  /// The port contract speaks [SubscriptionException]; the purchase domain
  /// speaks [PurchaseException]. The two meet here, at the adapter boundary,
  /// so a consumer that catches the port's exception type catches the
  /// failure too. Any other error is a bug somewhere else and propagates
  /// unchanged.
  Future<T> _translate<T>(
    Future<Result<T, AppFailure>> Function() action,
  ) async {
    final result = await action();
    return result.fold(
      (value) => value,
      (failure) => throw SubscriptionException(
        _code(failure.code ?? 'store_unavailable'),
        failure.message,
      ),
    );
  }

  /// The port's code for a purchase-domain [code].
  ///
  /// The known codes travel verbatim — a consumer that branches on
  /// `cancelled` keeps working. An unrecognised code is an unavailable
  /// store: an unknown failure is never a success.
  String _code(String code) =>
      portCodeVocabulary.contains(code) ? code : 'store_unavailable';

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
