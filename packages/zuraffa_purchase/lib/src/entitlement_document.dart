import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart';

part 'entitlement_document.zorphy.dart';

@ZorphyValue()
abstract class $EntitlementEntry {
  String get productId;
  EntitlementState get state;
  int get grantedAt;
  int? get expiresAt;
}

@ZorphyValue()
abstract class $EntitlementDocument {
  String get userId;
  int get revision;
  int get generatedAt;
  Map<String, EntitlementEntry> get entries;
}

/// The field of an entitlement a UI leaf is subscribed to.
///
/// A leaf is the smallest observable unit: the presence of an entitlement for
/// a product, or one of its scalar fields. A patch that does not change a
/// leaf never wakes its subscribers.
enum EntitlementField { presence, state, grantedAt, expiresAt }

/// The identity of one subscribed UI leaf.
final class EntitlementLeaf {
  /// The store product the leaf belongs to.
  final String productId;

  /// The field the leaf observes.
  final EntitlementField field;

  const EntitlementLeaf(this.productId, this.field);

  @override
  bool operator ==(Object other) =>
      other is EntitlementLeaf &&
      other.productId == productId &&
      other.field == field;

  @override
  int get hashCode => Object.hash(productId, field);

  @override
  String toString() => 'EntitlementLeaf($productId.${field.name})';
}

/// A typed change to an [EntitlementDocument].
sealed class EntitlementPatch {
  const EntitlementPatch();

  /// Applies this patch to [document].
  EntitlementDocument apply(EntitlementDocument document, {int? now}) =>
      document.apply(this, now: now);
}

/// Grants (or refreshes) the entitlement of one product.
final class GrantEntitlement extends EntitlementPatch {
  final String productId;
  final EntitlementState state;
  final int grantedAt;
  final int? expiresAt;

  const GrantEntitlement({
    required this.productId,
    this.state = EntitlementState.active,
    required this.grantedAt,
    this.expiresAt,
  });
}

/// Revokes the entitlement of one product.
final class RevokeEntitlement extends EntitlementPatch {
  final String productId;

  const RevokeEntitlement({required this.productId});
}

/// Expires the entitlement of one product.
final class ExpireEntitlement extends EntitlementPatch {
  final String productId;

  const ExpireEntitlement({required this.productId});
}

/// Replays a set of entitlements (a restore).
final class RestoreEntitlements extends EntitlementPatch {
  final List<EntitlementEntry> entries;

  const RestoreEntitlements(this.entries);
}

/// An empty document for [userId].
///
/// A top-level function rather than a constructor: the document's members are
/// generated from its archetype, and a static factory cannot be added to a
/// generated class from outside it.
EntitlementDocument emptyEntitlementDocument(String userId, {int now = 0}) =>
    EntitlementDocument.fromTrusted(
      userId: userId,
      revision: 0,
      generatedAt: now,
      entries: const {},
    );

/// The behavior of an entitlement document: patching, leaf reads and the
/// change set a projection subscribes to.
///
/// The wire codec and `copyWith` are generated (see the archetype part); this
/// extension carries only what an archetype cannot express.
extension EntitlementDocumentDomain on EntitlementDocument {
  /// The entitlement of [productId], or null when the user holds none.
  EntitlementEntry? entryFor(String productId) => entries[productId];

  /// Whether [productId] currently gates as held (active or grace).
  bool grants(String productId) {
    final entry = entries[productId];
    return entry != null &&
        (entry.state == EntitlementState.active ||
            entry.state == EntitlementState.gracePeriod);
  }

  /// The current value of [leaf].
  Object? leafValue(EntitlementLeaf leaf) {
    final entry = entries[leaf.productId];
    return switch (leaf.field) {
      EntitlementField.presence => entry != null,
      EntitlementField.state => entry?.state,
      EntitlementField.grantedAt => entry?.grantedAt,
      EntitlementField.expiresAt => entry?.expiresAt,
    };
  }

  /// Applies [patch]; an unchanged document is returned as-is (no revision
  /// bump, no leaf to notify).
  EntitlementDocument apply(EntitlementPatch patch, {int? now}) {
    final next = Map<String, EntitlementEntry>.of(entries);
    var changed = false;

    void put(EntitlementEntry entry) {
      if (next[entry.productId] == entry) return;
      next[entry.productId] = entry;
      changed = true;
    }

    switch (patch) {
      case GrantEntitlement():
        put(
          EntitlementEntry.fromTrusted(
            productId: patch.productId,
            state: patch.state,
            grantedAt: patch.grantedAt,
            expiresAt: patch.expiresAt,
          ),
        );
      case RevokeEntitlement():
        final current = next[patch.productId];
        if (current != null) {
          put(current.copyWith(state: EntitlementState.revoked));
        }
      case ExpireEntitlement():
        final current = next[patch.productId];
        if (current != null) {
          put(current.copyWith(state: EntitlementState.expired));
        }
      case RestoreEntitlements():
        for (final entry in patch.entries) {
          put(entry);
        }
    }

    if (!changed) return this;
    return EntitlementDocument.fromTrusted(
      userId: userId,
      revision: revision + 1,
      generatedAt: now ?? generatedAt,
      // Canonical product order is established here, by apply(): equality
      // ignores entry order, so two equal documents are byte-identical on
      // the wire only when both went through apply(). A document built by
      // fromWire or copyWith(entries: ...) keeps the caller's order.
      entries: _canonicalEntries(next),
    );
  }

  /// The leaves whose value differs between [before] and this document.
  Set<EntitlementLeaf> changedLeavesFrom(EntitlementDocument before) {
    final changed = <EntitlementLeaf>{};
    final products = {...before.entries.keys, ...entries.keys};
    for (final productId in products) {
      final old = before.entries[productId];
      final current = entries[productId];
      if ((old == null) != (current == null)) {
        // The whole entry appeared or disappeared: every field of it is a
        // change, so a subscriber of any field wakes exactly once.
        for (final field in EntitlementField.values) {
          changed.add(EntitlementLeaf(productId, field));
        }
        continue;
      }
      if (old == null || current == null) continue;
      if (old.state != current.state) {
        changed.add(EntitlementLeaf(productId, EntitlementField.state));
      }
      if (old.grantedAt != current.grantedAt) {
        changed.add(EntitlementLeaf(productId, EntitlementField.grantedAt));
      }
      if (old.expiresAt != current.expiresAt) {
        changed.add(EntitlementLeaf(productId, EntitlementField.expiresAt));
      }
    }
    return changed;
  }
}

Map<String, EntitlementEntry> _canonicalEntries(
  Map<String, EntitlementEntry> byProduct,
) => {
  for (final productId in byProduct.keys.toList()..sort())
    productId: byProduct[productId]!,
};
