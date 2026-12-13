import 'dart:async';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show Entitlement;

import 'entitlement_document.dart';

/// A subscription to one [EntitlementLeaf].
///
/// [changes] is a single-subscription stream: the first listener receives the
/// current value, and every later event is a value the leaf actually
/// changed to.
final class EntitlementLeafHandle {
  EntitlementLeafHandle._(this.leaf, Object? value) : _value = value {
    _controller.onListen = () {
      if (_value != null || _hasValue) _controller.add(_value);
    };
  }

  /// The leaf this handle observes.
  final EntitlementLeaf leaf;

  final StreamController<Object?> _controller = StreamController<Object?>();

  Object? _value;
  bool _hasValue = true;

  /// The latest value of the leaf.
  Object? get value => _value;

  /// The values of the leaf, starting with the current one.
  Stream<Object?> get changes => _controller.stream;

  void _emit(Object? value) {
    _value = value;
    _hasValue = true;
    if (!_controller.isClosed) _controller.add(value);
  }

  /// Ends the subscription.
  Future<void> close() => _controller.close();
}

/// The reactive entitlement state over a [ZfaStore] backend.
///
/// Every applied patch is written to the store as a normalized
/// `zuraffa_subscriptions` [Entitlement] row, and only the leaves whose value
/// changed are pushed to their [watch] handles. A leaf nobody subscribed to is
/// never driven.
final class EntitlementProjection {
  EntitlementProjection({
    required this.store,
    required EntitlementDocument initial,
    int Function()? now,
  }) : _document = initial,
       _now = now ?? (() => initial.generatedAt) {
    for (final entry in initial.entries.values) {
      _persist(initial.userId, entry);
    }
  }

  /// The store the entitlement rows are persisted through.
  final ZfaStore store;
  final int Function() _now;
  final Map<EntitlementLeaf, EntitlementLeafHandle> _handles =
      <EntitlementLeaf, EntitlementLeafHandle>{};
  EntitlementDocument _document;

  /// The current document.
  EntitlementDocument get document => _document;

  /// Applies [patch], persists the changed rows and notifies exactly the
  /// leaves it changed.
  EntitlementDocument apply(EntitlementPatch patch) {
    final before = _document;
    final next = before.apply(patch, now: _now());
    if (identical(next, before)) return before;

    for (final entry in next.entries.values) {
      _persist(next.userId, entry);
    }
    _document = next;
    for (final leaf in next.changedLeavesFrom(before)) {
      _handles[leaf]?._emit(next.leafValue(leaf));
    }
    return next;
  }

  /// Subscribes to [leaf]: the returned handle replays its current value and
  /// then emits only changes of that leaf.
  EntitlementLeafHandle watch(EntitlementLeaf leaf) => _handles.putIfAbsent(
    leaf,
    () => EntitlementLeafHandle._(leaf, _document.leafValue(leaf)),
  );

  /// Releases every open leaf subscription.
  Future<void> dispose() async {
    final handles = _handles.values.toList();
    _handles.clear();
    for (final handle in handles) {
      await handle.close();
    }
  }

  void _persist(String userId, EntitlementEntry entry) {
    store.upsert<Entitlement>(
      Entitlement.descriptor,
      Entitlement.fromTrusted(
        id: 'ent-${entry.productId}',
        userId: userId,
        productId: entry.productId,
        state: entry.state,
        grantedAt: entry.grantedAt,
        expiresAt: entry.expiresAt,
      ),
    );
  }
}
