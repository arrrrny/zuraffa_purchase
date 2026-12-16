import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

import 'macos_purchase_store.dart';

/// The macOS implementation of the `zuraffa_purchase` platform contract.
///
/// Flutter binds it through this package's `dartPluginClass` entry, which
/// calls [registerWith] before the app runs.
final class ZuraffaPurchaseMacos implements ZuraffaPurchasePlatform {
  /// Creates the macOS platform implementation.
  const ZuraffaPurchaseMacos();

  /// Binds this implementation into the platform registry.
  static void registerWith() {
    zuraffaPurchasePlatformRegistry.register(const ZuraffaPurchaseMacos());
  }

  @override
  StoreApi createStore({
    Duration purchaseTimeout = const Duration(minutes: 2),
    Duration restoreQuietPeriod = const Duration(seconds: 2),
    Duration restoreTimeout = const Duration(minutes: 1),
    String? restoreAccountId,
  }) => createMacosPurchaseStore(
    purchaseTimeout: purchaseTimeout,
    restoreQuietPeriod: restoreQuietPeriod,
    restoreTimeout: restoreTimeout,
    restoreAccountId: restoreAccountId,
  );

  @override
  Future<void> dispose() async {}
}
