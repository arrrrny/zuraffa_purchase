// GENERATED STUB — `zfa tdd gen U2` (spec 044-test-tdd-generation
// + issue #1259 contract derivation).
//
// behavior_id: U2
// source_criterion: FR-002, PurchaseSubscriptionStore.purchase
// description: `PurchaseSubscriptionStore.purchase(PurchaseRequest request)` MUST
//
// CONTRACT-DERIVED SUBJECT (issue #1259): the signature below is
// derived from the spec's declared Layer Contract:
//
//     purchase(PurchaseRequest) -> StorePurchase
//
// The declared request and result types are preserved above. A
// declared type whose entity does not exist yet renders as `Object?`
// so the stub compiles cleanly (FR-011) — the degradation is
// unconditional ONLY for entities that do not exist on disk; replace
// it with the declared type once the entity lands. This is a MINIMAL
// COMPILABLE STUB: it does NOT satisfy the behavior — the paired test
// fails on first execution (honest red). Replace this stub body with
// the real implementation of the declared contract to make the test
// pass.
// Declared parameters: purchaserequest: PurchaseRequest (non-existent entity types render as Object? until implemented)
//
library;

// IMPLEMENTED (spec 002-subscription-error-vocabulary): the subject drives the
// real implementation over the scriptable ScriptedPurchasePort and returns the
// observable outcome the paired test asserts.

import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart' as subs;
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

/// Subject for behavior U2 — a cancelled purchase leaves the subscription
/// store as a `SubscriptionException`.
Future<Object?> subjectU2(subs.PurchaseRequest request) async {
  final store = PurchaseSubscriptionStore(
    port: ScriptedPurchasePort(failure: PurchaseException.cancelled()),
  );
  try {
    await store.purchase(request);
  } on Object catch (error) {
    return error;
  }
  return null;
}
