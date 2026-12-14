import 'package:test/test.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show EntitlementState;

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
  test('the UI projection renders display-safe leaves', () {
    final document = EntitlementDocument.empty('user-1').apply(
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
      const TelemetryEvent(
        name: 'purchase.entitlement.changed',
        attributes: {'receipt': 'store-receipt'},
      ).toWire();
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
    const screen = UiScreenDocument(
      screenId: 'purchase.checkout',
      userId: 'user-1',
      leaves: [
        UiEntitlementLeaf(
          productId: 'pro.monthly',
          state: EntitlementState.active,
          label: 'monthly',
        ),
      ],
    );

    final wire = screen.toWire();
    expect(wire['screenId'], 'purchase.checkout');
    expect((wire['leaves']! as List).single, {
      'productId': 'pro.monthly',
      'state': 'active',
      'expiresAt': null,
      'label': 'monthly',
    });
  });

  test('the telemetry projection carries counts, not payloads', () {
    final document = EntitlementDocument.empty('user-1')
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
