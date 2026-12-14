import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show Entitlement, EntitlementState, PurchaseState, StorePurchase;

void main() {
  const purchase = StorePurchase(
    transactionId: 'tx-1',
    productId: 'pro.monthly',
    state: PurchaseState.purchased,
    purchasedAt: 1000,
    expiresAt: 2000,
  );

  test('a transaction survives restart and is never applied twice', () async {
    final dir = await Directory.systemTemp.createTemp('issue-11-journal-');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/journal.json';

    final first = await PurchaseJournal.open(
      FilePurchaseJournalStorage(path),
      userId: 'user-1',
    );
    expect(await first.record(purchase), isNotNull);
    expect(
      await first.record(purchase),
      isNull,
      reason: 'a duplicate within one run grants nothing',
    );

    final second = await PurchaseJournal.open(
      FilePurchaseJournalStorage(path),
      userId: 'user-1',
    );
    expect(second.appliedTransactionIds, contains('tx-1'));
    expect(
      await second.record(purchase),
      isNull,
      reason: 'a duplicate after restart grants nothing',
    );
    expect(second.document.entries.keys, ['pro.monthly']);
    expect(second.document.revision, 1);
  });

  test('the ledger patches the projection only on the first record', () async {
    final registry = ZfaTypeRegistry()..register(Entitlement.descriptor);
    final storage = InMemoryPurchaseJournalStorage();
    final journal = await PurchaseJournal.open(storage, userId: 'user-1');
    final projection = EntitlementProjection(
      store: ZfaStore(registry: registry),
      initial: journal.document,
    );
    final ledger = PurchaseLedger(journal: journal, projection: projection);

    expect(await ledger.record(purchase), isTrue);
    expect(await ledger.record(purchase), isFalse);
    expect(projection.document.revision, 1);
    expect(projection.document.entries.keys, ['pro.monthly']);
  });

  test('the journal is normalized JSON on disk', () async {
    final dir = await Directory.systemTemp.createTemp('issue-11-journal-');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/journal.json';
    final journal = await PurchaseJournal.open(
      FilePurchaseJournalStorage(path),
      userId: 'user-1',
    );
    await journal.record(purchase);

    final raw = await File(path).readAsString();
    expect(raw, contains('"transactionIds"'));
    expect(raw, contains('tx-1'));
    expect(raw, isNot(contains('receipt')));
    expect(
      await File('$path.tmp').exists(),
      isFalse,
      reason: 'the journal is renamed into place, not left half-written',
    );
  });

  test('a failed write does not consume the transaction id', () async {
    final storage = _FlakyJournalStorage();
    final journal = await PurchaseJournal.open(storage, userId: 'user-1');

    await expectLater(
      journal.record(purchase),
      throwsA(isA<FileSystemException>()),
    );
    expect(journal.appliedTransactionIds, isEmpty);
    expect(journal.document.entries, isEmpty);

    final retried = await journal.record(purchase);
    expect(retried, isNotNull, reason: 'the retry is not a duplicate');
    expect(storage.data!['transactionIds'], ['tx-1']);
    expect(journal.appliedTransactionIds, contains('tx-1'));
    expect(journal.document.entries.keys, ['pro.monthly']);
  });
  test('every store state maps onto an entitlement state', () async {
    final journal = await PurchaseJournal.open(
      InMemoryPurchaseJournalStorage(),
      userId: 'user-1',
    );

    Future<EntitlementState?> record(PurchaseState state, String id) async =>
        (await journal.record(
          StorePurchase(
            transactionId: id,
            productId: 'pro.$id',
            state: state,
            purchasedAt: 1,
          ),
        ))?.entries['pro.$id']?.state;

    expect(
      await record(PurchaseState.expired, 'expired'),
      EntitlementState.expired,
    );
    expect(
      await record(PurchaseState.revoked, 'revoked'),
      EntitlementState.revoked,
    );
    expect(
      await record(PurchaseState.cancelled, 'cancelled'),
      EntitlementState.pending,
    );
    expect(
      await record(PurchaseState.failed, 'failed'),
      EntitlementState.pending,
    );
  });
}

/// A storage whose first write fails, then succeeds.
final class _FlakyJournalStorage implements PurchaseJournalStorage {
  Map<String, Object?>? data;
  int _writes = 0;

  @override
  Future<Map<String, Object?>?> read() async =>
      data == null ? null : Map<String, Object?>.of(data!);

  @override
  Future<void> write(Map<String, Object?> data) async {
    if (++_writes == 1) throw const FileSystemException('disk full');
    this.data = Map<String, Object?>.of(data);
  }
}
