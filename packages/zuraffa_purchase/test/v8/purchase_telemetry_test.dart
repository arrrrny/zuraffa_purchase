import 'package:test/test.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show EntitlementState;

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

  test('the UI projection renders display-safe leaves', () {
    final document = emptyEntitlementDocument('user-1').apply(
      const GrantEntitlement(
        productId: 'pro.monthly',
        grantedAt: 1000,
        expiresAt: 5000,
      ),
    );

    expect(document.toUiScreenDocument().toWire(), {
      'screenId': 'purchase.entitlements',
      'userId': 'user-1',
      'leaves': [
        {
          'productId': 'pro.monthly',
          'state': 'active',
          'expiresAt': 5000,
          'label': 'active',
        },
      ],
    });
  });

  test('the refusal names the field, the parameter and the boundary', () {
    try {
      PurchaseTelemetryEvent.fromTrusted(
        name: 'purchase.entitlement.changed',
        attributes: {'receipt': 'store-receipt'},
      ).toSafeWire();
      fail('expected the sensitive-field refusal');
    } on ArgumentError catch (error) {
      expect(error.invalidValue, 'receipt');
      expect(error.name, 'fields');
      expect(
        error.message,
        'a sensitive store field must not cross the UI/telemetry boundary',
      );
    }
  });

  test('a custom screen id is carried on the wire', () {
    final screen = PurchaseUiScreenDocument.fromTrusted(
      screenId: 'purchase.checkout',
      userId: 'user-1',
      leaves: [
        PurchaseUiEntitlementLeaf.fromTrusted(
          productId: 'pro.monthly',
          state: EntitlementState.active,
          label: 'monthly',
        ),
      ],
    );

    final wire = screen.toSafeWire();
    expect(wire['screenId'], 'purchase.checkout');
    expect((wire['leaves']! as List).single, {
      'productId': 'pro.monthly',
      'state': 'active',
      'label': 'monthly',
    });
  });

  test('the telemetry projection carries counts, not payloads', () {
    final document = emptyEntitlementDocument('user-1')
        .apply(const GrantEntitlement(productId: 'pro.monthly', grantedAt: 1))
        .apply(
          const GrantEntitlement(
            productId: 'pro.yearly',
            state: EntitlementState.expired,
            grantedAt: 2,
          ),
        )
        .apply(const GrantEntitlement(productId: 'pro.weekly', grantedAt: 3));

    expect(document.toTelemetryEvent().toWire(), {
      'name': 'purchase.entitlement.changed',
      'attributes': {
        'userId': 'user-1',
        'revision': 3,
        'products': 3,
        'active': 2,
      },
    });
  });
}
