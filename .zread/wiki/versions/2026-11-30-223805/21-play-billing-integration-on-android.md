The `zuraffa_purchase_android` package is the Android adapter of the `zuraffa_purchase` federated family. Its single responsibility is to place **Google Play Billing** behind the domain's typed `StoreApi`, reached through `package:in_app_purchase` and its native sibling `in_app_purchase_android`. This page examines how the adapter assembles that store, how it teaches the shared core the Play-Billing-specific facts the core cannot hold itself, and how a Play purchase, plan change, and failure travel through the system. The StoreKit counterpart is documented in [StoreKit Integration on iOS and macOS](20-storekit-integration-on-ios-and-macos); the general dialect-seam machinery is in [Platform Dialect Seams and ISO-8601 Period Resolution](19-platform-dialect-seams-and-iso-8601-period-resolution).

Sources: [zuraffa_purchase_android.dart](packages/zuraffa_purchase_android/lib/zuraffa_purchase_android.dart#L1-L9), [README.md](packages/zuraffa_purchase_android/README.md#L1-L5)

## The Adapter Package at a Glance

A structural fact governs everything else: **the Android package contains no native code**. There is no `android/` directory, no Kotlin or Java — the entire Play Billing implementation is delegated to `in_app_purchase_android`, which the package depends on directly so the Play Billing implementation is bundled with the app. The adapter is pure Dart that assembles the shared core and hands it three Play-specific functions.

| File | Responsibility |
|---|---|
| `android_purchase_store.dart` | Factory `createAndroidPurchaseStore` — assembles the `StoreApi` over the shared core, wiring the Play dialect |
| `play_dialect.dart` | The Play Billing dialect: `playPeriod` (period reader) and `playPurchaseParam` (purchase-parameter builder) |
| `android_purchase_exception.dart` | The native error taxonomy as a `PurchaseException` subclass with a `recoverable` flag |
| `register.dart` | `registerAndroidPurchaseDependencies` — eager, idempotent `GetIt` registration |
| `zuraffa_purchase_android.dart` | Barrel library that exports the four units above |

Sources: [zuraffa_purchase_android.dart](packages/zuraffa_purchase_android/lib/zuraffa_purchase_android.dart#L1-L9), [pubspec.yaml](packages/zuraffa_purchase_android/pubspec.yaml#L13-L22)

The dependency direction is layered and acyclic. Read the diagram bottom-up: the app depends on the Android adapter, the adapter depends on the platform core plus the `in_app_purchase` facade, and the plugin's federated sibling supplies the actual Play Billing transport.

```mermaid
flowchart TD
    App["App code<br/>PurchaseService / PurchaseSubscriptionStore"] --> Adapter["zuraffa_purchase_android<br/>factory + play dialect + exception + register"]
    Adapter --> Core["zuraffa_purchase_platform<br/>InAppPurchaseStoreApi (flow)<br/>InAppPurchaseStoreClient (transport)"]
    Adapter -. "periodResolver / purchaseParamBuilder / errorFactory" .-> Core
    Core --> Plugin["package:in_app_purchase"]
    Plugin --> Native["in_app_purchase_android ^0.5.5<br/>(native Play Billing, bundled)"]
    Native --> Play["Google Play Billing"]
```

Sources: [android_purchase_store.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_store.dart#L16-L34), [pubspec.yaml](packages/zuraffa_purchase_android/pubspec.yaml#L13-L22)

## The Play Billing Dialect: Three Seams

The shared core in `zuraffa_purchase_platform` must not depend on either store's federated plugin sibling, so it defines three **typedef seams** and the Android adapter fills them. Play Billing's facts differ from StoreKit's in ways that make the seams essential: Play reports a subscription's cadence across an ordered list of pricing phases (often prefixed by a free trial), and Play is the only store of the two that can replace a subscription in-band.

| Seam (typedef) | Play Billing implementation | Play Billing behavior |
|---|---|---|
| `StorePeriodResolver` | `playPeriod` | Reads the billing period of the phase that **recurs**; emits ISO-8601 (`P1M`, `P1Y`); `null` for one-off or non-Play products |
| `StorePurchaseParamBuilder` | `playPurchaseParam` | Builds `PurchaseParam`; for a plan change builds `GooglePlayPurchaseParam` with a `ChangeSubscriptionParam` |
| `StoreErrorFactory` | `AndroidPurchaseException.fromError` | Wraps the native `IAPError.code` with a `recoverable` flag |

Sources: [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L4-L38), [play_dialect.dart](packages/zuraffa_purchase_android/lib/src/play_dialect.dart#L12-L60)

## Reading the Play Billing Period: The Recurring Phase

Play Billing models a subscription as a list of `subscriptionOfferDetails`, each carrying an ordered sequence of `pricingPhases`. A single offer frequently begins with a **non-recurring** phase — a free trial or a discounted intro — which does not repeat and therefore does not describe the subscription's cadence. `playPeriod` selects the offer at `details.subscriptionIndex`, then walks its phases and returns the billing period of the first phase whose `recurrenceMode` is not `RecurrenceMode.nonRecurring`.

| `PricingPhaseWrapper` property | Observed value | Effect on resolution |
|---|---|---|
| `recurrenceMode` | `RecurrenceMode.nonRecurring` | Phase is skipped — it does not repeat (trial / intro) |
| `recurrenceMode` | `RecurrenceMode.infiniteRecurring` | Phase is chosen — its `billingPeriod` is returned |
| `billingPeriod` | `P1M`, `P1Y`, … | The ISO-8601 label handed back to the core |
| `subscriptionIndex` | `null` or out of range | `playPeriod` returns `null` — no period resolved |

Sources: [play_dialect.dart](packages/zuraffa_purchase_android/lib/src/play_dialect.dart#L6-L28), [play_dialect_test.dart](packages/zuraffa_purchase_android/test/play_dialect_test.dart#L74-L131)

Two guards keep the reader honest. First, a product the store did not report as Play — a plain `ProductDetails` rather than `GooglePlayProductDetails` — yields `null`, because the period lives on the federated Play subtype. Second, an offer with no recurring phase (a trial-only offer) also yields `null`, and the core then treats the purchase as having no computable expiry. The resolved label is later parsed by the shared `storePeriodDuration` into a fixed-length `Duration`, exactly as described in [Platform Dialect Seams and ISO-8601 Period Resolution](19-platform-dialect-seams-and-iso-8601-period-resolution).

Sources: [play_dialect.dart](packages/zuraffa_purchase_android/lib/src/play_dialect.dart#L12-L28), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L253-L268)

## Building the Purchase Parameter and Handling Plan Changes

`playPurchaseParam` is where Play Billing's central advantage over the App Store is encoded. When a `StorePurchaseRequest` carries no `oldPurchaseId`, the builder returns a plain `PurchaseParam` whose `applicationUserName` is the request's `appAccountId`, attributing the purchase to the app account. When the request replaces a subscription, the builder requires the old purchase to be a `GooglePlayPurchaseDetails` and returns a `GooglePlayPurchaseParam` carrying a `ChangeSubscriptionParam` with `ReplacementMode.withTimeProration`, so an upgrade or downgrade **replaces** the old subscription rather than buying a second one.

| Condition | Parameter built | Consequence |
|---|---|---|
| `oldPurchase == null` | `PurchaseParam` with `applicationUserName` | A plain purchase attributed to the app account |
| `oldPurchase` is `GooglePlayPurchaseDetails` | `GooglePlayPurchaseParam` + `ChangeSubscriptionParam` (`withTimeProration`) | The old subscription is replaced, not duplicated |
| `oldPurchase` is a non-Play `PurchaseDetails` | throws `plan_change_unsupported` | Refuses rather than buying a second plan |

Sources: [play_dialect.dart](packages/zuraffa_purchase_android/lib/src/play_dialect.dart#L30-L60), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L100-L121)

The refusal in the third row is deliberate and mirrors the domain contract: a second purchase would leave the user with both entitlements and charge them twice, so the adapter raises the typed `plan_change_unsupported` failure instead. The old transaction must first be reported by the store — usually through the replay of unfinished purchases at launch — before `_oldPurchase` can resolve it, otherwise the core raises `plan_change_unknown`. The full proration semantics and the cross-store contrast are the subject of [Subscription Plan Changes and Proration Handling](22-subscription-plan-changes-and-proration-handling).

Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L174-L212), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L102-L122)

## Building and Registering the Store

`createAndroidPurchaseStore` is the adapter's public entry point. It defaults every knob and hands the shared core exactly three Play Billing things — the period resolver, the purchase-param builder, and the error factory — while forwarding the rest as flow tuning to `InAppPurchaseStoreApi`.

| Parameter | Default | Meaning |
|---|---|---|
| `client` | `InAppPurchaseStoreClient` with the Play dialect | Transport; inject a fake to test without the plugin |
| `purchaseTimeout` | 2 minutes | Ceiling for a purchase to reach a terminal transaction |
| `restoreQuietPeriod` | 2 seconds | Quiet window before a restore settles |
| `restoreTimeout` | 1 minute | Hard ceiling on a restore |
| `restoreAccountId` | `null` | Account id the store replays purchases for |

Sources: [android_purchase_store.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_store.dart#L16-L34), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L34-L40)

Registration is **eager and idempotent**: `registerAndroidPurchaseDependencies` returns early if a `StoreApi` is already registered, otherwise registers the store as a singleton. Eagerness is not incidental — the store's transaction stream must be live from the moment the app starts, because a transaction the store replays on launch is only delivered to a listener that was already subscribed. Call it before `registerPurchaseDependencies`; the purchase port resolves the store lazily, so either order works.

```dart
import 'package:zuraffa_purchase_android/zuraffa_purchase_android.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';

registerAndroidPurchaseDependencies(getIt); // the StoreApi on the locator
registerPurchaseDependencies(getIt);        // the port, the service, the store
```

Sources: [register.dart](packages/zuraffa_purchase_android/lib/src/register.dart#L6-L32), [README.md](packages/zuraffa_purchase_android/README.md#L9-L17)

## The Native Error Taxonomy

Play Billing failures surface as `IAPError`s from `in_app_purchase_android`, and the adapter translates them into `AndroidPurchaseException` — a subclass of the domain's `PurchaseException`, so the contract holds while the `code` remains the store's own native code. A code the taxonomy does not list is treated as non-recoverable: an unknown failure is something the app must inspect, not something to retry blindly.

| Native code | Recoverable | Rationale |
|---|---|---|
| `restore_transactions_failed` | yes | The replay failed — a retry can succeed |
| `channel-error` | yes | Transport-level failure between Dart and native |
| anything else | no | Unknown failure; surfaces for app inspection |

Sources: [android_purchase_exception.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_exception.dart#L4-L37), [android_purchase_store_test.dart](packages/zuraffa_purchase_android/test/android_purchase_store_test.dart#L59-L75)

The factory `fromError(IAPError)` is what the adapter wires into the core's `errorFactory` seam; the core invokes it whenever a plugin query or purchase reports an error, so every native Play failure travels the same typed path. The general failure taxonomy and its domain-level codes are documented in [Typed Failure Taxonomy and Error Translation](14-typed-failure-taxonomy-and-error-translation) and [Native Error Mapping and Platform Exceptions](23-native-error-mapping-and-platform-exceptions).

Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L214-L222), [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L34-L38)

## How a Play Purchase Flows Through the Core

Although the flow machinery belongs to the shared core, three Play-relevant behaviors are worth knowing when reading the adapter. First, the `InAppPurchaseStoreClient` **caches product details**: the catalog query resolves `GooglePlayProductDetails` once and remembers both the details and the period, and `startPurchase` reuses them, so buying a product the app just listed does not query the store a second time. Second, `startPurchase` calls `buyNonConsumable` and treats a `false` return as a `store_error`, because the outcome itself arrives asynchronously on the transaction stream. Third, when a `PurchaseDetails` is mapped into a `StoreTransaction`, the expiry is computed as the purchase date plus one cached period — but only for `purchased` or `restored` transactions.

```mermaid
sequenceDiagram
    participant Flow as InAppPurchaseStoreApi
    participant Client as InAppPurchaseStoreClient
    participant Builder as playPurchaseParam
    participant Plugin as in_app_purchase_android

    Flow->>Client: startPurchase(request)
    Client->>Client: _product(id) (cached details)
    Client->>Builder: _purchaseParam(request, product, oldPurchase)
    Builder-->>Client: PurchaseParam / GooglePlayPurchaseParam
    Client->>Plugin: buyNonConsumable(param)
    Plugin-->>Client: accepted (bool)
    Plugin--)Flow: transaction arrives on purchaseStream
    Flow-->>Flow: waitForTerminal resolves the purchase
```

Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L59-L121), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L237-L268)

The terminal-transaction wait, the quiet-window restore, and the sequence-guarded event queue that make this flow race-free are documented in [Store Client Transport and In-App Purchase Adapter](16-store-client-transport-and-in-app-purchase-adapter), [Sequence-Guarded Event Queue and Race Prevention](17-sequence-guarded-event-queue-and-race-prevention), and [Terminal Purchase Waiting and Quiet-Window Restore Flow](18-terminal-purchase-waiting-and-quiet-window-restore-flow).

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L49-L77), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L107-L121)

## Testing the Android Adapter

The test strategy mirrors the architecture. Because the factory accepts an injected `StoreClient`, the store tests run entirely on Dart with a fake client — verifying the store is built, registered, kept when already present, and that the exception classifies codes correctly — with no Play Billing runtime required. The dialect tests, by contrast, construct real `GooglePlayProductDetails` and `GooglePlayPurchaseDetails` to exercise `playPeriod` and `playPurchaseParam` directly.

| Test file | What it verifies |
|---|---|
| `android_purchase_store_test.dart` | Store construction over an injected client; eager/idempotent registration; `AndroidPurchaseException` classification |
| `play_dialect_test.dart` | `playPeriod` on monthly/yearly/trial-only/non-Play products; `playPurchaseParam` plain, plan-change, and refusal paths |

Sources: [android_purchase_store_test.dart](packages/zuraffa_purchase_android/test/android_purchase_store_test.dart#L32-L77), [play_dialect_test.dart](packages/zuraffa_purchase_android/test/play_dialect_test.dart#L73-L197)

## Where to Go Next

With the Play Billing adapter understood, the natural progression is: [Subscription Plan Changes and Proration Handling](22-subscription-plan-changes-and-proration-handling) for the full `ChangeSubscriptionParam` and `withTimeProration` semantics; [Native Error Mapping and Platform Exceptions](23-native-error-mapping-and-platform-exceptions) for how each store's codes become typed failures; and [StoreKit Integration on iOS and macOS](20-storekit-integration-on-ios-and-macos) for the contrast that illuminates why the dialect seams exist. To see how the store is wired into the app, return to [Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration).