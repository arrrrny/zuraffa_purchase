import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show Entitlement, PurchaseState, StorePurchase;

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
  });
}
