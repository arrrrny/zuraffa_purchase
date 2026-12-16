import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

import 'android_purchase_store.dart';

/// The Android implementation of the `zuraffa_purchase` platform contract.
///
/// Flutter binds it through this package's `dartPluginClass` entry, which
/// calls [registerWith] before the app runs.
final class ZuraffaPurchaseAndroid implements ZuraffaPurchasePlatform {
  /// Creates the Android platform implementation.
  const ZuraffaPurchaseAndroid();

  /// Binds this implementation into the platform registry.
  static void registerWith() {
    zuraffaPurchasePlatformRegistry.register(const ZuraffaPurchaseAndroid());
  }

  @override
  StoreApi createStore({
    Duration purchaseTimeout = const Duration(minutes: 2),
    Duration restoreQuietPeriod = const Duration(seconds: 2),
    Duration restoreTimeout = const Duration(minutes: 1),
    String? restoreAccountId,
  }) => createAndroidPurchaseStore(
    purchaseTimeout: purchaseTimeout,
    restoreQuietPeriod: restoreQuietPeriod,
    restoreTimeout: restoreTimeout,
    restoreAccountId: restoreAccountId,
  );

  @override
  Future<void> dispose() async {}
}
