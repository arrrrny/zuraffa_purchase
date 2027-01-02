import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_purchase/src/port_code_vocabulary.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart';

void main() {
  group('PurchaseSubscriptionStore vocabulary', () {
    test('carries exactly the codes the port produces', () {
      expect(portCodeVocabulary, _portVocabularyFromFactories());
    });

    test('the port declares no code beyond the ones its factories produce', () {
      expect(_portVocabularyFromSource(), _portVocabularyFromFactories());
    });
  });

  group('PurchaseSubscriptionStore purchase mapping', () {
    test('the default billing period is one monthly cycle', () async {
      final store = PurchaseSubscriptionStore(
        port: ScriptedPurchasePort(
          outcome: const PurchaseOutcome(
            transactionId: 'tx-1',
            productId: 'pro.monthly',
            status: PurchaseStatus.purchased,
            purchasedAt: 1000,
          ),
        ),
      );

      final purchase = await store.purchase(
        const PurchaseRequest(productId: 'pro.monthly'),
      );

      expect(
        purchase.expiresAt,
        1000 + const Duration(days: 31).inMilliseconds,
      );
    });

    test('a pending purchase has no expiry', () async {
      final store = PurchaseSubscriptionStore(
        port: ScriptedPurchasePort(
          outcome: const PurchaseOutcome(
            transactionId: 'tx-p',
            productId: 'pro.monthly',
            status: PurchaseStatus.pending,
            purchasedAt: 1000,
          ),
        ),
      );

      final purchase = await store.purchase(
        const PurchaseRequest(productId: 'pro.monthly'),
      );

      expect(purchase.expiresAt, isNull);
    });

    test(
      'terminal store states map onto the subscription vocabulary',
      () async {
        final port = ScriptedPurchasePort(
          restored: const [
            PurchaseOutcome(
              transactionId: 'tx-c',
              productId: 'pro.monthly',
              status: PurchaseStatus.cancelled,
              purchasedAt: 1,
            ),
            PurchaseOutcome(
              transactionId: 'tx-f',
              productId: 'pro.monthly',
              status: PurchaseStatus.failed,
              purchasedAt: 1,
            ),
          ],
        );

        final purchases = await PurchaseSubscriptionStore(port: port).restore();

        expect(purchases.map((purchase) => purchase.state), [
          PurchaseState.cancelled,
          PurchaseState.failed,
        ]);
      },
    );

    test('an undated purchase falls back to the injected clock', () async {
      final store = PurchaseSubscriptionStore(
        port: ScriptedPurchasePort(
          outcome: const PurchaseOutcome(
            transactionId: 'tx-1',
            productId: 'pro.monthly',
            status: PurchaseStatus.purchased,
            purchasedAt: 0, // the store reports no purchase date
          ),
        ),
        now: () => 424242,
      );

      final purchase = await store.purchase(
        const PurchaseRequest(productId: 'pro.monthly'),
      );

      expect(purchase.purchasedAt, 424242);
      expect(
        purchase.expiresAt,
        424242 + const Duration(days: 31).inMilliseconds,
      );
    });
  });
}

/// The codes the port's public factories can produce.
Set<String> _portVocabularyFromFactories() => {
  SubscriptionException.cancelled().code,
  SubscriptionException.productUnavailable('product').code,
  SubscriptionException.storeUnavailable('detail').code,
  SubscriptionException.pending().code,
};

/// The codes the port's source declares, read from the installed package.
///
/// The factories are the vocabulary's source of truth, but a new factory
/// only enters this list when someone names it — so the source is read too:
/// a `zuraffa_subscriptions` bump that adds a code fails here instead of
/// being silently downgraded to `store_unavailable` by the adapter.
Set<String> _portVocabularyFromSource() {
  final libDir = Directory(
    '${_resolvedPackageRoot('zuraffa_subscriptions')}/lib',
  );
  final codes = <String>{};
  for (final entity in libDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final source = entity.readAsStringSync();
    if (!source.contains('class SubscriptionException')) continue;
    codes.addAll(
      RegExp(r"SubscriptionException\(\s*'([^']*)'")
          .allMatches(source)
          .map((match) => match.group(1)!),
    );
  }
  expect(
    codes,
    isNotEmpty,
    reason:
        'could not read the port vocabulary from the installed '
        'zuraffa_subscriptions package — the guard cannot compare anything',
  );
  return codes;
}

/// The resolved package config, found from the current directory up.
///
/// The repository is a Dart pub workspace: the config lives at the workspace
/// root, not in the package directory the test runs from.
File _packageConfigFile() {
  var directory = Directory.current;
  while (true) {
    final candidate = File('${directory.path}/.dart_tool/package_config.json');
    if (candidate.existsSync()) return candidate;
    if (directory.parent.path == directory.path) return candidate;
    directory = directory.parent;
  }
}

/// The root directory of [packageName] as the resolved package config sees it.
String _resolvedPackageRoot(String packageName) {
  final configFile = _packageConfigFile();
  expect(
    configFile.existsSync(),
    isTrue,
    reason: 'the resolved package config is missing — run `dart pub get`',
  );
  final config =
      jsonDecode(configFile.readAsStringSync()) as Map<String, dynamic>;
  final packages = config['packages']! as List<dynamic>;
  final entry = packages.cast<Map<String, dynamic>>().firstWhere(
    (package) => package['name'] == packageName,
    orElse: () => throw StateError('$packageName is not a dependency here'),
  );
  final rootUri = entry['rootUri']! as String;
  if (rootUri.startsWith('file://')) return Uri.parse(rootUri).toFilePath();
  // A relative rootUri resolves against the config file's own directory.
  final configDir = configFile.parent.path;
  return '$configDir/$rootUri';
}
