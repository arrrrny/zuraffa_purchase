// GENERATED STUB — `zfa tdd gen U3` (spec 044-test-tdd-generation
// + issue #1259 contract derivation).
//
// behavior_id: U3
// source_criterion: FR-003, PurchaseSubscriptionStore.restore
// description: `PurchaseSubscriptionStore.restore()` MUST surface a
//
// CONTRACT-DERIVED SUBJECT (issue #1259): the signature below is
// derived from the spec's declared Layer Contract:
//
//     restore() -> List<StorePurchase>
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
//
library;

// IMPLEMENTED (spec 002-subscription-error-vocabulary): the subject drives the
// real implementation over the scriptable ScriptedPurchasePort and returns the
// observable outcome the paired test asserts.

import 'package:zuraffa_purchase/zuraffa_purchase.dart';

/// Subject for behavior U3 — a restore that fails leaves the subscription
/// store as a `SubscriptionException`.
Future<Object?> subjectU3() async {
  final store = PurchaseSubscriptionStore(
    port: ScriptedPurchasePort(
      failure: PurchaseException.storeUnavailable(
        'the store refused to replay',
      ),
    ),
  );
  try {
    await store.restore();
  } on Object catch (error) {
    return error;
  }
  return null;
}
