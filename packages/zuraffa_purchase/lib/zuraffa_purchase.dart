/// zuraffa_purchase — the in-app purchase wrapper for the Zuraffa ecosystem.
///
/// The package has two layers:
///
/// * the app-facing domain — a platform-neutral [PurchasePort], a
///   [PurchaseService] facade over it, typed failures ([PurchaseException])
///   and the entities the domain speaks in ([CatalogProduct],
///   [PurchaseOutcome], [PurchaseStatus], [PurchaseIntent]);
/// * the store seam — the [StoreApi] contract the platform adapters
///   implement, and the [StoreApiPurchasePort] that maps the store's dialect
///   onto the domain.
///
/// On top of that, [PurchaseStoreAdapter] adapts the purchase port to
/// `zuraffa_subscriptions`' `SubscriptionStorePort`, so a consuming app can
/// hand a real store straight to `SubscriptionsModule`:
///
/// ```dart
/// import 'package:zuraffa_purchase/zuraffa_purchase.dart';
/// import 'package:zuraffa_subscriptions/zuraffa_subscriptions.dart';
///
/// final purchase = PurchaseModule(store: RecordingStoreApi());
/// final subs = SubscriptionsModule(store: purchase.subscriptionStore);
/// ```
///
/// The Flutter store adapter (`InAppPurchaseStoreClient`,
/// `InAppPurchaseStoreApi`, and the `StoreDialect` mappings) is deliberately
/// NOT exported here — it lives in `package:zuraffa_purchase/flutter.dart`, so
/// this barrel stays pure Dart (no `dart:ui`) and imports cleanly on a
/// pure-Dart VM.
library;

export 'src/catalog_product.dart';
export 'src/purchase_exception.dart';
export 'src/entitlement_document.dart';
export 'src/entitlement_projection.dart';
export 'src/migration.dart';
export 'src/mock_purchase_store.dart';
export 'src/di.dart';
export 'src/purchase_intent.dart';
export 'src/purchase_journal.dart';
export 'src/purchase_journal_snapshot.dart';
export 'src/purchase_outcome.dart';
export 'src/purchase_port.dart';
export 'src/purchase_service.dart';
export 'src/purchase_status.dart';
export 'src/purchase_telemetry.dart';
export 'src/purchase_store_adapter.dart';
export 'src/purchase_subscription_store.dart';
export 'src/recording_store_api.dart';
export 'src/scripted_purchase_port.dart';
export 'src/store_api_purchase_port.dart';
export 'src/store_event_queue.dart';

export 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart'
    show
        StoreClient,
        StoreApi,
        StoreProduct,
        StorePurchaseRequest,
        StoreTransaction,
        StoreTransactionStatus;
