/// zuraffa_purchase — Flutter entrypoint: the in_app_purchase-backed store
/// adapter.
///
/// The main barrel `package:zuraffa_purchase/zuraffa_purchase.dart` is pure
/// Dart — the platform-neutral domain, the `StoreApi` contract and the
/// `PurchaseModule` DI composition unit — with no `dart:ui`, no
/// `package:flutter` and no `package:in_app_purchase`, so a pure-Dart VM
/// (`dart run` CLI, pure-Dart test) can import it. The store adapter that
/// actually speaks to the stores lives here instead:
///
/// * [InAppPurchaseStoreClient] / [InAppPurchaseStoreApi] — the bridge over
///   `package:in_app_purchase`;
/// * the `StoreDialect` mappings `StorePeriodResolver`,
///   `StorePurchaseParamBuilder` and `StoreErrorFactory`.
///
/// The pure `StoreEventQueue` transaction buffer stays in the main barrel.
///
/// ```dart
/// // pure-Dart CLI — no Flutter:
/// import 'package:zuraffa_purchase/zuraffa_purchase.dart';
/// final purchase = PurchaseModule();
///
/// // Flutter app — adapter:
/// import 'package:zuraffa_purchase/flutter.dart';
/// final api = InAppPurchaseStoreApi(client: ...);
/// ```
library;

export 'src/in_app_purchase_client.dart';
export 'src/in_app_purchase_store_api.dart';
export 'src/store_dialect.dart';
