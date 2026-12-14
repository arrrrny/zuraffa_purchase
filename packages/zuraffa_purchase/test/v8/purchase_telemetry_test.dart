import 'package:test/test.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

void main() {
  test('a nested sensitive field is refused', () {
    expect(
      () => PurchaseTelemetryEvent.fromTrusted(
        name: 'purchase.entitlement.changed',
        attributes: {
          'store': {'receipt': 'store-receipt'},
        },
      ).toSafeWire(),
      throwsArgumentError,
    );
  });

  test('a sensitive field inside a list is refused', () {
    expect(
      () => PurchaseTelemetryEvent.fromTrusted(
        name: 'purchase.entitlement.changed',
        attributes: {
          'payloads': [
            {'purchaseToken': 'token'},
          ],
        },
      ).toSafeWire(),
      throwsArgumentError,
    );
  });

  test('a nested display-safe attribute passes through', () {
    expect(
      PurchaseTelemetryEvent.fromTrusted(
        name: 'purchase.entitlement.changed',
        attributes: {
          'store': {'product': 'pro.monthly'},
        },
      ).toSafeWire(),
      {
        'name': 'purchase.entitlement.changed',
        'attributes': {
          'store': {'product': 'pro.monthly'},
        },
      },
    );
  });

  test('the telemetry names no longer shadow zuraffa_ui', () {
    // The package owns its projection vocabulary: `UiScreenDocument` and
    // `TelemetryEvent` belong to zuraffa_ui, so this package's types carry
    // the Purchase prefix.
    final event = PurchaseTelemetryEvent.fromTrusted(
      name: 'purchase.entitlement.changed',
      attributes: const {},
    );
    expect(event.name, 'purchase.entitlement.changed');
  });
}
