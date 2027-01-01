import 'package:zuraffa_core/zuraffa_core.dart';

import 'catalog_product.dart';

import 'purchase_exception.dart';

import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

import 'purchase_failure_mapping.dart';
import 'purchase_intent.dart';
import 'purchase_not_wired.dart';
import 'purchase_outcome.dart';
import 'purchase_port.dart';
import 'purchase_service.dart';
import 'purchase_store_adapter.dart';
import 'store_api_purchase_port.dart';

export 'purchase_not_wired.dart';

/// The port used when no platform adapter has been registered.
///
/// Every call fails with the typed [PurchaseNotWired] error instead of
/// hanging — a mis-registered adapter surfaces at the first purchase, not
/// as a silent no-op.
class UnwiredPurchasePort implements PurchasePort {
  const UnwiredPurchasePort();

  Result<T, AppFailure> _fail<T>() => Err(
    AppFailure.unexpected(
      message: const PurchaseNotWired().toString(),
      code: 'purchase_not_wired',
    ),
  );

  @override
  Future<Result<List<CatalogProduct>, AppFailure>> products(
    List<String> productIds,
    ZfaContext context,
  ) async => _fail();

  @override
  Future<Result<PurchaseOutcome, AppFailure>> purchase(
    PurchaseIntent intent,
    ZfaContext context,
  ) async => _fail();

  @override
  Future<Result<List<PurchaseOutcome>, AppFailure>> restore(
    ZfaContext context,
  ) async => _fail();

  @override
  Future<Result<void, AppFailure>> finish(
    String transactionId,
    ZfaContext context,
  ) async => _fail();
}

/// The purchase composition unit (v8).
///
/// A module is a descriptor, not a service locator: the host constructs it
/// with the platform [store] it wants (or an explicit [port]), composes it
/// into its bootstrap, and reads the started services back as getters.
///
/// When neither [store] nor [port] is given, the module resolves its store
/// lazily from `zuraffaPurchasePlatformRegistry` on the first port call, so
/// the `registerWith()` binding the platform adapters install is the
/// composition path `ZuraffaPurchasePlatform.createStore` documents; the
/// resolved store is disposed by `stop`.
///
/// ```dart
/// final purchase = PurchaseModule(store: androidStore);
/// final subs = SubscriptionsModule(store: purchase.subscriptionStore);
/// ```
///
/// [subscriptionStore] is the v8 [PurchaseSubscriptionStore] the
/// subscription module consumes, and [service] is the app-facing facade.
final class PurchaseModule extends ZfaModule {
  /// Creates the module over [store], or over an explicit [port] when the
  /// app drives the store itself.
  ///
  /// When neither is given the store is resolved lazily from
  /// `zuraffaPurchasePlatformRegistry`. [purchaseTimeout],
  /// [restoreQuietPeriod], [restoreTimeout] and [restoreAccountId] are
  /// forwarded to the platform's `createStore`.
  ///
  /// [now] is the injectable clock the subscription adapter falls back to
  /// when the store reports no purchase date.
  PurchaseModule({
    StoreApi? store,
    PurchasePort? port,
    this._now,
    this.billingPeriod = const Duration(days: 31),
    this._billingPeriods = const {},
    this.purchaseTimeout = const Duration(minutes: 2),
    this.restoreQuietPeriod = const Duration(seconds: 2),
    this.restoreTimeout = const Duration(minutes: 1),
    this.restoreAccountId,
  }) : _store = store {
    this.port =
        port ??
        StoreApiPurchasePort(
          store: store,
          storeResolver: store == null && port == null
              ? _resolvePlatformStore
              : null,
        );
  }

  /// The platform store this module owns, when one was composed into it.
  final StoreApi? _store;

  /// The port the app-facing services speak through.
  late final PurchasePort port;

  /// How long a platform purchase may run before it is abandoned.
  final Duration purchaseTimeout;

  /// Quiet period between restore attempts, forwarded to the platform.
  final Duration restoreQuietPeriod;

  /// Total budget for one restore, forwarded to the platform.
  final Duration restoreTimeout;

  /// Account id forwarded to the platform for account-scoped restores.
  final String? restoreAccountId;

  /// The billing-cycle fallback of [subscriptionStore].
  final Duration billingPeriod;

  final int Function()? _now;
  final Map<String, Duration> _billingPeriods;

  /// The app-facing facade over [port].
  late final PurchaseService service = PurchaseService(port: port);

  /// The v8 subscription-store adapter over [port] — what a host hands to
  /// `SubscriptionsModule(store: ...)`.
  late final PurchaseStoreAdapter subscriptionStore = PurchaseStoreAdapter(
    port: port,
    billingPeriod: billingPeriod,
    billingPeriods: _billingPeriods,
    now: _now,
  );

  /// The store the registered platform creates, or null when no platform is
  /// registered — the port then answers the typed `purchase_not_wired`.
  StoreApi? _resolvedStore;

  /// Resolves the store the registered platform creates, forwarding the
  /// module's timeouts and account, and caches it for the module's life.
  ///
  /// Returns null when no platform is registered; a resolution that throws
  /// is not cached, so a late `registerWith()` still resolves on the next
  /// call. The port answers the typed `purchase_not_wired` in that case.
  StoreApi? _resolvePlatformStore() {
    try {
      return _resolvedStore ??= zuraffaPurchasePlatformRegistry.port
          .createStore(
            purchaseTimeout: purchaseTimeout,
            restoreQuietPeriod: restoreQuietPeriod,
            restoreTimeout: restoreTimeout,
            restoreAccountId: restoreAccountId,
          );
    } on UnsupportedError {
      return null;
    }
  }

  @override
  String get id => 'zuraffa_purchase';

  @override
  Set<String> get dependsOn => const <String>{'zuraffa_subscriptions'};

  @override
  void configure(ZfaBootstrapBuilder builder) {
    builder.registerFailureClassifier(
      (error, stackTrace) => error is PurchaseException
          ? purchaseFailureToAppFailure(error)
          : null,
    );
  }

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Err(abort);
    return const Ok<void, AppFailure>(null);
  }

  bool _stopped = false;

  @override
  Future<void> stop() async {
    // ZfaModule.stop may be called twice and must release at most once, so
    // the store is disposed on the first stop only.
    if (_stopped) return;
    _stopped = true;
    // The store owns the store's event queue (the subscription to the
    // platform transaction stream). Disposing it here is what keeps a
    // torn-down module from leaking that subscription.
    await (_store ?? _resolvedStore)?.dispose();
  }
}
