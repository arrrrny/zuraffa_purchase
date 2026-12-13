import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show EntitlementState;

import 'entitlement_document.dart';
import 'purchase_outcome.dart';
import 'purchase_status.dart';

/// The legacy (v7) purchase-result shape.
///
/// The v8 contract replaces it, but the old records still exist in persisted
/// fixtures and apps' stored state. This reader is the migration seam: it
/// parses the legacy shape and maps it onto the public v8 contracts
/// ([PurchaseOutcome] and [EntitlementPatch]) without ever carrying the
/// receipt into the entitlement document.
final class LegacyPurchaseResult {
  final String status;
  final String productId;
  final String transactionId;
  final int purchasedAt;
  final int? expiresAt;
  final bool pendingFinish;
  final String? receipt;

  const LegacyPurchaseResult({
    required this.status,
    required this.productId,
    required this.transactionId,
    required this.purchasedAt,
    this.expiresAt,
    this.pendingFinish = false,
    this.receipt,
  });

  /// Reads the legacy JSON shape (`product_id`, `transaction_id`, ...).
  factory LegacyPurchaseResult.fromJson(Map<String, Object?> json) =>
      LegacyPurchaseResult(
        status: json['status']! as String,
        productId: json['product_id']! as String,
        transactionId: json['transaction_id']! as String,
        purchasedAt: json['purchased_at']! as int,
        expiresAt: json['expires_at'] as int?,
        pendingFinish: json['pending_finish'] as bool? ?? false,
        receipt: json['receipt'] as String?,
      );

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
    pendingFinish: pendingFinish,
    receipt: receipt,
  );

  /// Maps the legacy result onto a v8 entitlement patch.
  ///
  /// A completed result grants the entitlement; a pending one parks it as
  /// pending (never gates); a cancelled or failed one changes nothing.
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
    PurchaseStatus.cancelled ||
    PurchaseStatus.failed => const RestoreEntitlements([]),
  };
}
