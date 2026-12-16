// GENERATED STUB — `zfa tdd gen U12` (spec 044-test-tdd-generation
// + issue #1259 contract derivation).
//
// behavior_id: U12
// source_criterion: FR-012, PurchaseException.code
// description: Store failures MUST surface as the typed `PurchaseException`
//
// CONTRACT-DERIVED SUBJECT (issue #1259): the signature below is
// derived from the spec's declared Layer Contract:
//
//     code() -> String
//
// The declared request and result types are preserved above: every
// declared type exists on disk and renders verbatim, import included —
// implement the body, never the signature. This is a MINIMAL
// COMPILABLE STUB: it does NOT satisfy the behavior — the paired test
// fails on first execution (honest red). Replace this stub body with
// the real implementation of the declared contract to make the test
// pass.
//
// The subject name is derived from the behavior id and is deliberately
// snake_cased — the generator KNOWS the name it emits, so the lint its
// shape provably trips is suppressed here rather than renaming the
// contract surface (issue #1035).
// ignore_for_file: non_constant_identifier_names
library;

// IMPLEMENTED (spec 001-purchase-store): the subject drives the real
// implementation over the scriptable RecordingStoreApi and returns the
// observable outcome the paired test asserts.

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

/// Subject for behavior U12 — the typed failure taxonomy.
Future<List<AppFailure>> subject_u12() async {
  final failures = <AppFailure>[
    AppFailure.cancelled(message: 'cancelled', code: 'cancelled'),
    AppFailure.notFound(
      message: 'product unavailable',
      code: 'product_unavailable',
    ),
    AppFailure.network(
      message: 'the store is unreachable',
      code: 'store_unavailable',
    ),
    AppFailure.network(
      message: 'the store is unavailable',
      code: 'store_unavailable',
    ),
    AppFailure.unexpected(message: 'pending', code: 'pending'),
  ];

  final store = RecordingStoreApi();
  final result = await PurchaseService(port: StoreApiPurchasePort(store: store))
      .purchase(
        const PurchaseIntent(productId: 'ghost.product'),
        ZfaContext.root(),
      );
  final raised = result.errorOrNull;
  if (raised != null) {
    failures.add(raised);
  }
  return failures;
}
