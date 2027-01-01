import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

import 'purchase_flow.dart';
import 'storekit_harness.dart';

/// Collects the `CHECK` lines of one verification run.
class VerificationReport {
  VerificationReport({this.onLine});

  /// Receives every line as it is recorded (the XCTest host's `record`).
  final void Function(String line)? onLine;

  final List<String> lines = <String>[];

  int passed = 0;
  int failed = 0;
  int skipped = 0;

  void record(String name, String verdict, [String detail = '']) {
    final line = 'CHECK $name: $verdict${detail.isEmpty ? '' : ' - $detail'}';
    lines.add(line);
    onLine?.call(line);
    debugPrint(line);
  }

  void check(String name, bool ok, [String detail = '']) =>
      record(name, ok ? 'PASS' : 'FAIL', detail);

  void skip(String name, String why) {
    skipped++;
    record(name, 'SKIP', why);
  }

  String get summary =>
      'VERIFY SUMMARY: $passed passed, $failed failed, $skipped skipped';
}

/// The StoreKit-backed verification of one platform's composition root.
///
/// It runs the acceptance set of arrrrny/zuraffa_purchase#25 against the real
/// StoreKit test store of the simulator: launch, pending to purchased,
/// restore, finish, cancelled, and the relaunch replay of an unfinished
/// transaction. Every observation comes from the family's own
/// `PurchaseOutcome` / `PurchaseException`, never from the harness.
class Verification {
  Verification({
    required this.flow,
    required this.harness,
    required this.productId,
    required this.replays,
    void Function(String line)? onLine,
  }) {
    report = VerificationReport(onLine: onLine);
  }

  final PurchaseFlow flow;
  final StoreKitHarness harness;
  final String productId;

  /// Every transaction the store's stream delivered since launch, captured
  /// by a listener that was subscribed before the module was composed (the
  /// real app's eager registration does the same).
  final List<StoreTransaction> replays;

  late final VerificationReport report;

  /// The first launch: every flow except the relaunch replay.
  ///
  /// The summary is recorded even when a step throws something the flow
  /// does not model: the XCTest host stops on it instead of waiting out its
  /// deadline, and the report carries the error.
  Future<void> runFirstLaunch() async {
    try {
      if (!harness.available) {
        report.skip(
          'StoreKit test session',
          'no StoreKit harness on this host (storekit=${_platform()})',
        );
      } else {
        await harness.clearTransactions();
      }

      final List<CatalogProduct> products;
      try {
        products = await flow.loadProducts();
      } on Object catch (error) {
        report.check('catalog', false, '$error');
        return;
      }
      report.check(
        'catalog',
        products.isNotEmpty,
        'products=${products.length}',
      );

      if (harness.available) {
        // Cancelled first, against a clean store: a purchase left unfinished
        // by the Ask-to-Buy flow makes the store refuse the next one with
        // `storekit_duplicate_product_object`.
        await _cancelFlow();
        await _askToBuyFlow();
      } else {
        report.skip('pending -> purchased', 'requires the StoreKit harness');
        report.skip('cancelled', 'requires the StoreKit harness');
      }

      await _seedReplay();
    } finally {
      _summary();
    }
  }

  /// The relaunch: the unfinished transaction from the first launch replays.
  ///
  /// The summary is recorded even when a step throws something the flow does
  /// not model: the XCTest host stops on it instead of waiting out its
  /// deadline.
  Future<void> runRelaunch() async {
    try {
      await _runRelaunch();
    } finally {
      _summary();
    }
  }

  Future<void> _runRelaunch() async {
    final replayed = await _waitForReplay();
    var transactionId = replayed?.transactionId;
    final store = await harness.allTransactions();
    report.record(
      'relaunch store listing',
      'INFO',
      store.isEmpty
          ? 'empty'
          : store
                .map((t) => '#${t.identifier} ${t.productId} ${t.state}')
                .join(', '),
    );

    if (transactionId == null) {
      // The startup replay can be delivered before the store's stream is
      // listened to; a restore forces the store to replay it again.
      try {
        final restored = await flow.restore();
        report.record(
          'relaunch restore',
          'INFO',
          restored.isEmpty
              ? 'empty'
              : restored
                    .map(
                      (o) =>
                          '${o.productId}:${o.status.name}'
                          '#${o.transactionId} pendingFinish=${o.pendingFinish}',
                    )
                    .join(', '),
        );
        final unfinished = restored.where((o) => o.pendingFinish).toList();
        if (unfinished.isNotEmpty) {
          transactionId = unfinished.first.transactionId;
        }
      } on Object catch (error) {
        report.check('relaunch restore', false, '$error');
      }
    }

    report.check(
      'relaunch replays unfinished transaction',
      transactionId != null,
      transactionId != null
          ? 'tx=$transactionId'
          : 'no replay and no unfinished transaction; events='
                '${replays.map((t) => '${t.productId}#${t.transactionId}').join(', ')}',
    );
    if (transactionId == null) {
      return;
    }

    try {
      await flow.finishTransaction(transactionId);
      report.record('finish replayed', 'OK', transactionId);
    } on Object catch (error) {
      report.check('finish replayed', false, '$error');
    }

    final before = replays.length;
    await Future<void>.delayed(const Duration(seconds: 5));
    report.check(
      'no replay after finish',
      !replays
          .skip(before)
          .any((t) => t.productId == productId && t.needsFinish),
      'events before=$before after=${replays.length}',
    );

    try {
      final restored = await flow.restore();
      // The store keeps the entitlement after a finish, so a restore still
      // lists it: what must be gone is the obligation to finish it again.
      final stillPending = restored.where((o) => o.pendingFinish).length;
      report.check(
        'restore after finish is not pending again',
        stillPending == 0,
        'restore=${restored.length} pendingFinish=$stillPending',
      );
    } on Object catch (error) {
      report.check(
        'restore after finish is not pending again',
        false,
        '$error',
      );
    }
  }

  /// Ask to Buy: the purchase pends, then the approval turns it purchased.
  Future<void> _askToBuyFlow() async {
    await harness.setAskToBuy(true);

    final buy = flow.buy(finishWhenOwned: false);

    final pending = await _waitForPending();
    report.check(
      'pending transaction at the store',
      pending != null,
      pending != null
          ? 'tx=${pending.identifier} state=${pending.state}'
          : 'no pending transaction appeared; store=${await harness.allTransactions()}',
    );

    try {
      // A deferred purchase settles with the pending transaction (FR-004):
      // the store's answer to a deferred purchase is a pending outcome, never
      // a timeout. The old flow asserted the opposite ("pending purchase
      // does not settle"), which encoded the bug.
      final outcome = await buy.timeout(const Duration(minutes: 1));
      report.check(
        'pending resolves as pending',
        outcome.status == PurchaseStatus.pending,
        'status=${outcome.status.name} tx=${outcome.transactionId}',
      );

      if (pending == null) {
        // Nothing was deferred, so nothing will ever be approved: the
        // purchase cannot settle and waiting out the timeout below only
        // burns 1 minute.
        report.check(
          'pending -> purchased',
          false,
          'no pending transaction appeared, so there was nothing to approve',
        );
        return;
      }

      await harness.approve(pending.identifier);
      report.record('ask-to-buy approved', 'OK', '#${pending.identifier}');

      // The approval moves the transaction to purchased; wait for it on the
      // example's replay list, then finish the approved transaction.
      final approved = await _waitForApproved(const Duration(seconds: 60));
      report.check(
        'pending -> purchased',
        approved != null,
        approved != null
            ? 'tx=${approved.transactionId} status=${approved.status.name}'
            : 'no purchased/restored transaction appeared in ${replays.length} replays',
      );
      if (approved == null) return;

      final approvedOutcome = PurchaseOutcome(
        transactionId: approved.transactionId,
        productId: approved.productId,
        status: approved.status == StoreTransactionStatus.purchased
            ? PurchaseStatus.purchased
            : PurchaseStatus.restored,
        purchasedAt: approved.purchasedAt,
        pendingFinish: approved.needsFinish,
      );
      await flow.finish(approvedOutcome);
      report.record('finish purchased', 'OK', approved.transactionId);
      final afterFinish = await flow.restore();
      // The store may still list the transaction once it is finished; what
      // must be gone is the obligation to finish it again.
      final stillPending = afterFinish.where((o) => o.pendingFinish).length;
      report.check(
        'finished transaction is not replayed',
        stillPending == 0,
        'restore=${afterFinish.length} pendingFinish=$stillPending',
      );
    } on TimeoutException {
      report.check(
        'pending -> purchased',
        false,
        'the purchase did not settle after approval',
      );
    } on PurchaseException catch (error) {
      report.check(
        'pending -> purchased',
        false,
        'PurchaseException(${error.code}): ${error.message}',
      );
    } on Object catch (error, stack) {
      diagnose('unexpected $error\n$stack');
      report.check('pending -> purchased', false, 'unexpected: $error');
    } finally {
      await harness.setAskToBuy(false);
    }
  }

  /// Cancelled: the store is told to fail the payment as the user would
  /// dismiss the sheet, and the port's cancelled vocabulary is what the
  /// app sees.
  Future<void> _cancelFlow() async {
    await harness.setFailTransactions(true, errorCode: 'paymentCancelled');
    try {
      final outcome = await flow
          .buy(finishWhenOwned: false)
          .timeout(const Duration(minutes: 1));
      report.check(
        'cancelled',
        outcome.status == PurchaseStatus.cancelled,
        'status=${outcome.status.name}',
      );
    } on TimeoutException {
      report.check(
        'cancelled',
        false,
        'the purchase neither cancelled nor failed within 1m',
      );
    } on PurchaseException catch (error) {
      report.check(
        'cancelled',
        error.code == 'cancelled',
        'PurchaseException(${error.code}): ${error.message}',
      );
    } on PlatformException catch (error, stack) {
      // The StoreKit plugin leaks this instead of a typed cancellation
      // (arrrrny/zuraffa_purchase#31); record it rather than hide it.
      diagnose('unexpected $error\n$stack');
      report.check(
        'cancelled',
        false,
        'the store leaked PlatformException(${error.code}): ${error.message}',
      );
    } on Object catch (error, stack) {
      diagnose('unexpected $error\n$stack');
      report.check('cancelled', false, 'unexpected: $error');
    } finally {
      await harness.setFailTransactions(false);
    }
  }

  /// Leaves the transaction the relaunch phase replays.
  ///
  /// The earlier flows finished their transaction and the store keeps the
  /// entitlement, so buying the same product again re-delivers the owned
  /// transaction instead of creating a new unfinished one. A fresh process
  /// reports that re-delivery as pending (the plugin cannot tell a restored
  /// entitlement from an unfinished replay), which is what the relaunch
  /// consumes: the seed asserts the store holds the transaction, and the
  /// relaunch checks own the replay assertion.
  Future<void> _seedReplay() async {
    try {
      final seeded = await flow.buy(finishWhenOwned: false);
      final listed = harness.available
          ? (await harness.allTransactions())
                .where((t) => t.productId == productId)
                .length
          : 0;
      report.check(
        'replay seed',
        seeded.transactionId.isNotEmpty && (!harness.available || listed > 0),
        'status=${seeded.status.name} tx=${seeded.transactionId} '
            'pendingFinish=${seeded.pendingFinish} store=$listed',
      );
      debugPrint(
        'REPLAY SEEDED tx=${seeded.transactionId} product=${seeded.productId}',
      );
    } on Object catch (error, stack) {
      diagnose('unexpected $error\n$stack');
      report.check('replay seed', false, '$error');
    }
  }

  Future<StoreKitTransaction?> _waitForPending() async {
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(deadline)) {
      final transactions = await harness.allTransactions();
      for (final transaction in transactions) {
        if (transaction.productId == productId &&
            (transaction.pendingAskToBuy ||
                transaction.state == 'deferred' ||
                transaction.state == 'purchasing')) {
          return transaction;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return null;
  }

  /// Waits up to [timeout] for the approval of the Ask to Buy purchase to
  /// land in the store's stream: a transaction for [productId] that is no
  /// longer pending (purchased or restored).
  Future<StoreTransaction?> _waitForApproved(Duration timeout) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      for (final transaction in replays) {
        if (transaction.productId == productId &&
            (transaction.status == StoreTransactionStatus.purchased ||
                transaction.status == StoreTransactionStatus.restored)) {
          return transaction;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return null;
  }

  Future<StoreTransaction?> _waitForReplay() async {
    final deadline = DateTime.now().add(const Duration(seconds: 15));
    while (DateTime.now().isBefore(deadline)) {
      for (final transaction in replays) {
        if (transaction.productId == productId && transaction.needsFinish) {
          return transaction;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return null;
  }

  void _summary() {
    report.passed = report.lines.where((l) => l.contains(': PASS')).length;
    report.failed = report.lines.where((l) => l.contains(': FAIL')).length;
    debugPrint(report.summary);
    // The XCTest host waits for this exact line to stop waiting, including
    // when the run aborted early (a failed catalog must fail the test now,
    // not after its deadline).
    report.onLine?.call(report.summary);
  }

  String _platform() {
    if (harness.available) return 'storekit';
    return 'no-storekit';
  }
}
