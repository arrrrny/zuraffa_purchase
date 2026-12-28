import 'package:test/test.dart';

import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

/// Smoke test for the bin-only REQ-08 example.
///
/// The example ships no library (it is a runnable bin), so this confirms the
/// example's dependency graph resolves and the interface API is loadable in a
/// test context. The bin's runtime behavior is verified by
/// `dart run bin/zuraffa_purchase_platform_interface_example.dart`
/// (REQ-08 -> ALL CHECKS PASSED) in the hosted CI.
void main() {
  test(
    'platform interface example: dependency API loadable (REQ-08 smoke)',
    () {
      expect(StoreTransactionStatus.purchased, isNotNull);
    },
  );
}
