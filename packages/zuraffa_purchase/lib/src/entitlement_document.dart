import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show EntitlementState;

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

/// One normalized entitlement: the domain facts of a product's entitlement.
///
/// It is deliberately receipt-free: the store's verification payload lives in
/// the store transaction and never in the entitlement document, so nothing
/// serialized from here can leak it.
final class EntitlementEntry {
  /// The store product this entitlement is for.
  final String productId;

  /// The entitlement state.
  final EntitlementState state;

  /// Epoch-ms grant time.
  final int grantedAt;

  /// Epoch-ms expiry, when the entitlement expires.
  final int? expiresAt;

  const EntitlementEntry({
    required this.productId,
    this.state = EntitlementState.active,
    required this.grantedAt,
    this.expiresAt,
  });

  /// A copy with the named fields replaced.
  EntitlementEntry copyWith({
    EntitlementState? state,
    int? grantedAt,
    int? expiresAt,
  }) => EntitlementEntry(
    productId: productId,
    state: state ?? this.state,
    grantedAt: grantedAt ?? this.grantedAt,
    expiresAt: expiresAt ?? this.expiresAt,
  );

  /// The normalized wire form.
  Map<String, Object?> toWire() => {
    'productId': productId,
    'state': state.name,
    'grantedAt': grantedAt,
    'expiresAt': expiresAt,
  };

  /// Reads the normalized wire form.
  factory EntitlementEntry.fromWire(Map<String, Object?> wire) =>
      EntitlementEntry(
        productId: wire['productId']! as String,
        state: EntitlementState.values.byName(wire['state']! as String),
        grantedAt: wire['grantedAt']! as int,
        expiresAt: wire['expiresAt'] as int?,
      );

  @override
  bool operator ==(Object other) =>
      other is EntitlementEntry &&
      other.productId == productId &&
      other.state == state &&
      other.grantedAt == grantedAt &&
      other.expiresAt == expiresAt;

  @override
  int get hashCode => Object.hash(productId, state, grantedAt, expiresAt);

  @override
  String toString() =>
      'EntitlementEntry($productId, ${state.name}, grantedAt: $grantedAt, '
      'expiresAt: $expiresAt)';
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

/// The normalized, serializable entitlement document.
///
/// It is the one shape the entitlement state crosses every boundary in: the
/// projection renders it, the journal persists it, and the UI / telemetry
/// projections derive display-safe views from it. It carries no receipt, no
/// transaction secret and no store payload.
final class EntitlementDocument {
  /// The account the entitlements belong to.
  final String userId;

  /// Monotonic revision, bumped once per applied patch that changed
  /// something.
  final int revision;

  /// Epoch-ms of the last change.
  final int generatedAt;

  /// The entitlements by product id.
  final Map<String, EntitlementEntry> entries;

  const EntitlementDocument.fromTrusted({
    required this.userId,
    required this.revision,
    required this.generatedAt,
    required this.entries,
  });

  /// An empty document for [userId].
  factory EntitlementDocument.empty(String userId, {int now = 0}) =>
      EntitlementDocument.fromTrusted(
        userId: userId,
        revision: 0,
        generatedAt: now,
        entries: const {},
      );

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
          EntitlementEntry(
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
      entries: Map<String, EntitlementEntry>.unmodifiable(next),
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

  /// The normalized wire form: entries are sorted, so two equal documents
  /// serialize to the same bytes.
  Map<String, Object?> toWire() => {
    'userId': userId,
    'revision': revision,
    'generatedAt': generatedAt,
    'entries': {
      for (final productId in entries.keys.toList()..sort())
        productId: entries[productId]!.toWire(),
    },
  };

  /// Reads the normalized wire form.
  factory EntitlementDocument.fromWire(Map<String, Object?> wire) {
    final rawEntries = (wire['entries']! as Map).cast<String, Object?>();
    return EntitlementDocument.fromTrusted(
      userId: wire['userId']! as String,
      revision: wire['revision']! as int,
      generatedAt: wire['generatedAt']! as int,
      entries: Map<String, EntitlementEntry>.unmodifiable({
        for (final entry in rawEntries.entries)
          entry.key: EntitlementEntry.fromWire(
            (entry.value! as Map).cast<String, Object?>(),
          ),
      }),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EntitlementDocument &&
      other.userId == userId &&
      other.revision == revision &&
      other.generatedAt == generatedAt &&
      _mapEquals(other.entries, entries);

  @override
  int get hashCode =>
      Object.hash(userId, revision, generatedAt, entries.length);

  @override
  String toString() =>
      'EntitlementDocument($userId, revision: $revision, '
      'entries: ${entries.keys.toList()})';
}

bool _mapEquals(
  Map<String, EntitlementEntry> a,
  Map<String, EntitlementEntry> b,
) {
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}
