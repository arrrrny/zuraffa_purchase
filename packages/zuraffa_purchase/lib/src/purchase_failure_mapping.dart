import 'package:zuraffa_core/zuraffa_core.dart';

import 'purchase_exception.dart';

/// Restates a purchase-domain [PurchaseException] in the kernel's closed
/// [AppFailure] vocabulary.
///
/// The port contract never lets a raw exception cross its boundary (AGENTS.md
/// rule 4): a store failure is a typed [AppFailure] by the time a caller sees
/// it. The mapping mirrors the vocabulary the subscription store adapter has
/// always spoken:
///
/// * a code the port vocabulary carries travels as its own failure kind —
///   `cancelled` is a [AppFailure.cancelled], `product_unavailable` a
///   [AppFailure.notFound], `store_unavailable` a [AppFailure.network];
/// * an unrecognised code is an unavailable store: an unknown failure is never
///   a success.
AppFailure purchaseFailureToAppFailure(PurchaseException error) {
  final message = error.message;
  final code = error.code;
  return switch (code) {
    'cancelled' => AppFailure.cancelled(message: message, code: code),
    'product_unavailable' => AppFailure.notFound(message: message, code: code),
    'store_unavailable' => AppFailure.network(
      message: message,
      code: code,
      reason: NetworkFailureReason.unknown,
    ),
    'timeout' => AppFailure.timeout(message: message, code: code),
    'plan_change_unsupported' => AppFailure.policyDenied(
      message: message,
      code: code,
    ),
    'plan_change_unknown' => AppFailure.notFound(message: message, code: code),
    'pending' ||
    'store_error' => AppFailure.unexpected(message: message, code: code),
    // An unrecognised code is an unavailable store: an unknown failure is
    // never a success.
    _ => AppFailure.network(
      message: message,
      code: code,
      reason: NetworkFailureReason.unknown,
    ),
  };
}
