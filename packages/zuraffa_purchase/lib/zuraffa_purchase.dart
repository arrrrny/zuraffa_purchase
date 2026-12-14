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
/// The composition root is [PurchaseModule], the v8 unit the host builds with
/// a platform store and reads `service`, `port` and `subscriptionStore` from.
/// On top of that, [PurchaseStoreAdapter] adapts the purchase port to
/// `zuraffa_subscriptions`' `SubscriptionStorePort`, so a consuming app can
/// hand a real store straight to its subscriptions module:
///
/// ```dart
/// final purchase = createMacosPurchaseModule();
/// final subs = SubscriptionsModule(
///   store: purchase.subscriptionStore,
/// );
/// ```
library;

export 'src/catalog_product.dart';
export 'src/entitlement_document.dart';
export 'src/entitlement_projection.dart';
export 'src/migration.dart';
export 'src/mock_purchase_store.dart';
export 'src/di.dart';
export 'src/purchase_exception.dart';
export 'src/purchase_intent.dart';
export 'src/purchase_journal.dart';
export 'src/purchase_outcome.dart';
export 'src/purchase_port.dart';
export 'src/purchase_service.dart';
export 'src/purchase_status.dart';
export 'src/purchase_telemetry.dart';
export 'src/purchase_store_adapter.dart';
export 'src/purchase_subscription_store.dart';
export 'src/recording_store_api.dart';
export 'src/scripted_purchase_port.dart';
export 'src/store_api.dart';
export 'src/store_api_purchase_port.dart';
