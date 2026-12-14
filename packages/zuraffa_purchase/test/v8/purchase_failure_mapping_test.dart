import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/src/purchase_failure_mapping.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

void main() {
  group('purchaseFailureToAppFailure', () {
    test('the known codes travel as their own failure kind', () {
      expect(
        purchaseFailureToAppFailure(PurchaseException.cancelled()),
        isA<CancelledFailure>(),
      );
      expect(
        purchaseFailureToAppFailure(
          PurchaseException.productUnavailable('pro.monthly'),
        ),
        isA<NotFoundFailure>(),
      );
      expect(
        purchaseFailureToAppFailure(PurchaseException.storeNotAvailable()),
        isA<NetworkFailure>(),
      );
      expect(
        purchaseFailureToAppFailure(PurchaseException.timeout('slow')),
        isA<TimeoutFailure>(),
      );
      expect(
        purchaseFailureToAppFailure(
          PurchaseException.planChangeUnsupported('no replace'),
        ),
        isA<PolicyDeniedFailure>(),
      );
      expect(
        purchaseFailureToAppFailure(
          PurchaseException.planChangeUnknown('unknown old transaction'),
        ),
        isA<NotFoundFailure>(),
      );
    });

    test('a deferred purchase or a store error is unexpected', () {
      expect(
        purchaseFailureToAppFailure(PurchaseException.pending()),
        isA<UnexpectedFailure>(),
      );
      expect(
        purchaseFailureToAppFailure(PurchaseException.storeError('boom')),
        isA<UnexpectedFailure>(),
      );
    });

    test('an unrecognised code is an unavailable store, never a success', () {
      final failure = purchaseFailureToAppFailure(
        const PurchaseException(
          'native_code',
          'native failure',
          recoverable: false,
        ),
      );

      expect(failure, isA<NetworkFailure>());
      expect(failure.message, 'native failure');
      expect(failure.code, 'native_code');
    });
  });
}
