// GENERATED STUB — `zfa tdd gen U5` (spec 044-test-tdd-generation).
//
// behavior_id: U5
// source_criterion: FR-005, PurchaseService.restore
// description: `PurchaseService.restore()` MUST return every transaction the store
//
// This is a MINIMAL COMPILABLE STUB. It compiles cleanly (FR-011) but
// does NOT satisfy the behavior described above — the paired test will
// fail on first execution with an assertion-level failure (honest red).
// Replace this stub body with real implementation to make the test pass.
//
library;

// IMPLEMENTED (spec 001-purchase-store): the subject drives the real
// implementation over the scriptable RecordingStoreApi and returns the
// observable outcome the paired test asserts.

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

final ZfaContext _testContext = ZfaContext.root();

/// Subject for behavior U5 — the store replays two restored transactions.
Future<List<PurchaseOutcome>> subjectU5() async {
  final store = RecordingStoreApi(
    restoredTransactions: const [
      StoreTransaction(
        transactionId: 'tx-1',
        productId: 'pro.monthly',
        status: StoreTransactionStatus.restored,
        purchasedAt: 1,
      ),
      StoreTransaction(
        transactionId: 'tx-2',
        productId: 'pro.yearly',
        status: StoreTransactionStatus.restored,
        purchasedAt: 2,
      ),
    ],
  );
  return (await PurchaseService(port: StoreApiPurchasePort(store: store))
          .restore(_testContext))
      .getOrElse(() => throw StateError('the restore failed'));
}
