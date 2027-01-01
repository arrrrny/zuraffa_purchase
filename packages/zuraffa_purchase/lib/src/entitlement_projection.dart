import 'dart:async';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show Entitlement;

import 'entitlement_document.dart';

/// A subscription to one [EntitlementLeaf].
///
/// [changes] is a single-subscription stream: the first listener receives the
/// current value, and every later event is a value the leaf actually
/// changed to. Each [EntitlementProjection.watch] call returns its own handle,
/// so several consumers of the same leaf never share a stream.
final class EntitlementLeafHandle {
  EntitlementLeafHandle._(this.leaf, Object? value, this._onClose)
    : _value = value {
    _controller.onListen = () => _controller.add(_value);
  }

  /// The leaf this handle observes.
  final EntitlementLeaf leaf;

  final StreamController<Object?> _controller = StreamController<Object?>();
  final Future<void> Function(EntitlementLeafHandle handle) _onClose;

  Object? _value;
  bool _closed = false;

  /// The latest value of the leaf.
  Object? get value => _value;

  /// The values of the leaf, starting with the current one.
  Stream<Object?> get changes => _controller.stream;

  void _emit(Object? value) {
    _value = value;
    // A single-subscription controller buffers an add made before anyone
    // listens; onListen then replays _value once, so buffering here would
    // deliver that change twice.
    if (!_closed && _controller.hasListener) _controller.add(value);
  }

  /// Ends the subscription.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await _onClose(this);
    } finally {
      // A single-subscription controller's close() future completes only
      // once a listener has been handed the done event. A handle that was
      // watched but never listened to (or whose listener was cancelled) has
      // no such listener, so awaiting close() here would hang dispose().
      final closing = _controller.close();
      if (_controller.hasListener) {
        await closing;
      }
    }
  }
}

/// The reactive entitlement state over a [ZfaStore] backend.
///
/// Every applied patch is written to the store as a normalized
/// `zuraffa_subscriptions` [Entitlement] row keyed
/// `ent-<userId>-<productId>`, so accounts sharing a store keep separate rows;
/// only the leaves whose value changed are pushed to their [watch] handles. A
/// leaf nobody subscribed to is never driven.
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
  final Map<EntitlementLeaf, Set<EntitlementLeafHandle>> _handles =
      <EntitlementLeaf, Set<EntitlementLeafHandle>>{};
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
      for (final handle in _handles[leaf] ?? const <EntitlementLeafHandle>{}) {
        handle._emit(next.leafValue(leaf));
      }
    }
    return next;
  }

  /// Subscribes to [leaf]: the returned handle replays its current value and
  /// then emits only changes of that leaf. Every call returns a fresh handle.
  EntitlementLeafHandle watch(EntitlementLeaf leaf) {
    final handle = EntitlementLeafHandle._(
      leaf,
      _document.leafValue(leaf),
      _release,
    );
    (_handles[leaf] ??= <EntitlementLeafHandle>{}).add(handle);
    return handle;
  }

  Future<void> _release(EntitlementLeafHandle handle) async {
    final handles = _handles[handle.leaf];
    if (handles == null) return;
    if ((handles..remove(handle)).isEmpty) _handles.remove(handle.leaf);
  }

  /// Releases every open leaf subscription.
  Future<void> dispose() async {
    final handles = [for (final set in _handles.values) ...set];
    _handles.clear();
    for (final handle in handles) {
      await handle.close();
    }
  }

  void _persist(String userId, EntitlementEntry entry) {
    store.upsert<Entitlement>(
      Entitlement.descriptor,
      Entitlement.fromTrusted(
        id: 'ent-$userId-${entry.productId}',
        userId: userId,
        productId: entry.productId,
        state: entry.state,
        grantedAt: entry.grantedAt,
        expiresAt: entry.expiresAt,
      ),
    );
  }
}
