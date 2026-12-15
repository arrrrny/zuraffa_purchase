import 'package:zuraffa_purchase/zuraffa_purchase.dart';

/// How a flow line reaches the console and the on-screen log.
typedef FlowLog = void Function(String message);

/// The product the example buys; it is the one in assets/Products.storekit.
const String kProductId = 'dev.zuzu.purchase.example.pro.monthly';

/// The purchase flow of a real app (zuraffa_browser), reduced to the v8 API.
///
/// The app-facing sequence is the one the real app drives from its
/// subscription controller:
///
/// * load the catalog for the product ids;
/// * launch a purchase and, when the store says the user owns it, finish
///   the transaction;
/// * restore what the account already owns;
/// * a pending purchase grants nothing until a later restore reports it.
class PurchaseFlow {
  PurchaseFlow({required this.module, required this.productId, FlowLog? log})
    : _log = log ?? print;

  final PurchaseModule module;
  final String productId;
  final FlowLog _log;

  PurchaseService get service => module.service;

  Future<List<CatalogProduct>> loadProducts() async {
    final products = await service.products([productId]);
    _log(
      'products($productId) -> ${products.isEmpty ? 'empty' : products.map((p) => '${p.id} "${p.title}" ${p.priceMicros}micros ${p.currency} ${p.period ?? '-'}').join(', ')}',
    );
    return products;
  }

  /// Launches the purchase and finishes it when the store reports it owned.
  Future<PurchaseOutcome> buy({
    String? appAccountId,
    bool finishWhenOwned = true,
  }) async {
    final outcome = await service.purchase(
      PurchaseIntent(productId: productId, appAccountId: appAccountId),
    );
    _log(
      'purchase($productId) -> ${outcome.status.name} tx=${outcome.transactionId} pendingFinish=${outcome.pendingFinish}',
    );
    if (finishWhenOwned &&
        (outcome.status == PurchaseStatus.purchased ||
            outcome.status == PurchaseStatus.restored)) {
      await finish(outcome);
    }
    return outcome;
  }

  Future<void> finish(PurchaseOutcome outcome) async {
    await service.finish(outcome.transactionId);
    _log('finish(${outcome.transactionId}) -> ok');
  }

  Future<List<PurchaseOutcome>> restore() async {
    final outcomes = await service.restore();
    _log(
      'restore() -> ${outcomes.isEmpty ? 'empty' : outcomes.map((o) => '${o.productId}:${o.status.name}#${o.transactionId} pendingFinish=${o.pendingFinish}').join(', ')}',
    );
    return outcomes;
  }
}
