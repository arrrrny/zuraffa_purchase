import 'package:zuraffa_core/zuraffa_core.dart';

import 'catalog_product.dart';
import 'purchase_intent.dart';
import 'purchase_outcome.dart';
import 'purchase_port.dart';

/// The app-facing purchase service: a thin facade over the [PurchasePort].
///
/// ```dart
/// final service = PurchaseService(port: module.port);
/// final context = ZfaContext.root();
/// final products = await service.products(['pro.monthly'], context);
/// final outcome = await service.purchase(
///   PurchaseIntent(productId: 'pro.monthly', appAccountId: userId),
///   context,
/// );
/// ```
///
/// Like the port it wraps, every method takes the ambient [ZfaContext] as its
/// trailing argument and answers a typed [Result] instead of throwing.
class PurchaseService {
  /// The store the service speaks to.
  final PurchasePort port;

  const PurchaseService({required this.port});

  /// The products the store offers for [productIds].
  Future<Result<List<CatalogProduct>, AppFailure>> products(
    List<String> productIds,
    ZfaContext context,
  ) => port.products(productIds, context);

  /// Launches the purchase described by [intent].
  Future<Result<PurchaseOutcome, AppFailure>> purchase(
    PurchaseIntent intent,
    ZfaContext context,
  ) => port.purchase(intent, context);

  /// The purchases the user already owns.
  Future<Result<List<PurchaseOutcome>, AppFailure>> restore(
    ZfaContext context,
  ) => port.restore(context);

  /// Acknowledges [transactionId] on the store.
  Future<Result<void, AppFailure>> finish(
    String transactionId,
    ZfaContext context,
  ) => port.finish(transactionId, context);
}
