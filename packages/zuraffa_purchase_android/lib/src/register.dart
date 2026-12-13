import 'package:zuraffa_purchase/zuraffa_purchase.dart';

import 'android_purchase_store.dart';

/// Composes the Android store into the purchase family's v8 module.
///
/// The v8 kernel has no service locator: the host builds the module with the
/// store it wants and composes it into its bootstrap.
PurchaseModule createAndroidPurchaseModule({
  StoreApi? store,
  Duration purchaseTimeout = const Duration(minutes: 2),
  Duration restoreQuietPeriod = const Duration(seconds: 2),
  Duration restoreTimeout = const Duration(minutes: 1),
  String? restoreAccountId,
}) => PurchaseModule(
  store:
      store ??
      createAndroidPurchaseStore(
        purchaseTimeout: purchaseTimeout,
        restoreQuietPeriod: restoreQuietPeriod,
        restoreTimeout: restoreTimeout,
        restoreAccountId: restoreAccountId,
      ),
);
