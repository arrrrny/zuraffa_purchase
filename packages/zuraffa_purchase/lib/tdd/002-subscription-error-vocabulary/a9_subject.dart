// GENERATED IMPLEMENTATION — `zfa tdd compose A9` (issue
// #642; spec 052-acceptance-make-composition: the acceptance subject is
// composed against the feature's green / entity-wired unit subjects by a
// generation-pipeline step, never by a wrapper or by hand).
//
// behavior_id: A9
// source_criterion: AC-9
// composed against: U1 (/Users/arrrrny/Developer/zuraffa_purchase/packages/zuraffa_purchase/lib/tdd/002-subscription-error-vocabulary/u1_subject.dart), U2 (/Users/arrrrny/Developer/zuraffa_purchase/packages/zuraffa_purchase/lib/tdd/002-subscription-error-vocabulary/u2_subject.dart), U3 (/Users/arrrrny/Developer/zuraffa_purchase/packages/zuraffa_purchase/lib/tdd/002-subscription-error-vocabulary/u3_subject.dart), U4 (/Users/arrrrny/Developer/zuraffa_purchase/packages/zuraffa_purchase/lib/tdd/002-subscription-error-vocabulary/u4_subject.dart), U5 (/Users/arrrrny/Developer/zuraffa_purchase/packages/zuraffa_purchase/lib/tdd/002-subscription-error-vocabulary/u5_subject.dart), U6 (/Users/arrrrny/Developer/zuraffa_purchase/packages/zuraffa_purchase/lib/tdd/002-subscription-error-vocabulary/u6_subject.dart), U7 (/Users/arrrrny/Developer/zuraffa_purchase/packages/zuraffa_purchase/lib/tdd/002-subscription-error-vocabulary/u7_subject.dart)
// description: the result carries code `store_unavailable` — an unknown failure is an unavailable store, never a success.
//
// This replaces the `zfa tdd gen` stub with the minimal composed
// implementation (spec 047 FR-005): the feature's unit subjects are the
// implementation anchors. An anchor marked [entity-wired] carries only
// the `zfa tdd wire` wiring so far (issue #923) — the composed scenario's
// real green transition lands when those unit subjects are filled with
// business logic in later cycles. Extend the body with real behavior in
// later cycles — the paired test file is immutable (044 ownership).
//
// zfa:tdd: A9:hand — hand step completed before first red certification (issue #1411)
library;

import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart' as subs;

import 'package:zuraffa_purchase/tdd/002-subscription-error-vocabulary/u6_subject.dart'
    as anchor5;

/// Subject for behavior A9, composed against the
/// feature's unit subject anchors by the generation pipeline.
Future<Object?> subjectA9() async {

  return anchor5.subjectU6(
    const subs.PurchaseRequest(productId: 'pro.monthly'),
  );
}
