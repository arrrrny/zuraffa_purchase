import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase_android/zuraffa_purchase_android.dart';
import 'package:zuraffa_purchase_ios/zuraffa_purchase_ios.dart';
import 'package:zuraffa_purchase_macos/zuraffa_purchase_macos.dart';

import 'src/purchase_flow.dart';
import 'src/storekit_harness.dart';
import 'src/verification.dart';

/// The v8 composition root for the host platform.
///
/// The module is built by the platform's own entrypoint
/// (`createIosPurchaseModule()`, `createMacosPurchaseModule()`,
/// `createAndroidPurchaseModule()`); the example composes those concrete
/// factories instead of `zuraffaPurchasePlatformRegistry.port.createStore()`
/// because it also keeps the store handle below. The registry binding itself
/// is covered by `zuraffa_purchase_platform_interface`'s registry test. The
/// store the module was built over is kept so
/// the example can subscribe to its transaction stream before anything else
/// runs — the real app registers the store eagerly for the same reason: a
/// transaction replayed at launch is only delivered to a listener that was
/// already subscribed.
class PlatformPurchase {
  final PurchaseModule module;
  final StoreApi? store;
  final String platform;

  const PlatformPurchase._(this.module, this.store, this.platform);

  factory PlatformPurchase.create() {
    if (Platform.isIOS) {
      final store = createIosPurchaseStore();
      return PlatformPurchase._(
        createIosPurchaseModule(store: store),
        store,
        'iOS',
      );
    }
    if (Platform.isMacOS) {
      final store = createMacosPurchaseStore();
      return PlatformPurchase._(
        createMacosPurchaseModule(store: store),
        store,
        'macOS',
      );
    }
    if (Platform.isAndroid) {
      final store = createAndroidPurchaseStore();
      return PlatformPurchase._(
        createAndroidPurchaseModule(store: store),
        store,
        'Android',
      );
    }
    return PlatformPurchase._(PurchaseModule(), null, Platform.operatingSystem);
  }
}

/// The on-screen log, shared by the flow, the verification and the UI.
class LogController extends ChangeNotifier {
  final List<String> lines = <String>[];

  void add(String line) {
    lines.add(line);
    // ignore: avoid_print
    print(line);
    notifyListeners();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  diagnose('dart-main');

  const mode = String.fromEnvironment('EXAMPLE_MODE', defaultValue: 'manual');

  final harness = StoreKitHarness();
  final storekitJson = await rootBundle.loadString('assets/Products.storekit');
  const storekitEnabled = bool.fromEnvironment(
    'EXAMPLE_STOREKIT',
    defaultValue: true,
  );
  debugPrint('EXAMPLE: starting StoreKit harness (enabled=$storekitEnabled)');
  final storekitReady = storekitEnabled && await harness.start(storekitJson);
  debugPrint('EXAMPLE: StoreKit harness ready=$storekitReady');

  debugPrint('EXAMPLE: composing ${Platform.operatingSystem} purchase module');
  final purchase = PlatformPurchase.create();
  final replays = <StoreTransaction>[];
  purchase.store?.transactions.listen((batch) {
    for (final transaction in batch) {
      replays.add(transaction);
      debugPrint(
        'STORE EVENT ${transaction.status.name} ${transaction.productId} '
        '#${transaction.transactionId} needsFinish=${transaction.needsFinish}',
      );
    }
  });

  final log = LogController();
  final flow = PurchaseFlow(
    module: purchase.module,
    productId: kProductId,
    log: log.add,
  );
  final verification = Verification(
    flow: flow,
    harness: harness,
    productId: kProductId,
    replays: replays,
    onLine: harness.record,
  );

  if (storekitReady) {
    final phase = await harness.phase() ?? 'first';
    debugPrint('EXAMPLE: StoreKit test host ready (phase=$phase)');
    if (phase == 'relaunch') {
      unawaited(verification.runRelaunch());
    } else {
      unawaited(verification.runFirstLaunch());
    }
  }

  debugPrint('EXAMPLE: runApp (mode=$mode)');
  runApp(
    PurchaseExampleApp(
      platform: purchase.platform,
      storekitReady: storekitReady,
      flow: flow,
      harness: harness,
      log: log,
    ),
  );
}

class PurchaseExampleApp extends StatelessWidget {
  const PurchaseExampleApp({
    super.key,
    required this.platform,
    required this.storekitReady,
    required this.flow,
    required this.harness,
    required this.log,
  });

  final String platform;
  final bool storekitReady;
  final PurchaseFlow flow;
  final StoreKitHarness harness;
  final LogController log;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'zuraffa_purchase example',
      theme: ThemeData(colorSchemeSeed: Colors.deepPurple),
      home: PurchaseExamplePage(
        platform: platform,
        storekitReady: storekitReady,
        flow: flow,
        harness: harness,
        log: log,
      ),
    );
  }
}

class PurchaseExamplePage extends StatelessWidget {
  const PurchaseExamplePage({
    super.key,
    required this.platform,
    required this.storekitReady,
    required this.flow,
    required this.harness,
    required this.log,
  });

  final String platform;
  final bool storekitReady;
  final PurchaseFlow flow;
  final StoreKitHarness harness;
  final LogController log;

  Future<void> _run(String name, Future<void> Function() action) async {
    log.add('--- $name');
    try {
      await action();
    } on Object catch (error) {
      log.add('$name error: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('zuraffa_purchase example')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'platform: $platform   storekit harness: '
              '${storekitReady ? 'active' : 'unavailable'}   product: $kProductId',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: () => _run('products', () async {
                  await flow.loadProducts();
                }),
                child: const Text('Products'),
              ),
              FilledButton(
                onPressed: () => _run('buy', () async {
                  await flow.buy(appAccountId: 'example-user');
                }),
                child: const Text('Buy'),
              ),
              FilledButton(
                onPressed: () => _run('buy unfinished', () async {
                  await flow.buy(
                    appAccountId: 'example-user',
                    finishWhenOwned: false,
                  );
                }),
                child: const Text('Buy (leave unfinished)'),
              ),
              FilledButton(
                onPressed: () => _run('restore', () async {
                  final outcomes = await flow.restore();
                  for (final outcome in outcomes) {
                    if (outcome.pendingFinish) await flow.finish(outcome);
                  }
                }),
                child: const Text('Restore + finish'),
              ),
              FilledButton(
                onPressed: () => _run('approve pending', () async {
                  final pending = await harness.allTransactions();
                  for (final transaction in pending) {
                    if (transaction.pendingAskToBuy) {
                      await harness.approve(transaction.identifier);
                      log.add('approved #${transaction.identifier}');
                    }
                  }
                }),
                child: const Text('Approve pending'),
              ),
              FilledButton(
                onPressed: () => _run('clear transactions', () async {
                  await harness.clearTransactions();
                }),
                child: const Text('Clear transactions'),
              ),
            ],
          ),
          const Divider(),
          Expanded(
            child: ListenableBuilder(
              listenable: log,
              builder: (context, _) => ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: log.lines.length,
                itemBuilder: (context, index) => Text(
                  log.lines[index],
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
