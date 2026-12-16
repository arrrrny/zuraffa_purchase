import 'package:zuraffa_core/zuraffa_core.dart';

import 'catalog_product.dart';
import 'purchase_intent.dart';
import 'purchase_outcome.dart';

/// The store contract: products, purchasing, restoring, finishing.
///
/// Every adapter implements this. It is deliberately platform-neutral — the
/// platform adapters speak their own store's dialect underneath and map it
/// onto this shape, so the domain never sees a StoreKit or Play Billing type.
///
/// Every method takes the ambient [ZfaContext] as its trailing argument and
/// answers a typed [Result]: a raw exception never crosses this boundary, and
/// a cancelled or expired context short-circuits the call with its abort
/// failure.
abstract class PurchasePort {
  const PurchasePort();

  /// The products the store offers for [productIds].
  ///
  /// Ids the store does not offer are absent from the result — they are not
  /// an error. A store that is unavailable answers an [AppFailure] with the
  /// `store_unavailable` code.
  Future<Result<List<CatalogProduct>, AppFailure>> products(
    List<String> productIds,
    ZfaContext context,
  );

  /// Launches the purchase described by [intent] and resolves with its
  /// outcome.
  ///
  /// A cancelled purchase answers an [AppFailure] with the `cancelled` code;
  /// a deferred purchase resolves with a `PurchaseOutcome` in the `pending`
  /// status.
  Future<Result<PurchaseOutcome, AppFailure>> purchase(
    PurchaseIntent intent,
    ZfaContext context,
  );

  /// The purchases the user already owns, as the store replays them.
  Future<Result<List<PurchaseOutcome>, AppFailure>> restore(ZfaContext context);

  /// Acknowledges [transactionId] on the store so it stops replaying it.
  ///
  /// Idempotent: a transaction the store does not know is a no-op, not an
  /// error.
  Future<Result<void, AppFailure>> finish(
    String transactionId,
    ZfaContext context,
  );
}
