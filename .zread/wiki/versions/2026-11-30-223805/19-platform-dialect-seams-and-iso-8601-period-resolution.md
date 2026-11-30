Native mobile billing systems expose fundamentally incompatible data structures, error codes, and subscription replacement workflows. Apple's **StoreKit** attaches subscription cadence to `SKProduct.subscriptionPeriod` and prohibits in-app subscription tier switching, whereas Google's **Play Billing** encodes cadence inside multi-phase `subscriptionOfferDetails` pricing arrays and supports prorated plan replacement. **Platform Dialect Seams and ISO-8601 Period Resolution** examines the architectural boundary in `zuraffa_purchase_platform` and its federated platform adapters that isolates these native variations, translates store-specific billing cadences into a unified **ISO-8601 duration string** (`P1M`, `P3M`, `P1Y`), and resolves those labels into concrete epoch-millisecond entitlement expirations.

## The Three Function-Typed Dialect Seams
Because `zuraffa_purchase_platform` sits at the center of a federated package topology, it depends only on the abstract `package:in_app_purchase` facade (`ProductDetails` and `PurchaseDetails`) and never imports `in_app_purchase_storekit` or `in_app_purchase_android` directly. To bridge native platform types without violating this acyclic dependency rule, `store_dialect.dart` defines three structural function typedefs that `InAppPurchaseStoreClient` accepts at construction time. Each seam targets a distinct dimension where StoreKit and Play Billing diverge, allowing the shared transport client to remain completely platform-agnostic while delegating platform-specific extraction to the owning adapter.

```mermaid
flowchart TD
    subgraph PlatformCore["zuraffa_purchase_platform (Shared Core)"]
        Client["InAppPurchaseStoreClient"]
        PeriodSeam["StorePeriodResolver<br/>String? Function(ProductDetails)"]
        ParamSeam["StorePurchaseParamBuilder<br/>PurchaseParam Function(...)"]
        ErrorSeam["StoreErrorFactory<br/>PurchaseException Function(IAPError)"]
        Parser["storePeriodDuration(String?)"]
    end

    subgraph IosAdapter["zuraffa_purchase_ios / _macos"]
        SKPeriod["storekitPeriod"]
        SKParam["storekitPurchaseParam"]
        IosErr["IosPurchaseException.fromError"]
    end

    subgraph AndroidAdapter["zuraffa_purchase_android"]
        PlayPeriod["playPeriod"]
        PlayParam["playPurchaseParam"]
        AndErr["AndroidPurchaseException.fromError"]
    end

    IosAdapter -->|wired in createIosPurchaseStore / createMacosPurchaseStore| Client
    AndroidAdapter -->|wired in createAndroidPurchaseStore| Client
    Client --> PeriodSeam
    Client --> ParamSeam
    Client --> ErrorSeam
    PeriodSeam --> Parser
```

The table below summarizes the three function typedefs, their exact Dart signatures, and their roles at the adapter boundary. While all three seams are injected together when constructing an `InAppPurchaseStoreClient`, `StorePeriodResolver` directly governs how product billing cadences are read and cached for entitlement expiry calculation.

| Dialect Seam | Dart Typedef Signature | Responsibility at the Client Boundary |
| --- | --- | --- |
| **`StorePeriodResolver`** | `String? Function(ProductDetails details)` | Extracts the subscription billing period as an ISO-8601 string (`P1M`, `P3M`, `P1Y`) or `null` for non-subscription products. |
| **`StorePurchaseParamBuilder`** | `PurchaseParam Function({required StorePurchaseRequest request, required ProductDetails product, required PurchaseDetails? oldPurchase})` | Constructs the plugin purchase parameter and handles or rejects subscription replacement when `oldPurchase` is present. |
| **`StoreErrorFactory`** | `PurchaseException Function(IAPError error)` | Translates native store error codes and messages into the domain's typed `PurchaseException` taxonomy. |

Sources: [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L1-L38), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L13-L45)

## Extracting Native Billing Periods: StoreKit vs. Play Billing
Each native store adapter implements `StorePeriodResolver` as a top-level pure function that pattern-matches on the concrete runtime type of `ProductDetails` emitted by `package:in_app_purchase`. If the product details do not match the expected platform subtype, or if the product is a one-time non-consumable rather than a subscription, the resolver returns `null`. This guarantees that `InAppPurchaseStoreClient` never performs unsafe downcasts and treats non-subscription products uniformly as having no recurring billing period.

### StoreKit Resolution on iOS and macOS
In `zuraffa_purchase_ios` and `zuraffa_purchase_macos`, the `storekitPeriod` function first verifies that `details` is an `AppStoreProductDetails` instance and then reads `details.skProduct.subscriptionPeriod`. StoreKit represents subscription intervals as an `SKProductSubscriptionPeriodWrapper` containing a `numberOfUnits` integer and an `SKSubscriptionPeriodUnit` enum (`day`, `week`, `month`, or `year`). The resolver formats these two fields directly into an ISO-8601 duration string `P<numberOfUnits><suffix>` by mapping each enum value to its corresponding single-letter suffix (`D`, `W`, `M`, `Y`). Thus, 1 month becomes `P1M`, 3 months becomes `P3M`, and 1 year becomes `P1Y`, while a product with `subscriptionPeriod == null` yields `null`.

Sources: [storekit_dialect.dart](packages/zuraffa_purchase_ios/lib/src/storekit_dialect.dart#L6-L25), [storekit_dialect_test.dart](packages/zuraffa_purchase_ios/test/storekit_dialect_test.dart#L47-L101)

### Play Billing Recurring Phase Resolution on Android
On Android, `playPeriod` in `zuraffa_purchase_android` faces a more complex structure because Google Play subscriptions are modeled as a list of `subscriptionOfferDetails`, each containing an ordered sequence of `pricingPhases`. A single subscription offer frequently begins with a non-recurring introductory phase—such as a 7-day free trial (`P7D` with `RecurrenceMode.nonRecurring`)—followed by the recurring phase (`P1M` with `RecurrenceMode.infiniteRecurring`). Using the active offer selected by `details.subscriptionIndex`, `playPeriod` delegates to the private helper `_recurringPhase`, which iterates through `offer.pricingPhases` and returns the first `PricingPhaseWrapper` whose `recurrenceMode` is not `RecurrenceMode.nonRecurring`. If an offer contains only non-recurring phases (or if `subscriptionIndex` is out of bounds), `playPeriod` returns `null`; otherwise, it returns `phase.billingPeriod`, which Play Billing already formats as an ISO-8601 duration string.

| Platform Adapter | Resolver Function | Native Source Field | Trial / Non-Recurring Handling | One-Off Product Result |
| --- | --- | --- | --- | --- |
| **iOS & macOS** | `storekitPeriod` | `AppStoreProductDetails.skProduct.subscriptionPeriod` | None (`SKProductSubscriptionPeriodWrapper` is always recurring) | `null` (`subscriptionPeriod == null`) |
| **Android** | `playPeriod` | `GooglePlayProductDetails.subscriptionOfferDetails[index].pricingPhases` | Skips phases where `recurrenceMode == RecurrenceMode.nonRecurring` via `_recurringPhase` | `null` (no recurring phase or invalid `subscriptionIndex`) |

Sources: [play_dialect.dart](packages/zuraffa_purchase_android/lib/src/play_dialect.dart#L6-L28), [play_dialect_test.dart](packages/zuraffa_purchase_android/test/play_dialect_test.dart#L10-L46)

## Caching Product Periods and Resolving Transaction Expiry
Native billing APIs report the subscription period on the **product**, not on individual historical **transactions** delivered over `purchaseStream`. To compute an `expiresAt` timestamp when a purchase or restore event arrives, `InAppPurchaseStoreClient` maintains an internal per-product cache `Map<String, String?> _periods`. Whenever the client resolves a `ProductDetails` instance—either during `queryProducts` or lazily inside `_product` when `startPurchase` is called for an uncached product ID—it invokes `_rememberProduct(details)`. This method caches both the raw `ProductDetails` in `_productDetails` and the resolved ISO-8601 period label (or `null`) from `periodResolver` in `_periods`.

```mermaid
sequenceDiagram
    participant Flow as InAppPurchaseStoreApi
    participant Client as InAppPurchaseStoreClient
    participant Resolver as StorePeriodResolver
    participant Cache as _periods / _productDetails
    participant Parser as storePeriodDuration

    alt Catalog Query (queryProducts)
        Flow->>Client: queryProducts(ids)
        Client->>Resolver: resolver(details)
        Resolver-->>Client: "P1M" / "P1Y" / null
        Client->>Cache: _rememberProduct(details) -> _periods[id] = label
        Client-->>Flow: List<StoreProduct> (with period: label)
    end

    Note over Client,Cache: Later, store emits PurchaseDetails on purchaseStream
    Client->>Client: _map(details)
    Client->>Cache: lookup _periods[details.productID]
    Client->>Parser: storePeriodDuration(cachedLabel)
    Parser-->>Client: Duration? (e.g. 31 days)
    Client->>Client: _expiresAt(details, purchasedAt)
    Client-->>Flow: StoreTransaction (with expiresAt)
```

When a `PurchaseDetails` object is mapped into a `StoreTransaction` via `_map`, `_expiresAt` first checks the transaction status: expiry is computed **only** when the status is `StoreTransactionStatus.purchased` or `StoreTransactionStatus.restored`. Pending, cancelled, or failed transactions return `null` for `expiresAt` because no valid entitlement has been granted. For `purchased` and `restored` transactions, the client looks up `_periods[details.productID]`, passes the cached label to `storePeriodDuration`, and—if a valid `Duration` is returned—adds `period.inMilliseconds` to `purchasedAt`. If the product was never queried before the transaction arrived (leaving no entry in `_periods`) or if the product has no recurring period (`null`), `expiresAt` remains `null`.

Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L47-L66), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L86-L105), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L224-L268), [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L156-L166)

## Strict ISO-8601 Parsing and Fixed-Length Resolution
Once a period label is cached—or when a consuming layer needs to convert a `Duration` back to a string—the shared core relies on `storePeriodDuration(String? label)` as its single, deterministic ISO-8601 parser. The parser applies the case-normalized regular expression `^P(\d+)([DWMY])$`, requiring an uppercase `P` prefix (after `.toUpperCase()`), a strictly positive integer multiplier (`count > 0`), and exactly one of the four unit letters `D`, `W`, `M`, or `Y`. Any `null` input, empty string, non-ISO human string (such as `"monthly"`), zero-count string (`"P0M"`), or unsupported unit returns `null` rather than throwing or guessing.

Because calendar months and years vary between 28 and 31 days, resolving an ISO-8601 period into a Dart `Duration` requires a deterministic day-count convention. `storePeriodDuration` deliberately adopts the exact same fixed-length constants used by `PurchaseSubscriptionStore` in the domain layer: **1 month = 31 days** and **1 year = 365 days**. Aligning these constants across the platform client and the domain subscription adapter ensures that whether an expiry is computed directly from a native store label or derived from a fallback `Duration`, the resulting millisecond offsets are identical.

| ISO-8601 Suffix | Unit | Fixed-Length Resolution in `storePeriodDuration` | Domain Fallback Alignment in `PurchaseSubscriptionStore` |
| --- | --- | --- | --- |
| `D` | Day | `Duration(days: count)` | Default unit for non-multiples of 31 or 365 (`P{days}D`) |
| `W` | Week | `Duration(days: 7 * count)` | Never emitted by `_label` (7 days is formatted as `P7D`) |
| `M` | Month | `Duration(days: 31 * count)` | Default fallback `billingPeriod = Duration(days: 31)`; multiples of 31 emit `P{n}M` |
| `Y` | Year | `Duration(days: 365 * count)` | Checked first in `_label`; multiples of 365 emit `P{n}Y` |

Sources: [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L40-L58), [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L559-L574), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L29-L52)

## Asymmetry Between Period Parsing and Label Synthesis
A subtle but critical property of the ISO-8601 pipeline is the deliberate asymmetry between what the system **reads** (`storePeriodDuration`) and what the domain adapter **writes** when synthesizing a fallback label (`PurchaseSubscriptionStore._label`). `storePeriodDuration` accepts `W` (`P1W` $\rightarrow$ 7 days) because a native store or external catalog might declare a weekly period. However, `_label` never generates a `W` suffix; instead, it evaluates divisibility in strict priority order: first checking if `period.inDays > 0 && days % 365 == 0` to emit `P{days ~/ 365}Y` (so 365 days becomes `P1Y` rather than `P365D`, and 730 days becomes `P2Y`), then checking `days > 0 && days % 31 == 0` to emit `P{days ~/ 31}M`, and falling back to `P{days}D` for everything else—including `Duration.zero`, which safely formats as `P0D` rather than being promoted to `P0M`. Furthermore, any store-declared period label on `CatalogProduct` takes precedence over a locally derived label in `fetchProducts`.

| Input `Duration` (`inDays`) | Synthesized Label (`_label`) | Re-Parsed Duration (`storePeriodDuration`) | Design Rationale |
| --- | --- | --- | --- |
| `365 days` | `P1Y` | `365 days` | Year divisibility (`% 365 == 0`) takes precedence over month divisibility |
| `730 days` | `P2Y` | `730 days` | Multi-year durations preserve the `Y` multiplier |
| `31 days` | `P1M` | `31 days` | Standard 31-day approximation for one month |
| `62 days` | `P2M` | `62 days` | Multi-month durations preserve the `M` multiplier |
| `7 days` | `P7D` | `7 days` | Written in days (`P7D`), though readable if declared as `P1W` |
| `0 days` | `P0D` | `null` (rejected by parser) | Degenerate zero duration stays in days (`P0D`), never `P0M` or `P0Y` |

Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L119-L129), [billing_period_label_test.dart](packages/zuraffa_purchase/test/billing_period_label_test.dart#L25-L95)

## Wiring Dialect Seams in Platform Factories
Each platform package exposes a factory function—`createIosPurchaseStore`, `createMacosPurchaseStore`, and `createAndroidPurchaseStore`—that binds the platform's period resolver, purchase parameter builder, and error factory into a default `InAppPurchaseStoreClient`, which is then wrapped in an `InAppPurchaseStoreApi`. When a caller provides a custom `StoreClient` (for example, a test double or custom transport), the factory bypasses `InAppPurchaseStoreClient` and passes the supplied `client` directly to `InAppPurchaseStoreApi`. For deeper details on how StoreKit and Play Billing purchases are constructed on each platform, see [StoreKit Integration on iOS and macOS](20-storekit-integration-on-ios-and-macos) and [Play Billing Integration on Android](21-play-billing-integration-on-android).

| Platform Factory | `periodResolver` | `purchaseParamBuilder` | `errorFactory` |
| --- | --- | --- | --- |
| `createIosPurchaseStore` | `storekitPeriod` | `storekitPurchaseParam` | `IosPurchaseException.fromError` |
| `createMacosPurchaseStore` | `storekitPeriod` | `storekitPurchaseParam` | `MacosPurchaseException.fromError` |
| `createAndroidPurchaseStore` | `playPeriod` | `playPurchaseParam` | `AndroidPurchaseException.fromError` |

Sources: [ios_purchase_store.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_store.dart#L7-L34), [macos_purchase_store.dart](packages/zuraffa_purchase_macos/lib/src/macos_purchase_store.dart#L7-L34), [android_purchase_store.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_store.dart#L7-L34)

## Where to Go Next
Having examined how platform dialect seams normalize native store differences and resolve ISO-8601 periods into transaction expirations, continue to [StoreKit Integration on iOS and macOS](20-storekit-integration-on-ios-and-macos) to explore the native StoreKit adapter internals, or review [Subscription Plan Changes and Proration Handling](22-subscription-plan-changes-and-proration-handling) and [Native Error Mapping and Platform Exceptions](23-native-error-mapping-and-platform-exceptions) for complete coverage of the remaining dialect seams.