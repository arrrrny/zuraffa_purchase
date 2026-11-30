This page dissects the **transport layer** of the shared store core — the seam that isolates the domain purchase flow from `package:in_app_purchase`, and the concrete adapter that translates the plugin's `ProductDetails` and `PurchaseDetails` into the package's own store vocabulary. It is the boundary where a platform-agnostic flow meets a concrete billing SDK, and where the store-specific knowledge the core cannot hold is injected from the outside. The scope here is the `StoreClient` contract, the `InAppPurchaseStoreClient` adapter, and the three dialect seams it consumes; the event buffering that sits above it and the per-store native details are covered on their own pages.

## Two Layers of Transport: Contract and Flow

The store core is deliberately split into two cooperating layers, and understanding that split is the key to reading everything else. The lower layer is a **transport seam** — `StoreClient` — a narrow interface that issues primitive commands to a store and exposes a raw transaction stream. The upper layer is `InAppPurchaseStoreApi`, which implements the domain-facing `StoreApi` contract by orchestrating the *flow* — waiting for a terminal transaction, settling a restore, acknowledging a purchase — on top of whatever `StoreClient` it is given. The flow is store-agnostic; only the transport knows how to talk to a specific SDK.

```mermaid
graph TD
    subgraph Domain["App-facing package (zuraffa_purchase)"]
        PORT["PurchasePort / StoreApi contract"]
    end
    subgraph Core["Shared store core (zuraffa_purchase_platform)"]
        API["InAppPurchaseStoreApi<br/>the flow"]
        SEAM["StoreClient<br/>transport seam"]
        Q["StoreEventQueue<br/>event buffer"]
    end
    subgraph Adapter["Platform adapter (in_app_purchase)"]
        CLIENT["InAppPurchaseStoreClient<br/>the adapter"]
        DIALECT["Dialect seams<br/>periodResolver · purchaseParamBuilder · errorFactory"]
    end
    subgraph Native["Native billing"]
        IAP["package:in_app_purchase"]
        SK["StoreKit (iOS/macOS)"]
        PB["Play Billing (Android)"]
    end

    PORT --> API
    API --> Q
    Q --> SEAM
    SEAM --> CLIENT
    CLIENT --> DIALECT
    CLIENT --> IAP
    IAP --> SK
    IAP --> PB
```

The `StoreClient` interface is intentionally minimal — five members that map one-to-one onto store primitives — so that the same flow can run over the bundled plugin, over a native shell the app supplies, or over a fake in a test. The domain never imports `package:in_app_purchase`; it only ever sees `StoreApi`, and the transport seam is what makes that substitution possible.
Sources: [store_client.dart](packages/zuraffa_purchase_platform/lib/src/store_client.dart#L5-L39), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L6-L40)

## The StoreClient Contract

`StoreClient` is an abstract interface with a const constructor, five members, and no state. Its design encodes a deliberate separation between *commands* and *events*: `startPurchase` and `restore` only report whether the store **accepted** the request, while the actual outcomes — purchases, restores, and the replay of unfinished transactions — all arrive asynchronously on `transactionStream`. This is why the flow layer must arm its wait *before* issuing the command, a race the next page examines in depth.

| Member | Kind | Contract |
| --- | --- | --- |
| `transactionStream` | `Stream<List<StoreTransaction>>` | The store's transaction feed — purchases, restores, and unfinished-transaction replay all arrive here. |
| `isAvailable()` | `Future<bool>` | Whether the store can be reached at all. |
| `queryProducts(ids)` | `Future<List<StoreProduct>>` | The products the store offers; ids it does not offer are simply absent. |
| `startPurchase(request)` | `Future<void>` | Starts the purchase; the outcome arrives on the stream, this only reports acceptance. |
| `restore({applicationUserName})` | `Future<void>` | Asks the store to replay owned purchases; replayed transactions arrive on the stream. |
| `complete(transactionId)` | `Future<void>` | Acknowledges a transaction so the store stops replaying it; an unknown id is a no-op. |

The stream is typed as a `List` per emission because the underlying plugin delivers batches — a single `purchaseStream` event can carry several `PurchaseDetails` at once. Keeping the batch shape at the seam, rather than flattening it, preserves the plugin's own delivery semantics for the queue above.
Sources: [store_client.dart](packages/zuraffa_purchase_platform/lib/src/store_client.dart#L10-L39)

## InAppPurchaseStoreClient: The Adapter

`InAppPurchaseStoreClient` is the concrete `StoreClient` that speaks StoreKit (macOS/iOS) and Play Billing (Android) through `package:in_app_purchase`, whose own federated siblings supply the native side. The client owns the *dialect translation* — mapping `ProductDetails` and `PurchaseDetails` onto the package's store types — while the flow lives one layer up. Its constructor accepts an injectable `InAppPurchase` (defaulting to `InAppPurchase.instance`), an injectable epoch-millis clock, and the three optional dialect seams, which makes the whole adapter trivially substitutable in a test.

The client holds three pieces of state, each with a distinct lifetime and purpose. `_byTransactionId` remembers every `PurchaseDetails` it has seen so a transaction can be acknowledged later. `_periods` remembers the billing-period label per product, because the store reports the period *with the product*, not with the transaction — this label is what turns a bare transaction into a purchase with an expiry. `_productDetails` caches resolved product details so that buying a product the app just listed does not trigger a second store query.

```mermaid
sequenceDiagram
    participant Flow as InAppPurchaseStoreApi
    participant Client as InAppPurchaseStoreClient
    participant Plugin as InAppPurchase
    participant Cache as _productDetails

    Flow->>Client: startPurchase(request)
    Client->>Cache: _product(productId)
    alt cached from a prior catalog query
        Cache-->>Client: ProductDetails (reuse)
    else never seen
        Client->>Plugin: queryProductDetails({productId})
        Plugin-->>Client: ProductDetails
        Client->>Cache: _rememberProduct(details)
    end
    Client->>Plugin: buyNonConsumable(purchaseParam)
    alt store refused
        Plugin-->>Client: false
        Client-->>Flow: throw storeError
    else accepted
        Plugin-->>Client: true
        Client-->>Flow: void (outcome arrives on stream)
    end
```

`queryProducts` translates the plugin's `ProductDetailsResponse` into `StoreProduct` values, and its price handling is deliberate: it uses `rawPrice` scaled to micro-units via `(details.rawPrice * 1000000).round()` rather than the locale-formatted `price`, because the formatted string is not parseable in every locale. A non-null `response.error` is translated through the error factory before any product is read.
Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L29-L105), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L123-L143)

## The Product Cache and Purchase Launch

`startPurchase` resolves the product through `_product`, which returns the cached `ProductDetails` when present and otherwise issues a single `queryProductDetails` for the missing id, remembering the result. If the store returns no matching product, the client raises `productUnavailable` before ever calling the plugin. This cache is refreshed by any catalog query, so the common "list then buy" path never queries the store twice for the same product.

When the store accepts the request, `buyNonConsumable` returns `true` and `startPurchase` completes normally — the outcome itself arrives later on the stream. When the store refuses (`false`), the client raises a `storeError`; the client never fabricates a transaction, it only reports acceptance.
Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L107-L143)

## Restore and Idempotent Completion

`restore` is a thin pass-through to `purchases.restorePurchases`, forwarding the optional `applicationUserName` so the store replays purchases made under the same account id. `complete` is where the adapter's care shows: it is fully idempotent. A transaction the store does not know is a no-op; a **pending** transaction cannot be completed and is skipped; and a purchase whose `pendingCompletePurchase` is already `false` has been acknowledged and is skipped. Only a genuinely outstanding, non-pending transaction reaches `completePurchase`, after which its entry is removed from `_byTransactionId` so it is never finished twice. This is necessary because the plugin throws when a purchase cannot be finished, so the documented no-op contract has to be decided in the adapter.
Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L145-L165)

## The Three Dialect Seams

The shared core cannot depend on the federated siblings that carry store-specific knowledge, so the adapter accepts that knowledge through three injectable seams defined in `store_dialect.dart`. Each is a `typedef` — a function shape — so a platform adapter supplies a plain function and the core stays free of any native import.

| Seam | Signature | Responsibility |
| --- | --- | --- |
| `StorePeriodResolver` | `String? Function(ProductDetails)` | Reads the ISO-8601 billing period of a product (`P1M`, `P3M`, `P1Y`), or `null` for a non-subscription. |
| `StorePurchaseParamBuilder` | `PurchaseParam Function({request, product, oldPurchase})` | Builds the plugin's purchase parameter, including the plan-change when the request replaces a subscription. |
| `StoreErrorFactory` | `PurchaseException Function(IAPError)` | Maps a native store error onto the domain's typed failure. |

The rationale is federated: the period lives on the *federated* product details (`AppStoreProductDetails.skProduct.subscriptionPeriod` on StoreKit, `GooglePlayProductDetails.subscriptionOfferDetails` on Play Billing), and the plan-change parameter is equally federated (`GooglePlayPurchaseParam` with `ChangeSubscriptionParam` on Android, no product-change path at all on the App Store). Because the shared core depends on neither sibling, the platform adapter that owns the store supplies all three.
Sources: [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L4-L38)

## Mapping PurchaseDetails to StoreTransaction

The heart of the adapter is `_map`, which converts each plugin `PurchaseDetails` into a `StoreTransaction` and records the raw details in `_byTransactionId` for later completion. The mapping is total: a missing `purchaseID` is replaced by a derived stable id (product id plus purchase date), a missing or unparseable `transactionDate` falls back to the injectable clock, and the plugin's `PurchaseStatus` is translated exhaustively into the domain's `StoreTransactionStatus`.

| Plugin `PurchaseStatus` | `StoreTransactionStatus` |
| --- | --- |
| `purchased` | `purchased` |
| `restored` | `restored` |
| `pending` | `pending` |
| `canceled` | `cancelled` |
| `error` | `failed` |

The `receipt` is taken from `verificationData.serverVerificationData`, and `needsFinish` mirrors `pendingCompletePurchase`. Expiry is computed by `_expiresAt`: only for `purchased` or `restored` transactions, and only when a period was remembered for the product — it is the purchase timestamp plus one billing period in milliseconds. A one-off product, or a product this client never saw, yields a `null` expiry.
Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L237-L291)

## Plan-Change Parameter Building and Refusal

`_purchaseParam` centralizes the plan-change decision. When no builder is supplied and the request names an `oldPurchaseId`, the client refuses with `planChangeUnsupported` rather than buying the target plan as a second, separate purchase — which would leave the user holding both entitlements. When a builder exists, the request, product, and the plugin's own details for the replaced transaction are handed to it. `_oldPurchase` resolves those details from `_byTransactionId`, and if the store never reported the named transaction (usually because it was not replayed at launch), it raises `planChangeUnknown`. The store must report the old transaction before it can be replaced.
Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L167-L212)

## Error Translation

`_error` is the single point where a native `IAPError` becomes a domain failure. If an `errorFactory` was supplied, the platform's own taxonomy decides the mapping — including whether the failure is worth retrying; otherwise the client falls back to a generic `storeError` carrying the message and code. An unknown native code is therefore treated as non-recoverable by default, never retried blindly.
Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L214-L222), [android_purchase_exception.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_exception.dart#L4-L36)

## How Platform Adapters Wire the Seams

The seams are supplied by each platform adapter's store factory, which constructs an `InAppPurchaseStoreClient` with the store-specific functions and wraps it in an `InAppPurchaseStoreApi`. The registration functions then bind the resulting `StoreApi` as an eager singleton, so the transaction stream is live from app start — a transaction replayed on launch is only delivered to a listener that was already subscribed. The two adapters differ only in which dialect functions they pass.

| Concern | Android factory | iOS factory |
| --- | --- | --- |
| `periodResolver` | `playPeriod` | `storekitPeriod` |
| `purchaseParamBuilder` | `playPurchaseParam` | `storekitPurchaseParam` |
| `errorFactory` | `AndroidPurchaseException.fromError` | `IosPurchaseException.fromError` |

On Android, `playPeriod` reads the recurring pricing phase (skipping a non-recurring free-trial phase) and `playPurchaseParam` builds a `GooglePlayPurchaseParam` with `ChangeSubscriptionParam` and `withTimeProration`. On iOS, `storekitPeriod` formats `SKProduct.subscriptionPeriod` into an ISO-8601 label, and `storekitPurchaseParam` refuses any plan change outright because the App Store has no in-app product-change path. The shared core imports none of these — it only sees the three function pointers.
Sources: [android_purchase_store.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_store.dart#L16-L34), [ios_purchase_store.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_store.dart#L16-L34), [register.dart](packages/zuraffa_purchase_android/lib/src/register.dart#L14-L32), [play_dialect.dart](packages/zuraffa_purchase_android/lib/src/play_dialect.dart#L12-L60), [storekit_dialect.dart](packages/zuraffa_purchase_ios/lib/src/storekit_dialect.dart#L12-L48)

## The Dependency Boundary and the Test Seam

The platform package depends only on the pure-Dart `in_app_purchase` facade, not on any native sibling, so an Android consumer never pulls a StoreKit plugin it cannot use — the native implementation is pinned by the adapter that owns it. This same boundary is what makes the adapter testable: because the plugin's API is a static singleton, a test substitutes a `FakeInAppPurchasePlatform` that extends `InAppPurchasePlatform` and scripts the purchase stream, catalog, availability, and acceptance, then drives the real `InAppPurchaseStoreClient` against it. The injectable clock and the three seams mean the adapter's mapping, caching, and refusal logic are all exercised without a real store.
Sources: [pubspec.yaml](packages/zuraffa_purchase_platform/pubspec.yaml#L13-L22), [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L12-L60)

## Where to Go Next

The transport and adapter described here are the foundation the rest of the store core builds on. To understand how the raw `transactionStream` becomes a single terminal purchase and a settled restore, continue to [Sequence-Guarded Event Queue and Race Prevention](17-sequence-guarded-event-queue-and-race-prevention). For the waiting and quiet-window behavior that sits above the queue, read [Terminal Purchase Waiting and Quiet-Window Restore Flow](18-terminal-purchase-waiting-and-quiet-window-restore-flow). The ISO-8601 period label produced by the resolver is parsed in detail on [Platform Dialect Seams and ISO-8601 Period Resolution](19-platform-dialect-seams-and-iso-8601-period-resolution). The native sides that the dialect functions read are covered by [StoreKit Integration on iOS and macOS](20-storekit-integration-on-ios-and-macos) and [Play Billing Integration on Android](21-play-billing-integration-on-android), while the error taxonomy the `errorFactory` produces is detailed in [Native Error Mapping and Platform Exceptions](23-native-error-mapping-and-platform-exceptions). To see how the `StoreApi` contract this adapter implements is bound into dependency injection, return to [Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration).