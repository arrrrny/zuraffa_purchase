import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart' as iap;
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart'
    as iap_pi;
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/flutter.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart'
    show
        Entitlement,
        EntitlementState,
        PurchaseRequest,
        PurchaseState,
        StorePurchase,
        SubscriptionException;

class _FakeIapPlatform extends iap_pi.InAppPurchasePlatform {
  final StreamController<List<iap.PurchaseDetails>> _controller =
      StreamController<List<iap.PurchaseDetails>>.broadcast();
  final Map<String, iap.ProductDetails> catalog = {};
  final List<iap.PurchaseParam> purchaseParams = [];
  final List<iap.PurchaseDetails> completed = [];
  final List<String?> restoreAccounts = [];
  iap.IAPError? queryError;
  Object? purchaseError;
  bool available = true;
  bool acceptPurchase = true;

  @override
  Stream<List<iap.PurchaseDetails>> get purchaseStream => _controller.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<iap.ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    final error = queryError;
    if (error != null) {
      return iap.ProductDetailsResponse(
        productDetails: const [],
        notFoundIDs: identifiers.toList(),
        error: error,
      );
    }
    return iap.ProductDetailsResponse(
      productDetails: [
        for (final id in identifiers)
          if (catalog[id] != null) catalog[id]!,
      ],
      notFoundIDs: [
        for (final id in identifiers)
          if (catalog[id] == null) id,
      ],
    );
  }

  @override
  Future<bool> buyNonConsumable({
    required iap.PurchaseParam purchaseParam,
  }) async {
    purchaseParams.add(purchaseParam);
    final error = purchaseError;
    if (error != null) throw error;
    return acceptPurchase;
  }

  @override
  Future<void> completePurchase(iap.PurchaseDetails purchase) async {
    completed.add(purchase);
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    restoreAccounts.add(applicationUserName);
  }

  void emit(List<iap.PurchaseDetails> details) => _controller.add(details);

  Future<void> close() => _controller.close();
}

iap.PurchaseDetails _iapPurchase({
  required String productId,
  String? purchaseID,
  iap.PurchaseStatus status = iap.PurchaseStatus.purchased,
  String? transactionDate = '1700000000000',
  bool pendingCompletePurchase = false,
  iap.IAPError? error,
}) {
  final details = iap.PurchaseDetails(
    purchaseID: purchaseID,
    productID: productId,
    verificationData: iap.PurchaseVerificationData(
      localVerificationData: 'local',
      serverVerificationData: 'server',
      source: 'test',
    ),
    transactionDate: transactionDate,
    status: status,
  );
  details.pendingCompletePurchase = pendingCompletePurchase;
  details.error = error;
  return details;
}

void main() {
  final ctx = ZfaContext.root();

  test('REQ-01: purchase flow, exceptions, and PurchaseModule composition', () async {
    const product = StoreProduct(
      id: 'pro.monthly',
      title: 'Pro Monthly',
      description: 'Monthly access',
      priceMicros: 4990000,
      currency: 'USD',
      period: 'P1M',
    );
    final store = RecordingStoreApi(
      catalog: const [product],
      restoredTransactions: const [
        StoreTransaction(
          transactionId: 'tx-restored',
          productId: 'pro.monthly',
          status: StoreTransactionStatus.restored,
          purchasedAt: 1700000000000,
          needsFinish: true,
        ),
      ],
      onPurchase: (request) async => StoreTransaction(
        transactionId: 'tx-buy-1',
        productId: request.productId,
        status: StoreTransactionStatus.purchased,
        purchasedAt: 1700000001000,
        expiresAt: 1700003601000,
        needsFinish: true,
      ),
    );
    final module = PurchaseModule(
      store: store,
      billingPeriods: const {'pro.monthly': Duration(days: 31)},
      now: () => 1700000001000,
    );
    final service = module.service;

    final productsResult = await service.products(['pro.monthly'], ctx);
    final products = productsResult.getOrElse(() => const []);
    expect(products, [
      const CatalogProduct(
        id: 'pro.monthly',
        title: 'Pro Monthly',
        description: 'Monthly access',
        priceMicros: 4990000,
        currency: 'USD',
        period: 'P1M',
      ),
    ]);

    final buyResult = await service.purchase(
      const PurchaseIntent(productId: 'pro.monthly', appAccountId: 'user-1'),
      ctx,
    );
    final outcome = buyResult.getOrElse(() => fail('expected purchase Ok'));
    expect(outcome.status, PurchaseStatus.purchased);
    expect(outcome.transactionId, 'tx-buy-1');
    expect(outcome.pendingFinish, isTrue);

    expect((await service.finish(outcome.transactionId, ctx)).isOk, isTrue);
    expect(store.completedTransactionIds, ['tx-buy-1']);

    final restored = (await service.restore(ctx)).getOrElse(() => const []);
    expect(restored.single.status, PurchaseStatus.restored);

    // Every PurchaseStatus value is reachable.
    expect(PurchaseStatus.values, hasLength(5));

    // Every PurchaseException factory carries its documented code.
    expect(PurchaseException.cancelled().code, 'cancelled');
    expect(
      PurchaseException.productUnavailable('x').code,
      'product_unavailable',
    );
    expect(PurchaseException.storeNotAvailable().code, 'store_unavailable');
    expect(PurchaseException.storeError('boom').code, 'store_error');
    expect(PurchaseException.storeUnavailable('boom').code, 'store_error');
    expect(PurchaseException.timeout('slow').code, 'timeout');
    expect(PurchaseException.pending().code, 'pending');
    expect(
      PurchaseException.planChangeUnsupported('no').code,
      'plan_change_unsupported',
    );
    expect(
      PurchaseException.planChangeUnknown('missing').code,
      'plan_change_unknown',
    );

    // Battle-test probe: PurchaseModule with neither store nor port fails with
    // typed purchase_not_wired rather than throwing/null-dereferencing.
    final unwired = PurchaseModule();
    final unwiredResult = await unwired.service.products(['pro.monthly'], ctx);
    expect(unwiredResult.isErr, isTrue);
    expect(unwiredResult.errorOrNull?.code, 'purchase_not_wired');
    await unwired.stop();

    // Also verify PurchaseModule(port: ...) constructor and idempotent stop().
    final portModule = PurchaseModule(port: ScriptedPurchasePort());
    expect(portModule.id, 'zuraffa_purchase');
    expect(portModule.dependsOn, contains('zuraffa_subscriptions'));
    await module.stop();
    await module.stop();
    await portModule.stop();

    stdout.writeln('[PASS] REQ-01: purchase flow & PurchaseModule composition');
  });

  test(
    'REQ-02: entitlement document, patches, projection & Zorphy companions',
    () async {
      final empty = emptyEntitlementDocument('user-1', now: 100);
      expect(empty.entries, isEmpty);
      expect(empty.revision, 0);

      // Battle-test probe: expire/revoke on unknown product is a safe no-op.
      expect(
        identical(
          empty.apply(const ExpireEntitlement(productId: 'unknown')),
          empty,
        ),
        isTrue,
      );
      expect(
        identical(
          empty.apply(const RevokeEntitlement(productId: 'unknown')),
          empty,
        ),
        isTrue,
      );

      const grant = GrantEntitlement(
        productId: 'pro.monthly',
        grantedAt: 1000,
        expiresAt: 5000,
      );
      final granted = empty.apply(grant, now: 1000);
      expect(granted.grants('pro.monthly'), isTrue);
      expect(granted.revision, 1);
      expect(
        granted.leafValue(
          const EntitlementLeaf('pro.monthly', EntitlementField.state),
        ),
        EntitlementState.active,
      );

      // Clear nullable expiresAt via Zorphy sentinel copyWith.
      final entry = granted.entryFor('pro.monthly')!;
      final cleared = entry.copyWith(expiresAt: null);
      expect(cleared.expiresAt, isNull);
      expect(cleared.productId, 'pro.monthly');

      final expired = granted.apply(
        const ExpireEntitlement(productId: 'pro.monthly'),
        now: 6000,
      );
      expect(expired.grants('pro.monthly'), isFalse);
      expect(expired.entryFor('pro.monthly')!.state, EntitlementState.expired);

      final restored = expired.apply(
        const RestoreEntitlements([
          EntitlementEntry.fromTrusted(
            productId: 'pro.monthly',
            state: EntitlementState.active,
            grantedAt: 7000,
            expiresAt: 9000,
          ),
          EntitlementEntry.fromTrusted(
            productId: 'pro.yearly',
            state: EntitlementState.gracePeriod,
            grantedAt: 7000,
            expiresAt: 99000,
          ),
        ]),
        now: 7000,
      );
      expect(restored.grants('pro.monthly'), isTrue);
      expect(restored.grants('pro.yearly'), isTrue);

      final revoked = restored.apply(
        const RevokeEntitlement(productId: 'pro.yearly'),
        now: 8000,
      );
      expect(revoked.grants('pro.yearly'), isFalse);
      expect(revoked.entryFor('pro.yearly')!.state, EntitlementState.revoked);

      // Wire round-trip preserves exact equality.
      final wire = revoked.toWire();
      expect(EntitlementDocument.fromWire(wire).getOrThrow(), revoked);
      expect(EntitlementEntry.fromWire(entry.toWire()).getOrThrow(), entry);

      // EntitlementProjection + EntitlementLeafHandle notifications.
      final registry = ZfaTypeRegistry()..register(Entitlement.descriptor);
      var clock = 100;
      final projection = EntitlementProjection(
        store: ZfaStore(registry: registry),
        initial: empty,
        now: () => clock,
      );
      final EntitlementLeafHandle handle = projection.watch(
        const EntitlementLeaf('pro.monthly', EntitlementField.state),
      );
      final seen = <Object?>[];
      final sub = handle.changes.listen(seen.add);
      await Future<void>.delayed(Duration.zero);
      clock = 200;
      projection.apply(grant);
      clock = 300;
      projection.apply(const ExpireEntitlement(productId: 'pro.monthly'));
      await Future<void>.delayed(Duration.zero);
      expect(seen, [null, EntitlementState.active, EntitlementState.expired]);
      expect(handle.value, EntitlementState.expired);
      await sub.cancel();
      await handle.close();
      await projection.dispose();

      stdout.writeln(
        '[PASS] REQ-02: entitlement document, patches, projection & companions',
      );
    },
  );

  test('REQ-03: legacy purchase migration & wire validation', () {
    final samples = <Map<String, Object?>>[
      {
        'status': 'purchased',
        'product_id': 'pro.monthly',
        'transaction_id': 'tx-p',
        'purchased_at': 100,
        'expires_at': 200,
        'pending_finish': true,
        'receipt': 'secret-receipt',
      },
      {
        'status': 'restored',
        'product_id': 'pro.monthly',
        'transaction_id': 'tx-r',
        'purchased_at': 100,
      },
      {
        'status': 'pending',
        'product_id': 'pro.monthly',
        'transaction_id': 'tx-w',
        'purchased_at': 100,
      },
      {
        'status': 'cancelled',
        'product_id': 'pro.monthly',
        'transaction_id': 'tx-c',
        'purchased_at': 100,
      },
      {
        'status': 'failed',
        'product_id': 'pro.monthly',
        'transaction_id': 'tx-f',
        'purchased_at': 100,
      },
    ];

    for (final raw in samples) {
      final legacy = LegacyPurchaseResult.fromWire(raw).getOrThrow();
      final outcome = legacy.toPurchaseOutcome();
      expect(outcome.productId, raw['product_id']);
      expect(outcome.transactionId, raw['transaction_id']);
      final doc = emptyEntitlementDocument(
        'user-1',
        now: outcome.purchasedAt,
      ).apply(legacy.toEntitlementPatch());
      final roundTrip = LegacyPurchaseResult.fromWire(legacy.toWire())
          .getOrThrow();
      expect(roundTrip, legacy);
      final shouldGrant =
          outcome.status == PurchaseStatus.purchased ||
          outcome.status == PurchaseStatus.restored;
      expect(doc.grants(outcome.productId), shouldGrant);
      expect(doc.toWire().toString(), isNot(contains('secret-receipt')));
    }

    // Battle-test probe: malformed legacy payload returns BoundaryErr.
    final bad = LegacyPurchaseResult.fromWire({'product_id': 42});
    expect(bad, isA<BoundaryErr<LegacyPurchaseResult>>());

    stdout.writeln(
      '[PASS] REQ-03: legacy purchase migration & wire validation',
    );
  });

  test('REQ-04: mock, scripted, recording & unwired purchase doubles', () async {
    // Every MockPurchaseScenario produces its documented transaction status.
    final expectedStatuses = <MockPurchaseScenario, StoreTransactionStatus>{
      MockPurchaseScenario.pending: StoreTransactionStatus.pending,
      MockPurchaseScenario.success: StoreTransactionStatus.purchased,
      MockPurchaseScenario.restore: StoreTransactionStatus.restored,
      MockPurchaseScenario.cancellation: StoreTransactionStatus.cancelled,
      MockPurchaseScenario.expiration: StoreTransactionStatus.purchased,
      MockPurchaseScenario.failure: StoreTransactionStatus.failed,
    };
    for (final entry in expectedStatuses.entries) {
      final mock = MockPurchaseStore(scenario: entry.key, now: 1700000000000);
      final products = await mock.queryProducts({
        MockPurchaseStore.monthlyProductId,
      });
      expect(products.single.id, MockPurchaseStore.monthlyProductId);
      final tx = await mock.purchase(
        const StorePurchaseRequest(
          productId: MockPurchaseStore.monthlyProductId,
        ),
      );
      expect(tx.status, entry.value);
      if (entry.key == MockPurchaseScenario.expiration) {
        expect(tx.expiresAt, lessThan(1700000000000));
      }
      await mock.dispose();
    }

    // Script override on MockPurchaseStore.
    final scriptedMock = MockPurchaseStore()
      ..script([MockPurchaseScenario.pending, MockPurchaseScenario.success]);
    final first = await scriptedMock.purchase(
      const StorePurchaseRequest(productId: MockPurchaseStore.monthlyProductId),
    );
    final second = await scriptedMock.purchase(
      const StorePurchaseRequest(productId: MockPurchaseStore.monthlyProductId),
    );
    expect(first.status, StoreTransactionStatus.pending);
    expect(second.status, StoreTransactionStatus.purchased);
    final restored = await scriptedMock.restore();
    expect(
      restored.every((t) => t.status == StoreTransactionStatus.restored),
      isTrue,
    );
    await scriptedMock.complete(second.transactionId);
    expect(scriptedMock.completed, [second.transactionId]);
    await scriptedMock.dispose();

    // RecordingStoreApi captures purchase/finish ordering.
    final recording = RecordingStoreApi();
    await recording.purchase(
      const StorePurchaseRequest(productId: 'p1', appAccountId: 'u1'),
    );
    await recording.complete('tx-p1');
    expect(recording.purchaseRequests.single.productId, 'p1');
    expect(recording.completedTransactionIds, ['tx-p1']);
    await recording.dispose();

    // ScriptedPurchasePort supports success, PurchaseException, AppFailure, and
    // raw object escape.
    final okPort = ScriptedPurchasePort(
      catalog: const [
        CatalogProduct(
          id: 'pro.monthly',
          title: 'Pro',
          description: 'desc',
          priceMicros: 1000000,
          currency: 'USD',
        ),
      ],
      outcome: const PurchaseOutcome(
        transactionId: 'tx-s',
        productId: 'pro.monthly',
        status: PurchaseStatus.purchased,
        purchasedAt: 1000,
      ),
    );
    expect((await okPort.products(['pro.monthly'], ctx)).isOk, isTrue);
    expect(
      (await okPort.purchase(
        const PurchaseIntent(productId: 'pro.monthly'),
        ctx,
      )).isOk,
      isTrue,
    );
    expect((await okPort.finish('tx-s', ctx)).isOk, isTrue);
    expect(okPort.finishedTransactionIds, ['tx-s']);

    final failPort = ScriptedPurchasePort(
      failure: PurchaseException.cancelled(),
    );
    expect((await failPort.restore(ctx)).errorOrNull?.code, 'cancelled');

    final rawEscape = ScriptedPurchasePort(failure: StateError('raw'));
    await expectLater(rawEscape.restore(ctx), throwsStateError);

    // UnwiredPurchasePort rejects every operation with purchase_not_wired.
    const unwired = UnwiredPurchasePort();
    expect(const PurchaseNotWired().toString(), contains('PurchaseNotWired'));
    for (final result in <Result<Object?, AppFailure>>[
      await unwired.products(['pro.monthly'], ctx),
      await unwired.purchase(
        const PurchaseIntent(productId: 'pro.monthly'),
        ctx,
      ),
      await unwired.restore(ctx),
      await unwired.finish('tx-1', ctx),
    ]) {
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'purchase_not_wired');
    }

    stdout.writeln(
      '[PASS] REQ-04: mock, scripted, recording & unwired purchase doubles',
    );
  });

  test('REQ-05: purchase journal, ledger, storage seams & snapshot', () async {
    const purchase = StorePurchase(
      transactionId: 'tx-1',
      productId: 'pro.monthly',
      state: PurchaseState.purchased,
      purchasedAt: 1000,
      expiresAt: 2000,
    );

    final dir = await Directory.systemTemp.createTemp('zuraffa-purchase-ex-');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final path = '${dir.path}/journal.json';

    final PurchaseJournalStorage storage = FilePurchaseJournalStorage(path);
    final first = await PurchaseJournal.open(storage, userId: 'user-1');
    final doc = await first.record(purchase);
    expect(doc, isNotNull);
    expect(await first.record(purchase), isNull);

    // Snapshot wire round-trip.
    final snapshot = (await storage.read())!.getOrThrow();
    expect(
      PurchaseJournalSnapshot.fromWire(
        snapshot.toWire(),
        mode: ZorphyWireMode.strict,
      ).getOrThrow(),
      snapshot,
    );

    // Fresh instance replays persisted state cleanly and stays idempotent.
    final second = await PurchaseJournal.open(
      FilePurchaseJournalStorage(path),
      userId: 'user-1',
    );
    expect(second.appliedTransactionIds, {'tx-1'});
    expect(await second.record(purchase), isNull);
    expect(second.document.grants('pro.monthly'), isTrue);

    // Corrupt JSON on disk produces BoundaryErr, never silent data loss.
    final corruptPath = '${dir.path}/corrupt.json';
    await File(corruptPath).writeAsString('{bad json');
    final corruptStorage = FilePurchaseJournalStorage(corruptPath);
    expect(
      await corruptStorage.read(),
      isA<BoundaryErr<PurchaseJournalSnapshot>>(),
    );
    await expectLater(
      PurchaseJournal.open(corruptStorage, userId: 'user-1'),
      throwsStateError,
    );

    // In-memory ledger applies projection only once for duplicate ids.
    final registry = ZfaTypeRegistry()..register(Entitlement.descriptor);
    final memStorage = InMemoryPurchaseJournalStorage();
    final memJournal = await PurchaseJournal.open(memStorage, userId: 'user-1');
    final projection = EntitlementProjection(
      store: ZfaStore(registry: registry),
      initial: memJournal.document,
    );
    final ledger = PurchaseLedger(journal: memJournal, projection: projection);
    expect(await ledger.record(purchase), isTrue);
    expect(await ledger.record(purchase), isFalse);
    expect(projection.document.revision, 1);
    await projection.dispose();

    stdout.writeln(
      '[PASS] REQ-05: purchase journal, ledger, storage seams & snapshot',
    );
  });

  test('REQ-06: UI screen projection, telemetry & PII safety assertions', () {
    final doc = emptyEntitlementDocument('user-1', now: 100).apply(
      const GrantEntitlement(
        productId: 'pro.monthly',
        grantedAt: 100,
        expiresAt: 200,
      ),
    );
    final screen = doc.toUiScreenDocument();
    final leaf = screen.leaves.single;
    expect(leaf, isA<PurchaseUiEntitlementLeaf>());
    expect(
      PurchaseUiScreenDocument.fromWire(screen.toSafeWire()).getOrThrow(),
      screen,
    );

    final telemetry = doc.toTelemetryEvent();
    expect(
      PurchaseTelemetryEvent.fromWire(telemetry.toSafeWire()).getOrThrow(),
      telemetry,
    );

    // Top-level, nested map, and nested list sensitive fields are rejected.
    expect(
      () => assertNoSensitiveFields({'product': 'pro.monthly'}),
      returnsNormally,
    );
    expect(
      () => assertNoSensitiveFields({
        'nested': {'receipt': 'raw'},
      }),
      throwsArgumentError,
    );
    expect(
      () => PurchaseTelemetryEvent.fromTrusted(
        name: 'purchase.test',
        attributes: {
          'items': [
            {'purchaseToken': 'tok'},
          ],
        },
      ).toSafeWire(),
      throwsArgumentError,
    );

    stdout.writeln(
      '[PASS] REQ-06: UI screen projection, telemetry & PII safety',
    );
  });

  test(
    'REQ-07: store adapter, legacy bridge, IAP client, helpers & event queue',
    () async {
      // storePeriodDuration helper.
      expect(storePeriodDuration('P1D'), const Duration(days: 1));
      expect(storePeriodDuration('P1W'), const Duration(days: 7));
      expect(storePeriodDuration('P1M'), const Duration(days: 31));
      expect(storePeriodDuration('P1Y'), const Duration(days: 365));
      expect(storePeriodDuration('bad'), isNull);
      expect(storePeriodDuration(null), isNull);

      // Typed dialect typedef references.
      String? periodResolver(iap.ProductDetails details) => 'P1M';
      iap.PurchaseParam paramBuilder({
        required StorePurchaseRequest request,
        required iap.ProductDetails product,
        required iap.PurchaseDetails? oldPurchase,
      }) => iap.PurchaseParam(
        productDetails: product,
        applicationUserName: request.appAccountId,
      );
      PurchaseException errorFactory(iap.IAPError error) =>
          PurchaseException.storeError('${error.code}:${error.message}');
      final StorePeriodResolver resolver = periodResolver;
      final StorePurchaseParamBuilder builder = paramBuilder;
      final StoreErrorFactory factory = errorFactory;

      // InAppPurchaseStoreClient + InAppPurchaseStoreApi over fake platform.
      final fake = _FakeIapPlatform();
      addTearDown(fake.close);
      debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final purchases = iap.InAppPurchase.instance;
      iap_pi.InAppPurchasePlatform.instance = fake;

      fake.catalog['pro.monthly'] = iap.ProductDetails(
        id: 'pro.monthly',
        title: 'Pro Monthly',
        description: 'Monthly plan',
        price: r'$4.99',
        rawPrice: 4.99,
        currencyCode: 'USD',
      );
      final client = InAppPurchaseStoreClient(
        purchases: purchases,
        now: () => 1700000000000,
        periodResolver: resolver,
        purchaseParamBuilder: builder,
        errorFactory: factory,
      );
      final api = InAppPurchaseStoreApi(
        client: client,
        purchaseTimeout: const Duration(seconds: 2),
        restoreQuietPeriod: const Duration(milliseconds: 50),
        restoreTimeout: const Duration(seconds: 2),
      );
      expect(await api.isAvailable(), isTrue);
      final queried = await api.queryProducts({'pro.monthly'});
      expect(queried.single.period, 'P1M');
      expect(queried.single.priceMicros, 4990000);

      // Error factory probe on query error.
      fake.queryError = iap.IAPError(
        source: 'test',
        code: 'billing_unavailable',
        message: 'down',
      );
      await expectLater(
        api.queryProducts({'pro.monthly'}),
        throwsA(
          isA<PurchaseException>().having(
            (e) => e.message,
            'message',
            contains('billing_unavailable:down'),
          ),
        ),
      );
      fake.queryError = null;

      // Platform cancellation mapping probe.
      fake.purchaseError = PlatformException(
        code: 'unknown',
        message: 'StoreKitError',
      );
      await expectLater(
        client.startPurchase(
          const StorePurchaseRequest(productId: 'pro.monthly'),
        ),
        throwsA(
          isA<PurchaseException>().having((e) => e.code, 'code', 'cancelled'),
        ),
      );
      fake.purchaseError = null;

      // StoreEventQueue ordering, seq filtering, and cancel.
      final source = StreamController<List<StoreTransaction>>.broadcast();
      final queue = StoreEventQueue(source: source.stream);
      final seenEvents = <StoreEvent>[];
      final queueSub = queue.events.listen(seenEvents.add);
      source.add([
        const StoreTransaction(
          transactionId: 'tx-old',
          productId: 'pro.monthly',
          status: StoreTransactionStatus.purchased,
          purchasedAt: 1,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(queue.seq, 1);
      expect(queue.recent, hasLength(1));

      final PendingStoreEvent cancelledWait = queue.waitForTerminal(
        productId: 'pro.monthly',
        timeout: const Duration(seconds: 2),
      );
      cancelledWait.cancel();

      final wait = queue.waitForTerminal(
        productId: 'pro.monthly',
        timeout: const Duration(seconds: 2),
      );
      // A restored transaction settles a fresh wait — a re-buy of an owned
      // product reports as the live restored transaction and must settle
      // instead of timing out (#90). pending never settles, so the first
      // non-pending transaction in the batch wins.
      source.add([
        const StoreTransaction(
          transactionId: 'tx-restored',
          productId: 'pro.monthly',
          status: StoreTransactionStatus.restored,
          purchasedAt: 2,
        ),
        const StoreTransaction(
          transactionId: 'tx-pending',
          productId: 'pro.monthly',
          status: StoreTransactionStatus.pending,
          purchasedAt: 3,
        ),
        const StoreTransaction(
          transactionId: 'tx-new',
          productId: 'pro.monthly',
          status: StoreTransactionStatus.purchased,
          purchasedAt: 4,
        ),
      ]);
      final settled = await wait.future;
      expect(settled.single.transactionId, 'tx-restored');

      // pending does not settle; a later purchased transaction does (#90 keeps
      // the pending-ignore case).
      final wait2 = queue.waitForTerminal(
        productId: 'pro.monthly',
        timeout: const Duration(seconds: 2),
      );
      source.add([
        const StoreTransaction(
          transactionId: 'tx-pending-2',
          productId: 'pro.monthly',
          status: StoreTransactionStatus.pending,
          purchasedAt: 5,
        ),
        const StoreTransaction(
          transactionId: 'tx-new-2',
          productId: 'pro.monthly',
          status: StoreTransactionStatus.purchased,
          purchasedAt: 6,
        ),
      ]);
      final settled2 = await wait2.future;
      expect(settled2.single.transactionId, 'tx-new-2');
      expect(seenEvents.map((e) => e.seq).toList(), [0, 1, 2, 3, 4, 5]);
      await queueSub.cancel();
      await queue.dispose();
      await source.close();

      // PurchaseStoreAdapter (v8) & PurchaseSubscriptionStore (legacy bridge)
      // over StoreApiPurchasePort.
      final buyFuture = api.purchase(
        const StorePurchaseRequest(
          productId: 'pro.monthly',
          appAccountId: 'user-1',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      fake.emit([
        _iapPurchase(
          productId: 'pro.monthly',
          purchaseID: 'tx-live-1',
          pendingCompletePurchase: true,
        ),
      ]);
      final bought = await buyFuture;
      expect(bought.transactionId, 'tx-live-1');
      await api.complete('tx-live-1');
      expect(fake.completed, hasLength(1));
      await api.dispose();

      final port = StoreApiPurchasePort(
        store: RecordingStoreApi(
          catalog: const [
            StoreProduct(
              id: 'pro.monthly',
              title: 'Pro',
              description: 'desc',
              priceMicros: 4990000,
              currency: 'USD',
            ),
          ],
        ),
      );
      // WORKAROUND(unused-now-clock): https://github.com/arrrrny/zuraffa_purchase/issues/72 — .workarounds/unused-now-clock/workaround.md
      // PurchaseStoreAdapter.now / PurchaseSubscriptionStore.now are accepted
      // and documented as a fallback clock but never read.
      final adapter = PurchaseStoreAdapter(
        port: port,
        billingPeriods: const {'pro.monthly': Duration(days: 31)},
        now: () => 5000,
      );
      final v8Products = await adapter.fetchProducts(['pro.monthly'], ctx);
      expect(v8Products.getOrElse(() => const []).single.period, 'P1M');
      final v8Purchase = await adapter.purchase(
        const PurchaseRequest(productId: 'pro.monthly'),
        ctx,
      );
      expect(v8Purchase.isOk, isTrue);

      final legacyBridge = PurchaseSubscriptionStore(
        port: ScriptedPurchasePort(failure: PurchaseException.cancelled()),
      );
      await expectLater(
        legacyBridge.restore(),
        throwsA(
          isA<SubscriptionException>().having(
            (e) => e.code,
            'code',
            'cancelled',
          ),
        ),
      );

      stdout.writeln(
        '[WORKAROUND arrrrny/zuraffa_purchase#72] REQ-07: store adapter, '
        'bridge, IAP client, helpers & queue',
      );
      stdout.writeln('ALL CHECKS PASSED');
    },
  );
}
