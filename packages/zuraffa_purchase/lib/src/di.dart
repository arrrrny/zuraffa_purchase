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
  /// [now] is the injectable clock the subscription adapter falls back to
  /// when the store reports no purchase date.
  PurchaseModule({
    StoreApi? store,
    PurchasePort? port,
    this._now,
    this.billingPeriod = const Duration(days: 31),
    this._billingPeriods = const {},
  }) : _store = store,
       port = port ?? StoreApiPurchasePort(store: store);

  /// The platform store this module owns, when one was composed into it.
  final StoreApi? _store;

  /// The port the app-facing services speak through.
  final PurchasePort port;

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
    await _store?.dispose();
  }
}
