// GENERATED TEST — `zfa tdd gen U13` (spec 044-test-tdd-generation).
//
// behavior_id: U13
// source_criterion: FR-013, CompositionRoot.registerPurchaseDependencies
// kind: unit
// description: The composition root `registerPurchaseDependencies` MUST register the
//
// This test asserts the observable behavior described above. It is
// "honest red" on first execution: the paired subject at
// `package:zuraffa_purchase/tdd/001-purchase-store/u13_subject.dart` is unimplemented, so the test fails through an
// assertion (not an uncaught error, compile/load error, skip, or
// placeholder). Replace the subject's
// stub body with real implementation to make this test pass.
library;

import 'package:test/test.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase/tdd/001-purchase-store/u13_subject.dart'
    as subject;

void main() {
  group('U13 (FR-013, CompositionRoot.registerPurchaseDependencies)', () {
    test('U13 — The composition root `registerPurchaseDependencies` MUST register the', () async {
      final module = subject.subject_u13();
      expect(module.id, 'zuraffa_purchase');
      expect(module.service, isA<PurchaseService>());
      expect(module.subscriptionStore, isA<PurchaseStoreAdapter>());
      expect(
        identical(module.service, module.service),
        isTrue,
        reason: 'the service is a stable singleton on the module',
      );
      expect(
        identical(module.subscriptionStore, module.subscriptionStore),
        isTrue,
        reason: 'the v8 store adapter is stable',
      );

      final port = StoreApiPurchasePort(store: RecordingStoreApi());
      final injected = subject.subject_u13(port: port);
      expect(
        identical(injected.port, port),
        isTrue,
        reason: 'an injected port is honored',
      );
    });
  });
}
