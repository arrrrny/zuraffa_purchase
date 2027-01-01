import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

import 'purchase_exception.dart';
import 'store_dialect.dart';
import 'store_event_queue.dart';

/// The [StoreApi] over a [StoreClient].
///
/// This is where the *flow* lives — the part that is the same on every store
/// even though the dialects differ:
///
/// * a purchase waits for the terminal transaction of its product;
/// * a restore settles after a quiet window, so a slow restore is not
///   reported as an empty one;
/// * finishing is idempotent.
class InAppPurchaseStoreApi implements StoreApi {
  /// The transport the flow runs over.
  final StoreClient client;

  /// How long a purchase may take to reach a terminal state.
  final Duration purchaseTimeout;

  /// How long the restore stream must stay quiet before the restore settles.
  final Duration restoreQuietPeriod;

  /// The hard ceiling on a restore.
  final Duration restoreTimeout;

  /// The account id the store replays purchases for.
  final String? restoreAccountId;

  /// The store's event buffer.
  final StoreEventQueue _queue;

  /// Billing periods resolved per product from the catalog, so a restored
  /// batch queries the store once per product instead of once per transaction.
  final Map<String, String?> _productPeriods = <String, String?>{};

  /// Returns [transaction] with its expiry resolved from the store period
  /// when the transaction carries none.
  ///
  /// A restored or purchased transaction on a cold launch has `expiresAt`
  /// null because the restore path never queried the catalog; the period is
  /// looked up once per product and cached. Transactions that already carry an
  /// expiry, or that are not terminal purchases/restores, pass through
  /// untouched; a product the catalog does not report a period for stays
  /// expiry-less rather than inheriting a fallback.
  Future<StoreTransaction> _withResolvedExpiry(
    StoreTransaction transaction,
  ) async {
    final status = transaction.status;
    if (transaction.expiresAt != null ||
        (status != StoreTransactionStatus.purchased &&
            status != StoreTransactionStatus.restored)) {
      return transaction;
    }
    final productId = transaction.productId;
    String? period;
    if (_productPeriods.containsKey(productId)) {
      period = _productPeriods[productId];
    } else {
      final products = await client.queryProducts({productId});
      period = products.isEmpty ? null : products.first.period;
      _productPeriods[productId] = period;
    }
    final duration = storePeriodDuration(period);
    if (duration == null) return transaction;
    return StoreTransaction(
      transactionId: transaction.transactionId,
      productId: transaction.productId,
      status: transaction.status,
      purchasedAt: transaction.purchasedAt,
      expiresAt: transaction.purchasedAt + duration.inMilliseconds,
      receipt: transaction.receipt,
      needsFinish: transaction.needsFinish,
      errorMessage: transaction.errorMessage,
    );
  }

  InAppPurchaseStoreApi({
    required this.client,
    this.purchaseTimeout = const Duration(minutes: 2),
    this.restoreQuietPeriod = const Duration(seconds: 2),
    this.restoreTimeout = const Duration(minutes: 1),
    this.restoreAccountId,
  }) : _queue = StoreEventQueue(source: client.transactionStream);

  @override
  Future<bool> isAvailable() => client.isAvailable();

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> productIds) =>
      client.queryProducts(productIds);

  @override
  Future<StoreTransaction> purchase(StorePurchaseRequest request) async {
    // The wait is armed BEFORE the store accepts the request. StoreKit 2
    // (in_app_purchase_storekit >= 0.4, the default) can report the
    // transaction while the purchase call is still in flight; the queue is
    // a broadcast stream, so an event that arrives before the waiter
    // subscribes is dropped forever and the purchase hangs at the timeout.
    // Arming first closes that window — the seq guard still excludes
    // transactions replayed from earlier sessions, which were sequenced
    // when the queue started listening at registration.
    final pending = _queue.waitForTerminal(
      productId: request.productId,
      timeout: purchaseTimeout,
    );
    try {
      await client.startPurchase(request);
    } catch (_) {
      pending.cancel();
      rethrow;
    }
    final transactions = await pending.future;
    if (transactions.isEmpty) {
      throw PurchaseException.timeout(
        'the purchase of "${request.productId}" did not reach a terminal state '
        'within ${purchaseTimeout.inSeconds}s',
      );
    }
    return transactions.first;
  }

  @override
  Future<List<StoreTransaction>> restore() async {
    final pending = _queue.collect(
      quietPeriod: restoreQuietPeriod,
      timeout: restoreTimeout,
    );
    try {
      await client.restore(applicationUserName: restoreAccountId);
    } catch (_) {
      pending.cancel();
      rethrow;
    }
    final transactions = await pending.future;
    return [
      for (final transaction in transactions)
        await _withResolvedExpiry(transaction),
    ];
  }

  @override
  Future<void> complete(String transactionId) => client.complete(transactionId);

  @override
  Stream<List<StoreTransaction>> get transactions async* {
    await for (final event in _queue.events) {
      yield [await _withResolvedExpiry(event.transaction)];
    }
  }

  @override
  Future<void> dispose() => _queue.dispose();
}
