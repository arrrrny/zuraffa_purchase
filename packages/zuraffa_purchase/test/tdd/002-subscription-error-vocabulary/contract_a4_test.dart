// GENERATED TEST — `zfa tdd gen contract:A4` (issue #1007, contract lane).
//
// behavior_id: contract:A4
// source_criterion: PurchaseSubscriptionStore.finishPurchase
// kind: contract
// description: PurchaseSubscriptionStore.finishPurchase(String) -> void (usecase contract)
//
// CONTRACT TEST (issue #1007): this is NOT an implementation test — it
// proves the implementation at `package:zuraffa_purchase/tdd/002-subscription-error-vocabulary/contract_a4_subject.dart`
// satisfies the DECLARED contract above. The body enumerates the
// contract's cases; every case must hold for the contract to be
// satisfied. While the method is deliberately unimplemented the test
// fails through an assertion and `zfa tdd verify-red` reports BLOCKED
// (never RED): a failing contract test blocks the cycle from proceeding
// to GREEN until the implementation satisfies the contract.
// zfa:tdd: contract:A4:hand — hand step completed before first red certification (issue #1411)
library;

import 'package:test/test.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart' as subs;
import 'package:zuraffa_purchase/tdd/002-subscription-error-vocabulary/contract_a4_subject.dart'
    as subject;

void main() {
  group('contract:A4 (PurchaseSubscriptionStore.finishPurchase)', () {
    test('contract:A4 \u2014 PurchaseSubscriptionStore.finishPurchase(String) -> void (usecase contract)', () async {
      // Case 1 of 2 — exposure: the declared method
      // `PurchaseSubscriptionStore.finishPurchase(dynamic String) -> void` must
      // resolve on the implementation subject. This case proves EXPOSURE
      // only — a tearoff of the declared function type is never null; the
      // invocation and the declared outcome are Case 2 and Case 3 (issue
      // #1751).
      final impl = subject.finishPurchase;
      expect(
        impl,
        isNotNull,
        reason:
            'PurchaseSubscriptionStore.finishPurchase must be exposed on the '
            'implementation subject (exposure only — the declared '
            'outcome is asserted by the return case)',
      );

      // Case 2 of 2 — implementation: invoking the declared
      // method does not throw UnimplementedError. A captured rejection of
      // any other type is a WRONG rejection and fails: the store
      // documents [subs.SubscriptionException] as its rejection (issue
      // #1541), so the rejection path is asserted to that type — not
      // accepted for any Error/Exception it happens to be.
      // The contract seams are async — the store methods return Futures.
      // The sync capture below records a SYNC throw in [_rejection]; when it
      // returned a Future instead, it is awaited here so the Case 2 verdict
      // is computed on the RESOLVED value/error, not the Future wrapper.
      final Object? raw = _captured(() => impl(_arg0()));
      Object? outcome = raw;
      if (raw is Future) {
        try {
          outcome = await raw;
          _rejection = null; // resolved: no rejection
        } catch (error) {
          _rejection = error;
          outcome = error;
        }
      }
      expect(
        outcome,
        isNot(isA<UnimplementedError>()),
        reason:
            'PurchaseSubscriptionStore.finishPurchase is not implemented — the declared '
            'contract is unsatisfied, so the cycle is BLOCKED and cannot '
            'proceed to GREEN (issue #1007)',
      );
      if (_rejection != null) {
        expect(
          _rejection,
          isA<subs.SubscriptionException>(),
          reason:
              'PurchaseSubscriptionStore.finishPurchase rejected with '
              '${_rejection.runtimeType} — the documented rejection is '
              'SubscriptionException (issue #1541)',
        );
      }
      // SCAFFOLD PLACEHOLDERS — the placeholder arguments below (complex-
      // typed or dynamic-typed declared params, issue #1541) throw
      // UnimplementedError with the exact instruction. Replace each
      // placeholder with a representative value for its declared type so
      // this contract test exercises the real invocation:
      //   _arg0() -> a representative `dynamic` value
    });
  });
}

/// The value the captured invocation THREW (null when it returned
/// normally). The Case 2 rejection guard reads this SIGNAL — never the
/// outcome's runtime type, which cannot tell a returned Error/Exception
/// instance from a thrown raw value.
Object? _rejection;

/// Captures ANY error the contract seam invocation can throw (issue
/// #1541) as the assertion's actual value — never an uncaught escape into
/// the runner transcript (an uncaught error graded `runner-error`, never
/// a named verdict). The outcome classes stay split at the assertions:
/// an [UnimplementedError] (the unimplemented seam, or a scaffold
/// placeholder argument) drives the BLOCKED verdict through the Case 2
/// assertion; any OTHER captured error is a WRONG rejection unless it is
/// the documented [subs.SubscriptionException], which Case 2 asserts.
///
/// The thrown value is recorded in `_rejection` (reset per capture) so the
/// Case 2 rejection guard keys on the SIGNAL: a thrown RAW value — neither
/// an Error nor an Exception — is surfaced instead of passing as a return
/// that never happened. The seam may be async and return a [Future]; the
/// test awaits that Future and records a REJECTED future in [_rejection]
/// the same way, so the verdicts see the resolved outcome.
Object? _captured(Object? Function() invoke) {
  _rejection = null;
  try {
    return invoke();
  } on Object catch (error) {
    _rejection = error;
    return error;
  }
}

/// Scaffold placeholder for parameter 0 (declared type
/// `dynamic`). Replace with a representative value.
Object? _arg0() => 'tx-1';
