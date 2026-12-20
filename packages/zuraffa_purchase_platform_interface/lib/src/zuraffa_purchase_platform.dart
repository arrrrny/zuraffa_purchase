import 'store_api.dart';

import 'package:zuraffa_core/zuraffa_core.dart';

/// The platform contract every `zuraffa_purchase` OS implementation registers.
///
/// One contract, one lifecycle: an implementation creates the [StoreApi] the
/// app-facing module drives and releases whatever it holds in [dispose]. The
/// registry below makes the binding typed and test-resettable
/// (`ZfaPlatformPortRegistry`, zuraffa_core#362) instead of a hand-rolled
/// mutable global.
abstract interface class ZuraffaPurchasePlatform implements ZfaPlatformPort {
  /// Verifies [candidate] implements this contract and returns it typed.
  ///
  /// [ZfaPlatformPort] carries the lifecycle only, so without this check a
  /// port from another plugin family could register itself as the purchase
  /// platform. This is the `PlatformInterface.verifyToken` gate expressed
  /// without the Flutter dependency: a registration passes its candidate
  /// through here before the registry stores it.
  static ZuraffaPurchasePlatform verifyToken(Object candidate) {
    if (candidate is ZuraffaPurchasePlatform) return candidate;
    throw ArgumentError.value(
      candidate,
      'candidate',
      'does not implement ZuraffaPurchasePlatform',
    );
  }

  /// Creates the store of this platform.
  ///
  /// Every store is owned by the module that composes it: `PurchaseModule`
  /// disposes it in `stop()`. An implementation therefore creates a fresh
  /// store per call instead of sharing one.
  StoreApi createStore({
    Duration purchaseTimeout = const Duration(minutes: 2),
    Duration restoreQuietPeriod = const Duration(seconds: 2),
    Duration restoreTimeout = const Duration(minutes: 1),
    String? restoreAccountId,
  });
}

/// The registry of the active platform implementation.
///
/// An OS implementation registers itself from its `registerWith()`, which
/// Flutter runs through the plugin's `dartPluginClass`; a test replaces it with
/// a fake through [ZfaPlatformPortRegistry.register] and resets it with
/// [ZfaPlatformPortRegistry.resetForTesting].
final ZfaPlatformPortRegistry<ZuraffaPurchasePlatform>
zuraffaPurchasePlatformRegistry =
    ZfaPlatformPortRegistry<ZuraffaPurchasePlatform>(
      _UnimplementedZuraffaPurchasePlatform.new,
    );

final class _UnimplementedZuraffaPurchasePlatform
    implements ZuraffaPurchasePlatform {
  @override
  StoreApi createStore({
    Duration purchaseTimeout = const Duration(minutes: 2),
    Duration restoreQuietPeriod = const Duration(seconds: 2),
    Duration restoreTimeout = const Duration(minutes: 1),
    String? restoreAccountId,
  }) => throw UnsupportedError(
    'No zuraffa_purchase platform is registered: import the implementation '
    'package for this OS (zuraffa_purchase_android, _ios or _macos) so its '
    'registerWith() binds it.',
  );

  @override
  Future<void> dispose() async {}
}
