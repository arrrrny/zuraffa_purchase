import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show EntitlementState;

import 'entitlement_document.dart';
import 'purchase_outcome.dart';
import 'purchase_status.dart';

part 'migration.zorphy.dart';

/// The legacy (v7) purchase-result wire record.
///
/// The field names stay in the v8 camelCase vocabulary; the wire names are the
/// v7 JSON keys, declared per field. The `zfa entity` plugin has no per-field
/// wire-name input, so the `@ZorphyField(wireName: …)` annotations below are
/// added to the emitted contract by hand (arrrrny/zuraffa_codegen gap) while
/// the codec itself stays generated.
@ZorphyValue()
abstract class $LegacyPurchaseResult {
  String get status;

  @ZorphyField(wireName: 'product_id')
  String get productId;

  @ZorphyField(wireName: 'transaction_id')
  String get transactionId;

  @ZorphyField(wireName: 'purchased_at')
  int get purchasedAt;

  @ZorphyField(wireName: 'expires_at')
  int? get expiresAt;

  @ZorphyField(wireName: 'pending_finish')
  bool? get pendingFinish;

  String? get receipt;
}

/// The v8 reading of a legacy purchase result.
///
/// The legacy record parses through its generated boundary codec; this
/// extension is the migration seam that maps it onto the public v8 contracts
/// ([PurchaseOutcome] and [EntitlementPatch]) without ever carrying the
/// receipt into the entitlement document.
extension LegacyPurchaseResultDomain on LegacyPurchaseResult {
  /// The legacy status in the purchase domain's vocabulary.
  PurchaseStatus get purchaseStatus => switch (status) {
    'purchased' => PurchaseStatus.purchased,
    'restored' => PurchaseStatus.restored,
    'pending' => PurchaseStatus.pending,
    'cancelled' => PurchaseStatus.cancelled,
    _ => PurchaseStatus.failed,
  };

  /// Maps the legacy result onto the v8 [PurchaseOutcome].
  PurchaseOutcome toPurchaseOutcome() => PurchaseOutcome(
    transactionId: transactionId,
    productId: productId,
    status: purchaseStatus,
    purchasedAt: purchasedAt,
    expiresAt: expiresAt,
    pendingFinish: pendingFinish ?? false,
    receipt: receipt,
  );

  /// Maps the legacy result onto a v8 entitlement patch.
  ///
  /// A completed result grants the entitlement; a pending, cancelled or failed
  /// one parks it as pending (never gates) — the same mapping `PurchaseJournal`
  /// and `zuraffa_subscriptions` use.
  EntitlementPatch toEntitlementPatch() => switch (purchaseStatus) {
    PurchaseStatus.purchased || PurchaseStatus.restored => GrantEntitlement(
      productId: productId,
      state: EntitlementState.active,
      grantedAt: purchasedAt,
      expiresAt: expiresAt,
    ),
    PurchaseStatus.pending => GrantEntitlement(
      productId: productId,
      state: EntitlementState.pending,
      grantedAt: purchasedAt,
      expiresAt: expiresAt,
    ),
    PurchaseStatus.cancelled || PurchaseStatus.failed => GrantEntitlement(
      productId: productId,
      state: EntitlementState.pending,
      grantedAt: purchasedAt,
      expiresAt: expiresAt,
    ),
  };
}
