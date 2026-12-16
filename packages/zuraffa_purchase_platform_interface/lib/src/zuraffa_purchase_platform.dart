import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// The platform contract every `zuraffa_purchase` OS implementation registers.
///
/// One contract, one lifecycle: an implementation creates the [StoreApi] the
/// app-facing module drives and releases whatever it holds in [dispose]. The
/// registry below makes the binding typed and test-resettable
/// (`ZfaPlatformPortRegistry`, zuraffa_core#362) instead of a hand-rolled
/// mutable global.
abstract interface class ZuraffaPurchasePlatform implements ZfaPlatformPort {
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
