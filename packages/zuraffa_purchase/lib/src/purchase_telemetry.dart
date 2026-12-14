import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show EntitlementState;

import 'entitlement_document.dart';

/// The field names a store payload travels under. None of them may cross the
/// UI or telemetry boundary.
///
/// The receipt, the verification data, the signature and the purchase token
/// are the server's business: they belong in the store transaction the
/// verification call consumes, never in a rendered document or a metric.
const sensitiveFieldNames = <String>{
  'receipt',
  'receiptData',
  'serverVerificationData',
  'verificationData',
  'signature',
  'purchaseToken',
  'transactionSecret',
  'storePayload',
};

/// Throws when [fields] carries a sensitive store field at any depth.
void assertNoSensitiveFields(Object? fields) {
  if (fields is Map) {
    for (final entry in fields.entries) {
      if (sensitiveFieldNames.contains(entry.key)) {
        throw ArgumentError.value(
          entry.key,
          'fields',
          'a sensitive store field must not cross the UI/telemetry boundary',
        );
      }
      assertNoSensitiveFields(entry.value);
    }
  } else if (fields is Iterable) {
    for (final value in fields) {
      assertNoSensitiveFields(value);
    }
  }
}

/// One display-safe entitlement leaf of a [UiScreenDocument].
final class UiEntitlementLeaf {
  final String productId;
  final EntitlementState state;
  final int? expiresAt;
  final String label;

  const UiEntitlementLeaf({
    required this.productId,
    required this.state,
    this.expiresAt,
    required this.label,
  });

  Map<String, Object?> toWire() {
    final wire = <String, Object?>{
      'productId': productId,
      'state': state.name,
      'expiresAt': expiresAt,
      'label': label,
    };
    // Nothing here is caller-supplied under a caller-chosen key: every field
    // is a typed value under a fixed, display-safe name, so there is no
    // payload for the sensitive-field check to catch. The check lives on the
    // telemetry event, where the attributes map is caller-supplied.
    return wire;
  }
}

/// The display-safe document a purchase screen renders.
///
/// It is a projection, not the domain record: it carries the entitlement
/// leaves a screen shows and nothing of the store's payload.
final class UiScreenDocument {
  final String screenId;
  final String userId;
  final List<UiEntitlementLeaf> leaves;

  const UiScreenDocument({
    this.screenId = 'purchase.entitlements',
    required this.userId,
    required this.leaves,
  });

  Map<String, Object?> toWire() {
    final wire = <String, Object?>{
      'screenId': screenId,
      'userId': userId,
      'leaves': [for (final leaf in leaves) leaf.toWire()],
    };
    return wire;
  }
}

/// A display-safe telemetry event.
final class TelemetryEvent {
  final String name;
  final Map<String, Object?> attributes;

  const TelemetryEvent({required this.name, this.attributes = const {}});

  Map<String, Object?> toWire() {
    assertNoSensitiveFields(attributes);
    return {'name': name, 'attributes': attributes};
  }
}

/// The safe projections of an entitlement document.
extension EntitlementDocumentProjection on EntitlementDocument {
  /// The document a purchase screen renders.
  UiScreenDocument toUiScreenDocument() => UiScreenDocument(
    userId: userId,
    leaves: [
      for (final entry in entries.values)
        UiEntitlementLeaf(
          productId: entry.productId,
          state: entry.state,
          expiresAt: entry.expiresAt,
          label: entry.state.name,
        ),
    ],
  );

  /// The document's telemetry event: counts and the revision, no payload.
  TelemetryEvent toTelemetryEvent() => TelemetryEvent(
    name: 'purchase.entitlement.changed',
    attributes: {
      'userId': userId,
      'revision': revision,
      'products': entries.length,
      'active': entries.values
          .where((entry) => entry.state == EntitlementState.active)
          .length,
    },
  );
}
