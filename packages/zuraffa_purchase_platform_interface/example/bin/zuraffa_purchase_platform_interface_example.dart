import 'dart:async';
import 'dart:io';

import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

final class _FakeStoreClient extends StoreClient {
  final StreamController<List<StoreTransaction>> _controller =
      StreamController<List<StoreTransaction>>.broadcast();
  final List<StorePurchaseRequest> started = [];
  final List<String> completed = [];
  String? lastRestoreAccount;

  @override
  Stream<List<StoreTransaction>> get transactionStream => _controller.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> productIds) async => [
    for (final id in productIds)
      StoreProduct(
        id: id,
        title: 'Product $id',
        description: 'Offline product',
        priceMicros: 4990000,
        currency: 'USD',
        period: 'P1M',
      ),
  ];

  @override
  Future<void> startPurchase(StorePurchaseRequest request) async {
    started.add(request);
    _controller.add([
      StoreTransaction(
        transactionId: 'tx-${request.productId}',
        productId: request.productId,
        status: StoreTransactionStatus.purchased,
        purchasedAt: 1700000000000,
        needsFinish: true,
      ),
    ]);
  }

  @override
  Future<void> restore({String? applicationUserName}) async {
    lastRestoreAccount = applicationUserName;
    _controller.add([
      for (final status in StoreTransactionStatus.values)
        StoreTransaction(
          transactionId: 'tx-${status.name}',
          productId: 'pro.monthly',
          status: status,
          purchasedAt: 1700000000000,
          errorMessage: status == StoreTransactionStatus.failed
              ? 'simulated failure'
              : null,
        ),
    ]);
  }

  @override
  Future<void> complete(String transactionId) async {
    completed.add(transactionId);
  }

  Future<void> close() => _controller.close();
}

final class _FakeStoreApi extends StoreApi {
  _FakeStoreApi(this._client);

  final _FakeStoreClient _client;
  final List<StoreTransaction> _replayed = [];

  @override
  Future<bool> isAvailable() => _client.isAvailable();

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> productIds) =>
      _client.queryProducts(productIds);

  @override
  Future<StoreTransaction> purchase(StorePurchaseRequest request) async {
    final next = _client.transactionStream.first;
    await _client.startPurchase(request);
    final tx = (await next).single;
    _replayed.add(tx);
    return tx;
  }

  @override
  Future<List<StoreTransaction>> restore() async {
    final next = _client.transactionStream.first;
    await _client.restore(applicationUserName: 'example-user');
    return next;
  }

  @override
  Future<void> complete(String transactionId) =>
      _client.complete(transactionId);

  @override
  Stream<List<StoreTransaction>> get transactions => _client.transactionStream;

  @override
  Future<void> dispose() => _client.close();
}

final class _FakePlatform implements ZuraffaPurchasePlatform {
  const _FakePlatform();

  @override
  StoreApi createStore({
    Duration purchaseTimeout = const Duration(minutes: 2),
    Duration restoreQuietPeriod = const Duration(seconds: 2),
    Duration restoreTimeout = const Duration(minutes: 1),
    String? restoreAccountId,
  }) => _FakeStoreApi(_FakeStoreClient());

  @override
  Future<void> dispose() async {}
}

void _assert(bool condition, String message) {
  if (!condition) {
    throw StateError('Assertion failed: $message');
  }
}

Future<void> main() async {
  // Verify pure-Dart contract: zero package:flutter imports in lib/.
  final libDir = Directory('../lib');
  if (libDir.existsSync()) {
    for (final file in libDir.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      _assert(
        !source.contains('package:flutter/'),
        '${file.path} must not import package:flutter',
      );
    }
  }

  // Unregistered default throws UnsupportedError.
  zuraffaPurchasePlatformRegistry.resetForTesting();
  var threwUnsupported = false;
  try {
    zuraffaPurchasePlatformRegistry.port.createStore();
  } on UnsupportedError {
    threwUnsupported = true;
  }
  _assert(
    threwUnsupported,
    'unregistered platform must throw UnsupportedError',
  );

  // verifyToken rejects non-implementors.
  var threwArgument = false;
  try {
    ZuraffaPurchasePlatform.verifyToken(Object());
  } on ArgumentError {
    threwArgument = true;
  }
  _assert(threwArgument, 'verifyToken must reject foreign objects');

  // Register, resolve, exercise every StoreTransactionStatus, and reset.
  final platform = ZuraffaPurchasePlatform.verifyToken(const _FakePlatform());
  zuraffaPurchasePlatformRegistry.register(platform);

  final store = zuraffaPurchasePlatformRegistry.port.createStore();
  _assert(await store.isAvailable(), 'store should be available');
  final products = await store.queryProducts({'pro.monthly'});
  _assert(products.single.period == 'P1M', 'product period should be P1M');

  final tx = await store.purchase(
    const StorePurchaseRequest(
      productId: 'pro.monthly',
      appAccountId: 'example-user',
    ),
  );
  _assert(tx.status == StoreTransactionStatus.purchased, 'expected purchased');

  final replayed = await store.restore();
  final seenStatuses = replayed.map((t) => t.status).toSet();
  _assert(
    seenStatuses.length == StoreTransactionStatus.values.length,
    'every StoreTransactionStatus must be exercised',
  );

  await store.complete(tx.transactionId);
  await store.dispose();

  zuraffaPurchasePlatformRegistry.resetForTesting();
  var threwAfterReset = false;
  try {
    zuraffaPurchasePlatformRegistry.port.createStore();
  } on UnsupportedError {
    threwAfterReset = true;
  }
  _assert(threwAfterReset, 'registry reset must restore default stub');

  stdout.writeln('[PASS] REQ-08: platform interface store contract & registry');
  stdout.writeln('ALL CHECKS PASSED');
}
