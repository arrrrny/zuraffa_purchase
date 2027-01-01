import 'dart:convert';
import 'dart:io';

import 'package:zorphy_annotation/zorphy_annotation.dart'
    show
        BoundaryErr,
        BoundaryOk,
        FieldViolation,
        ZorphyBoundaryResult,
        ZorphyWireMode;
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show EntitlementState, PurchaseState, StorePurchase;

import 'entitlement_document.dart';
import 'entitlement_projection.dart';
import 'purchase_journal_snapshot.dart';

/// Where a [PurchaseJournal] keeps its state.
abstract class PurchaseJournalStorage {
  /// The persisted snapshot, or null when none exists yet.
  ///
  /// A corrupt payload is a [BoundaryErr], never a raw cast error: the
  /// journal is the restart-safe record of applied transactions, so a read
  /// that cannot be trusted must say so instead of silently starting empty
  /// and re-granting an entitlement.
  Future<ZorphyBoundaryResult<PurchaseJournalSnapshot>?> read();

  /// Persists the snapshot.
  Future<void> write(PurchaseJournalSnapshot snapshot);
}

/// A process-local journal store (tests, ephemeral sessions).
final class InMemoryPurchaseJournalStorage implements PurchaseJournalStorage {
  PurchaseJournalSnapshot? data;

  @override
  Future<ZorphyBoundaryResult<PurchaseJournalSnapshot>?> read() async =>
      data == null ? null : BoundaryOk(data!);

  @override
  Future<void> write(PurchaseJournalSnapshot snapshot) async {
    data = snapshot;
  }
}

/// A JSON-file journal store: the journal survives a process restart.
final class FilePurchaseJournalStorage implements PurchaseJournalStorage {
  FilePurchaseJournalStorage(this.path);

  /// The file the journal is written to.
  final String path;

  @override
  Future<ZorphyBoundaryResult<PurchaseJournalSnapshot>?> read() async {
    final file = File(path);
    if (!await file.exists()) return null;
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (error) {
      // A truncated or hand-edited file is the same contract violation as a
      // wrong shape: report it through the boundary instead of leaking the
      // raw decoder exception past the documented BoundaryErr.
      return BoundaryErr<PurchaseJournalSnapshot>(
        targetType: 'PurchaseJournalSnapshot',
        violations: [
          FieldViolation(
            path: '',
            expected: 'valid JSON',
            actual: error.message,
          ),
        ],
      );
    }
    if (decoded is! Map<String, Object?>) {
      final actual = decoded.runtimeType.toString();
      return BoundaryErr<PurchaseJournalSnapshot>(
        targetType: 'PurchaseJournalSnapshot',
        violations: [
          FieldViolation(path: '', expected: 'object', actual: actual),
        ],
      );
    }
    // Strict: the journal is our own file, so an unknown key is contract
    // drift the boundary must report rather than silently drop.
    return PurchaseJournalSnapshot.fromWire(
      decoded,
      mode: ZorphyWireMode.strict,
    );
  }

  @override
  Future<void> write(PurchaseJournalSnapshot snapshot) async {
    // Write beside the journal and rename over it: a crash or a full disk
    // mid-write then leaves the previous journal intact instead of a
    // truncated file the next open() cannot decode.
    final target = File(path);
    final tmp = File('$path.tmp');
    await tmp.writeAsString(jsonEncode(snapshot.toWire()), flush: true);
    await tmp.rename(target.path);
  }
}

/// The restart-safe record of applied store transactions.
///
/// A terminal transaction id is recorded exactly once: a replayed store
/// transaction (the same purchase delivered again after a restart) is refused
/// instead of granting a second entitlement. A pending transaction is
/// recorded but its id stays open, so the store's later approval of the same
/// deferred transaction is granted rather than refused as a duplicate. The
/// normalized [document] is persisted beside the ids, so a restarted process
/// resumes from the last applied state.
final class PurchaseJournal {
  PurchaseJournal._({
    required this.storage,
    required this.userId,
    required EntitlementDocument document,
    required this._transactionIds,
    int Function()? now,
  }) : _document = document,
       _now = now ?? (() => document.generatedAt);

  /// Opens the journal persisted in [storage] (or a fresh one).
  ///
  /// A snapshot persisted for another account is a [StateError], never silently
  /// adopted.
  static Future<PurchaseJournal> open(
    PurchaseJournalStorage storage, {
    required String userId,
    int Function()? now,
  }) async {
    final stored = await storage.read();
    if (stored == null) {
      return PurchaseJournal._(
        storage: storage,
        userId: userId,
        document: emptyEntitlementDocument(userId, now: now?.call() ?? 0),
        transactionIds: <String>{},
        now: now,
      );
    }
    // A corrupt journal throws here with the boundary's violations named:
    // starting empty would re-grant an already-applied purchase.
    final snapshot = stored.getOrThrow();
    if (snapshot.userId != userId) {
      throw StateError(
        'The persisted purchase journal belongs to a different account: '
        'stored for "${snapshot.userId}", opened as "$userId".',
      );
    }
    return PurchaseJournal._(
      storage: storage,
      userId: userId,
      document: snapshot.document,
      transactionIds: snapshot.transactionIds.toSet(),
      now: now,
    );
  }

  /// The store the journal state is persisted through.
  final PurchaseJournalStorage storage;

  /// The account the journal belongs to.
  final String userId;

  EntitlementDocument _document;
  final Set<String> _transactionIds;
  final int Function() _now;

  /// The latest applied document.
  EntitlementDocument get document => _document;

  /// The transaction ids already applied.
  Set<String> get appliedTransactionIds =>
      Set<String>.unmodifiable(_transactionIds);

  /// Records [purchase] and returns the next document, or null when the
  /// transaction was already applied (a duplicate grants nothing). Only a
  /// terminal grant consumes [StorePurchase.transactionId]: a pending
  /// transaction is recorded, and a later terminal delivery of the same id is
  /// granted instead of refused as a duplicate.
  Future<EntitlementDocument?> record(StorePurchase purchase) async {
    if (_transactionIds.contains(purchase.transactionId)) return null;
    final next = _patchFor(purchase).apply(_document, now: _now());
    // Only a terminal grant consumes the id: a pending transaction is
    // refreshed by a later terminal delivery of the same id (the store
    // re-delivers a deferred transaction's identifier when it is approved).
    // The duplicate early-return above still refuses a repeated terminal
    // grant, because a consumed id is in the set.
    final consumeId = _consumesTransactionId(purchase.state);
    final ids = consumeId
        ? {..._transactionIds, purchase.transactionId}
        : _transactionIds;
    // Commit the in-memory state only after the write lands: a failed write
    // must not consume the transaction id, or the retry is refused as a
    // duplicate and the purchase is lost for good.
    await storage.write(
      PurchaseJournalSnapshot.fromTrusted(
        userId: userId,
        transactionIds: ids.toList()..sort(),
        document: next,
      ),
    );
    if (consumeId) _transactionIds.add(purchase.transactionId);
    _document = next;
    return next;
  }
}

/// Binds the journal to the live projection: a first record patches the
/// projection, a duplicate is a no-op.
final class PurchaseLedger {
  PurchaseLedger({required this.journal, required this.projection});

  /// The restart-safe transaction record.
  final PurchaseJournal journal;

  /// The reactive entitlement state.
  final EntitlementProjection projection;

  /// Applies [purchase] once; returns false for a duplicate.
  Future<bool> record(StorePurchase purchase) async {
    final next = await journal.record(purchase);
    if (next == null) return false;
    projection.apply(_patchFor(purchase));
    return true;
  }
}

/// Whether a purchase state grants a terminal entitlement that must never
/// be applied twice for one transaction id. A pending transaction is
/// recorded but its id stays open: the store re-delivers the same id when
/// the deferral is approved.
bool _consumesTransactionId(PurchaseState state) => switch (state) {
  PurchaseState.purchased ||
  PurchaseState.restored ||
  PurchaseState.expired ||
  PurchaseState.revoked => true,
  PurchaseState.pending ||
  PurchaseState.cancelled ||
  PurchaseState.failed => false,
};

EntitlementPatch _patchFor(StorePurchase purchase) => GrantEntitlement(
  productId: purchase.productId,
  state: _entitlementState(purchase.state),
  grantedAt: purchase.purchasedAt,
  expiresAt: purchase.expiresAt,
);

EntitlementState _entitlementState(PurchaseState state) => switch (state) {
  PurchaseState.purchased => EntitlementState.active,
  PurchaseState.restored => EntitlementState.active,
  PurchaseState.pending => EntitlementState.pending,
  PurchaseState.expired => EntitlementState.expired,
  PurchaseState.revoked => EntitlementState.revoked,
  // A cancelled or failed store transaction grants nothing that gates.
  PurchaseState.cancelled => EntitlementState.pending,
  PurchaseState.failed => EntitlementState.pending,
};
