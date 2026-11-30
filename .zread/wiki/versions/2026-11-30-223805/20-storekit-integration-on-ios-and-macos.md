The `zuraffa_purchase_ios` and `zuraffa_purchase_macos` packages are the App Store side of the federated purchase family. This page explains how each adapter wraps **StoreKit** — reached through `package:in_app_purchase` and its native sibling `in_app_purchase_storekit` — into the typed `StoreApi` port, what StoreKit-specific knowledge each adapter contributes, and how the store is built, registered, and tested. The scope is the two Apple adapters only; the shared flow machinery they plug into is covered in [Sequence-Guarded Event Queue and Race Prevention](17-sequence-guarded-event-queue-and-race-prevention) and the Android counterpart in [Play Billing Integration on Android](21-play-billing-integration-on-android).

## The Adapter Packages at a Glance

A first observation shapes everything else: **neither package contains native code**. There is no `darwin/` directory, no Swift or Objective-C — the entire native StoreKit implementation is delegated to `in_app_purchase_storekit`, which each adapter depends on directly so the StoreKit implementation is bundled with the app. The dependency is deliberately pinned to `^0.4.15`, past `0.4.13`, so the app's build carries none of the StoreKit 1 deprecation warnings (`SKPaymentTransaction`, `SKPayment`, `SKProduct`); because `in_app_purchase` itself allows any `0.4.x`, the adapter's own constraint is what actually holds the version. Each package is a thin, four-file Dart library whose barrel exports exactly its four source files.

| File (identical layout in both packages) | Responsibility |
|---|---|
| `ios_purchase_store.dart` / `macos_purchase_store.dart` | Factory `createIosPurchaseStore` / `createMacosPurchaseStore` — assembles the `StoreApi` over the shared core |
| `storekit_dialect.dart` | The three StoreKit dialect functions: period reader, purchase-parameter builder, error factory wiring |
| `ios_purchase_exception.dart` / `macos_purchase_exception.dart` | The native error taxonomy as a `PurchaseException` subclass |
| `register.dart` | `registerIosPurchaseDependencies` / `registerMacosPurchaseDependencies` — eager `GetIt` registration |

Sources: [zuraffa_purchase_ios.dart](packages/zuraffa_purchase_ios/lib/zuraffa_purchase_ios.dart#L1-L9), [pubspec.yaml](packages/zuraffa_purchase_ios/pubspec.yaml#L19-L24), [README.md](packages/zuraffa_purchase_ios/README.md#L1-L5)

The architectural relationship between the adapter, the shared core, and the native store is layered. Read the diagram bottom-up: the app depends on the adapter package, the adapter depends on the platform core plus the `in_app_purchase` plugin, and the plugin's federated sibling supplies the actual StoreKit contact. The StoreKit-specific knowledge flows *upward* into the core through three injectable seams, while transactions flow *downward* from StoreKit to the app.

```mermaid
flowchart TD
    App["App code<br/>PurchaseService / PurchaseSubscriptionStore"] --> Adapter["zuraffa_purchase_ios / _macos<br/>factory + dialect + exception + register"]
    Adapter --> Core["zuraffa_purchase_platform<br/>InAppPurchaseStoreApi (flow)<br/>InAppPurchaseStoreClient (transport)"]
    Adapter -. "periodResolver / purchaseParamBuilder / errorFactory" .-> Core
    Core --> Plugin["package:in_app_purchase"]
    Plugin --> Native["in_app_purchase_storekit ^0.4.15<br/>(native StoreKit, bundled)"]
    Native --> StoreKit["App Store / StoreKit 2"]
```

Sources: [ios_purchase_store.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_store.dart#L7-L34), [zuraffa_purchase_platform.dart](packages/zuraffa_purchase_platform/lib/zuraffa_purchase_platform.dart#L1-L20)

## The StoreKit Dialect: Three Seams

The shared core in `zuraffa_purchase_platform` cannot hold StoreKit knowledge itself — it must not depend on either store's federated plugin sibling. Instead it defines three **typedef seams** and the Apple adapter fills them: a `StorePeriodResolver` that reads a product's billing period, a `StorePurchaseParamBuilder` that builds the plugin's purchase parameter, and a `StoreErrorFactory` that maps a native `IAPError` onto the domain's typed failure. The iOS and macOS dialect files are character-for-character identical apart from nothing at all — the same `storekitPeriod` and `storekitPurchaseParam` serve both platforms, which is why one StoreKit dialect covers two packages.

| Seam (typedef) | StoreKit implementation | StoreKit behavior |
|---|---|---|
| `StorePeriodResolver` | `storekitPeriod` | Reads `SKProduct.subscriptionPeriod`; emits ISO-8601 (`P1M`, `P3M`, `P1Y`); `null` for one-off products |
| `StorePurchaseParamBuilder` | `storekitPurchaseParam` | Builds `PurchaseParam` with `applicationUserName`; **refuses** plan changes |
| `StoreErrorFactory` | `IosPurchaseException.fromError` / `MacosPurchaseException.fromError` | Wraps the native `IAPError.code` with a `recoverable` flag |

Sources: [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L4-L38), [storekit_dialect.dart](packages/zuraffa_purchase_ios/lib/src/storekit_dialect.dart#L1-L48)

**Period resolution** exploits a StoreKit fact the shared core cannot assume: StoreKit reports a subscription's period on the *product* (`SKProduct.subscriptionPeriod`), not on the transaction. A monthly plan reads `P1M`, a quarterly `P3M`, a yearly `P1Y`; a one-off product has no period and yields `null`. The unit suffix mapping is a simple switch over `SKSubscriptionPeriodUnit` — `day → D`, `week → W`, `month → M`, `year → Y`. The core later re-parses this label with `storePeriodDuration` (month = 31 days, year = 365) to compute a transaction's expiry, so the ISO-8601 round-trip is the contract between adapter and core.

Sources: [storekit_dialect.dart](packages/zuraffa_purchase_ios/lib/src/storekit_dialect.dart#L6-L25), [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L40-L58)

**Purchase-parameter building** encodes the App Store's central limitation: `in_app_purchase_storekit` has **no product-change path**. A plan change is made in the App Store itself and reaches the app through the transaction stream. Therefore, when a `StorePurchaseRequest` carries an `oldPurchaseId` — and the core has resolved the old transaction — `storekitPurchaseParam` throws `PurchaseException.planChangeUnsupported` rather than buying the target plan as a second purchase, which would leave the user with both entitlements and charge them twice. A plain purchase returns a `PurchaseParam` carrying the product details and the request's `appAccountId` as `applicationUserName`, the account the store attributes the purchase to.

Sources: [storekit_dialect.dart](packages/zuraffa_purchase_ios/lib/src/storekit_dialect.dart#L27-L48), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L101-L121)

## Building and Registering the Store

The factory functions are the adapter's public entry point. `createIosPurchaseStore` (and its macOS twin) defaults every knob and hands the shared core exactly three StoreKit things: the period resolver, the purchase-param builder, and the error factory — all other parameters are flow tuning forwarded verbatim to `InAppPurchaseStoreApi`. A caller may inject a `StoreClient` to bypass the plugin entirely, which is the seam tests use.

| Parameter | Default | Meaning |
|---|---|---|
| `client` | `InAppPurchaseStoreClient` with the StoreKit dialect | Transport; inject a fake to test without the plugin |
| `purchaseTimeout` | 2 minutes | Ceiling for a purchase to reach a terminal transaction |
| `restoreQuietPeriod` | 2 seconds | Quiet window before a restore settles |
| `restoreTimeout` | 1 minute | Hard ceiling on a restore |
| `restoreAccountId` | `null` | Account id the store replays purchases for |

Sources: [ios_purchase_store.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_store.dart#L16-L34), [macos_purchase_store.dart](packages/zuraffa_purchase_macos/lib/src/macos_purchase_store.dart#L16-L34)

Registration is **eager and idempotent**: `registerIosPurchaseDependencies` returns early if a `StoreApi` is already registered, otherwise registers the store as a singleton. Eagerness is not incidental — the store's transaction stream must be live from the moment the app starts, because StoreKit replays unfinished transactions at launch and *only a listener already subscribed receives them*. The register call may come before or after `registerPurchaseDependencies`, since the purchase port resolves the store lazily.

```dart
import 'package:zuraffa_purchase_ios/zuraffa_purchase_ios.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

registerIosPurchaseDependencies(getIt); // the StoreApi on the locator
registerPurchaseDependencies(getIt);    // the port, the service, the store
```

Sources: [register.dart](packages/zuraffa_purchase_ios/lib/src/register.dart#L6-L32), [README.md](packages/zuraffa_purchase_ios/README.md#L9-L17)

## The Native Error Taxonomy

StoreKit failures surface as `IAPError`s from `in_app_purchase_storekit`, and each adapter translates them into its own `PurchaseException` subclass — `IosPurchaseException` on iOS, `MacosPurchaseException` on macOS — so the domain contract holds while the `code` remains the store's own native code. The classification rule is conservative: only two codes are worth retrying, and **any unlisted code is treated as non-recoverable**, on the principle that an unknown failure is something the app has to look at, not something to retry blindly.

| Native code | Recoverable | Rationale |
|---|---|---|
| `storekit_no_response` | yes | The store did not answer — a retry can succeed |
| `channel-error` | yes | Transport-level failure between Dart and native |
| anything else | no | Unknown failure; surfaces for app inspection |

Sources: [ios_purchase_exception.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_exception.dart#L4-L37), [macos_purchase_exception.dart](packages/zuraffa_purchase_macos/lib/src/macos_purchase_exception.dart#L4-L37)

The factory `fromError(IAPError)` is what the adapter wires into the core's `errorFactory` seam; the core invokes it whenever a plugin query or purchase reports an error, so every native failure travels the same typed path. The general failure taxonomy and its domain-level codes are documented in [Typed Failure Taxonomy and Error Translation](14-typed-failure-taxonomy-and-error-translation), and the cross-platform mapping in [Native Error Mapping and Platform Exceptions](23-native-error-mapping-and-platform-exceptions).

Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L214-L222)

## How a StoreKit Purchase Flows Through the Core

Although the flow machinery belongs to the shared core, two StoreKit-relevant behaviors are worth knowing when reading the adapter. First, the `InAppPurchaseStoreClient` **caches product details**: the catalog query resolves `AppStoreProductDetails` once, and `startPurchase` reuses them, so buying a product the app just listed does not query the store twice. Second, when a transaction arrives, the client computes its expiry as *purchase date plus one remembered billing period* — the `P1M`-style label the StoreKit dialect produced — and `null` for one-off products or products never seen. The purchase itself is armed before the store accepts the request, closing the StoreKit 2 window where a transaction can be reported while `buyNonConsumable` is still in flight.

Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L59-L66), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L237-L268), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L50-L77)

## Testing the StoreKit Adapters

The test strategy mirrors the architecture: because the factory accepts an injected `StoreClient`, the store tests run entirely on Dart with a fake client — verifying the store is built, registered, kept when already present, and that the exception classifies codes correctly — with no StoreKit required. The dialect tests go one level deeper, constructing real `AppStoreProductDetails` around an `SKProductWrapper` to assert `storekitPeriod` returns `P1M`/`P3M`/`P1Y`/`null`, that `storekitPurchaseParam` passes through `applicationUserName`, and that a plan change throws `plan_change_unsupported`. Both packages carry the same two test files, and the macOS suite is an exact structural mirror of the iOS one.

Sources: [ios_purchase_store_test.dart](packages/zuraffa_purchase_ios/test/ios_purchase_store_test.dart#L32-L73), [storekit_dialect_test.dart](packages/zuraffa_purchase_ios/test/storekit_dialect_test.dart#L47-L139), [macos_purchase_store_test.dart](packages/zuraffa_purchase_macos/test/macos_purchase_store_test.dart#L32-L73)

## Where to Go Next

With the StoreKit adapter understood, the natural progression is: the Android counterpart in [Play Billing Integration on Android](21-play-billing-integration-on-android) for the contrast that illuminates the dialect seams; [Subscription Plan Changes and Proration Handling](22-subscription-plan-changes-and-proration-handling) for why the App Store refusal is the correct behavior; the registration order and locator mechanics in [Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration); and the event-queue internals that make the eager registration matter in [Sequence-Guarded Event Queue and Race Prevention](17-sequence-guarded-event-queue-and-race-prevention).