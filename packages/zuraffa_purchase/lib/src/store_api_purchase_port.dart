import 'package:zuraffa_core/zuraffa_core.dart';

import 'catalog_product.dart';
import 'purchase_exception.dart';
import 'purchase_failure_mapping.dart';
import 'purchase_intent.dart';
import 'purchase_not_wired.dart';
import 'purchase_outcome.dart';
import 'purchase_port.dart';
import 'purchase_status.dart';

import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

/// The [PurchasePort] over the platform-facing [StoreApi].
///
/// This is the bridge every platform adapter is used through: the adapter
/// supplies the [StoreApi], this class maps the store's dialect onto the
/// platform-neutral domain.
///
/// The store is either handed over directly ([store]) or looked up on every
/// call ([storeResolver]). The resolver form is what the composition root
/// uses: the store is looked up when the port is *used*, not when it is
/// resolved, so registering the adapter after the port does not pin the app
/// to an unwired port for the lifetime of the process.
class StoreApiPurchasePort implements PurchasePort {
  /// The store this port speaks to, when it was handed over directly.
  final StoreApi? store;

  /// Looks the store up when a call needs it.
  final StoreApi? Function()? storeResolver;

  const StoreApiPurchasePort({this.store, this.storeResolver});

  /// The store this call runs against.
  ///
  /// Null when no store has been registered — the caller fails with the
  /// typed [PurchaseNotWired] rather than hanging.
  StoreApi? get _store => store ?? storeResolver?.call();

  @override
  Future<Result<List<CatalogProduct>, AppFailure>> products(
    List<String> productIds,
    ZfaContext context,
  ) => _guard(context, () => _queryProducts(_requireStore(), productIds));

  @override
  Future<Result<PurchaseOutcome, AppFailure>> purchase(
    PurchaseIntent intent,
    ZfaContext context,
  ) => _guard(context, () async {
    final api = _requireStore();
    // The catalog is queried once here: the store hands the product it
    // resolved to the purchase, so the purchase path does not query the
    // product a second time.
    final catalog = await _queryProducts(api, [intent.productId]);
    if (catalog.isEmpty) {
      throw PurchaseException.productUnavailable(intent.productId);
    }
    // The catalog query is awaited: a cancellation that landed while it was
    // in flight must stop the flow before the store is asked to charge.
    final abort = context.abortFailure;
    if (abort != null) throw abort;
    final transaction = await api.purchase(
      StorePurchaseRequest(
        productId: intent.productId,
        appAccountId: intent.appAccountId,
        oldPurchaseId: intent.oldPurchaseId,
      ),
    );
    if (transaction.status == StoreTransactionStatus.cancelled) {
      throw PurchaseException.cancelled();
    }
    if (transaction.status == StoreTransactionStatus.failed) {
      final detail = transaction.errorMessage;
      throw PurchaseException.storeError(
        detail == null || detail.isEmpty ? 'the purchase failed' : detail,
      );
    }
    return _map(transaction);
  });

  @override
  Future<Result<List<PurchaseOutcome>, AppFailure>> restore(
    ZfaContext context,
  ) => _guard(context, () async {
    final transactions = await _requireStore().restore();
    return [for (final transaction in transactions) _map(transaction)];
  });

  @override
  Future<Result<void, AppFailure>> finish(
    String transactionId,
    ZfaContext context,
  ) => _guard(context, () => _requireStore().complete(transactionId));

  /// The catalog for [productIds], refusing an unavailable store.
  Future<List<CatalogProduct>> _queryProducts(
    StoreApi api,
    List<String> productIds,
  ) async {
    if (!await api.isAvailable()) {
      throw PurchaseException.storeNotAvailable();
    }
    final products = await api.queryProducts(productIds.toSet());
    return [
      for (final product in products)
        CatalogProduct(
          id: product.id,
          title: product.title,
          description: product.description,
          priceMicros: product.priceMicros,
          currency: product.currency,
          period: product.period,
        ),
    ];
  }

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
      final value = await action();
      final postflight = context.abortFailure;
      if (postflight != null) return Err(postflight);
      return Ok(value);
    } on PurchaseException catch (error) {
      return Err(purchaseFailureToAppFailure(error));
    } on PurchaseNotWired catch (error) {
      return Err(
        AppFailure.unexpected(
          message: error.toString(),
          code: 'purchase_not_wired',
        ),
      );
    } on AppFailure catch (failure) {
      return Err(failure);
    } on Object catch (error) {
      return Err(AppFailure.unexpected(message: '$error'));
    }
  }

  /// The store this call runs against, or the typed failure.
  StoreApi _requireStore() {
    final api = _store;
    if (api == null) throw const PurchaseNotWired();
    return api;
  }

  PurchaseOutcome _map(StoreTransaction transaction) => PurchaseOutcome(
    transactionId: transaction.transactionId,
    productId: transaction.productId,
    status: _mapStatus(transaction.status),
    purchasedAt: transaction.purchasedAt,
    expiresAt: transaction.expiresAt,
    pendingFinish: transaction.needsFinish,
    receipt: transaction.receipt,
  );

  PurchaseStatus _mapStatus(StoreTransactionStatus status) => switch (status) {
    StoreTransactionStatus.purchased => PurchaseStatus.purchased,
    StoreTransactionStatus.restored => PurchaseStatus.restored,
    StoreTransactionStatus.pending => PurchaseStatus.pending,
    StoreTransactionStatus.cancelled => PurchaseStatus.cancelled,
    StoreTransactionStatus.failed => PurchaseStatus.failed,
  };
}
