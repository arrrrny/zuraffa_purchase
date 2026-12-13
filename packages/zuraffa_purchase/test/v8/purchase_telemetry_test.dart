import 'package:test/test.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

void main() {
  test('a nested sensitive field is refused', () {
    expect(
      () => const TelemetryEvent(
        name: 'purchase.entitlement.changed',
        attributes: {
          'store': {'receipt': 'store-receipt'},
        },
      ).toWire(),
      throwsArgumentError,
    );
  });

  test('a sensitive field inside a list is refused', () {
    expect(
      () => const TelemetryEvent(
        name: 'purchase.entitlement.changed',
        attributes: {
          'payloads': [
            {'purchaseToken': 'token'},
          ],
        },
      ).toWire(),
      throwsArgumentError,
    );
  });

  test('a nested display-safe attribute passes through', () {
    expect(
      const TelemetryEvent(
        name: 'purchase.entitlement.changed',
        attributes: {
          'store': {'product': 'pro.monthly'},
        },
      ).toWire(),
      {
        'name': 'purchase.entitlement.changed',
        'attributes': {
          'store': {'product': 'pro.monthly'},
        },
      },
    );
  });
}
