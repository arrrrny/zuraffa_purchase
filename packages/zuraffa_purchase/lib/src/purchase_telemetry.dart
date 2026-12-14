import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart';

import 'entitlement_document.dart';

part 'purchase_telemetry.zorphy.dart';

@ZorphyValue()
abstract class $PurchaseUiEntitlementLeaf {
  String get productId;
  EntitlementState get state;
  int? get expiresAt;
  String get label;
}

@ZorphyValue()
abstract class $PurchaseUiScreenDocument {
  String get screenId;
  String get userId;
  List<PurchaseUiEntitlementLeaf> get leaves;
}

@ZorphyValue()
abstract class $PurchaseTelemetryEvent {
  String get name;
  Map<String, Object?> get attributes;
}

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

/// The safe projections of an entitlement document.
///
/// The projection types are Zorphy archetypes (their wire codecs are
/// generated); this extension is the display-safe derivation on top of them.
extension PurchaseTelemetryProjection on EntitlementDocument {
  /// The document a purchase screen renders.
  PurchaseUiScreenDocument toUiScreenDocument() =>
      PurchaseUiScreenDocument.fromTrusted(
        screenId: 'purchase.entitlements',
        userId: userId,
        leaves: [
          for (final entry in entries.values)
            PurchaseUiEntitlementLeaf.fromTrusted(
              productId: entry.productId,
              state: entry.state,
              expiresAt: entry.expiresAt,
              label: entry.state.name,
            ),
        ],
      );

  /// The document's telemetry event: counts and the revision, no payload.
  PurchaseTelemetryEvent toTelemetryEvent() =>
      PurchaseTelemetryEvent.fromTrusted(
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

/// The boundary guard a generated telemetry codec cannot carry.
extension PurchaseTelemetrySafety on PurchaseTelemetryEvent {
  /// The generated wire form, refused when an attribute carries a sensitive
  /// store field at any depth.
  Map<String, Object?> toSafeWire() {
    assertNoSensitiveFields(attributes);
    return toWire();
  }
}

/// The boundary guard a generated UI-document codec cannot carry.
extension PurchaseUiScreenSafety on PurchaseUiScreenDocument {
  /// The generated wire form. The document is built from typed, fixed field
  /// names, so unlike [PurchaseTelemetrySafety] there is no caller-supplied
  /// attribute to refuse; the extension stays so callers never reach
  /// `toWire()` directly.
  Map<String, Object?> toSafeWire() {
    return toWire();
  }
}
