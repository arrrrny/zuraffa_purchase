Every store speaks its own failure language: StoreKit reports `storekit_no_response`, Play Billing reports `restore_transactions_failed`, and the plugin underneath them both speaks `IAPError`. This page documents how `zuraffa_purchase` translates those native failures into a single typed taxonomy, how each platform adapter classifies them, and where the boundary sits between the purchase domain's vocabulary and the subscription port's vocabulary. The scope is the error path only — the happy path, the event queue, and the store dialects are covered on their own pages.

## The Three-Tier Error Taxonomy

The error architecture is a stack of three vocabularies, each owned by a different layer, each meeting the next at a single translation seam. The **domain tier** is `PurchaseException`, the platform-neutral failure every app-facing call raises. The **adapter tier** is a family of subclasses — `IosPurchaseException`, `MacosPurchaseException`, `AndroidPurchaseException` — each of which *is a* `PurchaseException` but carries the store's own native code. The **port tier** is `SubscriptionException`, the vocabulary `zuraffa_subscriptions` documents, which the `PurchaseSubscriptionStore` adapter speaks on the way out so a consumer that catches one type catches every failure.

```mermaid
flowchart TD
    subgraph Native["Native Store"]
        A[IAPError<br/>code + message]
    end
    subgraph Adapter["Platform Adapter Tier"]
        B[StoreErrorFactory<br/>typedef seam]
        C[IosPurchaseException<br/>MacosPurchaseException<br/>AndroidPurchaseException]
    end
    subgraph Domain["Domain Tier"]
        D[PurchaseException<br/>code + message + recoverable]
        E[StoreApiPurchasePort<br/>status to exception]
    end
    subgraph Port["Subscription Port Tier"]
        F[PurchaseSubscriptionStore<br/>_translate]
        G[SubscriptionException<br/>code + message]
    end
    A --> B --> C --> D
    D --> E --> D
    D --> F --> G
```

The critical property of this stack is that the adapter-tier subclass **narrows without breaking**: because it extends `PurchaseException`, the domain contract holds, and because its `code` is the native code, a caller can still tell a StoreKit failure from a generic store error. Sources: [ios_purchase_exception.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_exception.dart#L1-L38), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L19-L33)

## The Domain Vocabulary: PurchaseException

`PurchaseException` is the contract every layer speaks. It carries three fields — a machine-readable `code` that is stable across releases, a human-readable `message`, and a `recoverable` flag that tells the caller whether retrying the same request makes sense. The class ships a table of eight codes, each one condition, and the documentation is explicit that the codes no longer share meaning with opposite recoverability the way an earlier release did.

| Code | Meaning | Recoverable |
|---|---|---|
| `cancelled` | the user dismissed the purchase sheet | yes |
| `product_unavailable` | the store does not offer the product | no |
| `store_unavailable` | the store cannot be reached at all | no |
| `store_error` | the store answered with an error | yes |
| `timeout` | the store did not settle in time | yes |
| `pending` | the purchase is deferred | yes |
| `plan_change_unsupported` | the store cannot replace a subscription | no |
| `plan_change_unknown` | the subscription being replaced is unknown | yes |

Two of these codes deserve attention because they are the ones most often confused. `store_unavailable` is the store that *cannot be reached* — retrying changes nothing, so it is not recoverable. `store_error` is the store that *answered* with an error — the same request may succeed later, so it is recoverable by default. The legacy factory `PurchaseException.storeUnavailable` survives as an alias of `storeError`: the name stayed, the code did not. Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L1-L18), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L50-L82), [CHANGELOG.md](packages/zuraffa_purchase/CHANGELOG.md#L22-L31)

The remaining factories are equally deliberate. `timeout` exists separately from `store_unavailable` because the sheet was opened and the store never answered — a different user-facing message and a different retry decision. `plan_change_unsupported` and `plan_change_unknown` exist so a plan change never silently degrades into a second purchase, which would leave the user with both entitlements and charge them twice. Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L84-L122)

## Native Error Mapping: The StoreErrorFactory Seam

The shared store core cannot depend on `in_app_purchase_storekit` or `in_app_purchase_android` — that would violate the acyclic dependency rule the federated topology enforces. So the mapping of a native `IAPError` is handed to the core through a **typedef seam**, `StoreErrorFactory`, which the platform adapter supplies when it builds the client. The core's own fallback is deliberately blunt: an error with no factory becomes a generic `store_error` carrying the native message and code as text.

```mermaid
sequenceDiagram
    participant Store as Native Store
    participant Client as InAppPurchaseStoreClient
    participant Factory as StoreErrorFactory
    participant Exc as *PurchaseException
    Store->>Client: queryProductDetails / buyNonConsumable
    Store-->>Client: IAPError(code, message)
    Client->>Factory: errorFactory(error)
    Factory->>Exc: fromNative(code, message)
    Exc-->>Client: PurchaseException subclass
    Client-->>Store: throws typed failure
```

The seam is wired identically in all three adapters: `createIosPurchaseStore` passes `IosPurchaseException.fromError`, `createMacosPurchaseStore` passes `MacosPurchaseException.fromError`, and `createAndroidPurchaseStore` passes `AndroidPurchaseException.fromError`. The client invokes the factory from a single private method, `_error`, which is the only place a native `IAPError` is converted. Sources: [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L34-L38), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L44-L45), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L214-L222)

The fallback path is not an afterthought — it is tested. When no factory is supplied, a native `storekit_no_response` surfaces as a plain `PurchaseException` with code `store_error`; when a factory is supplied, the same native error surfaces with the factory's code and recoverability. Both behaviours are pinned by the client test suite. Sources: [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L330-L377), [ios_purchase_store.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_store.dart#L16-L34), [android_purchase_store.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_store.dart#L16-L34), [macos_purchase_store.dart](packages/zuraffa_purchase_macos/lib/src/macos_purchase_store.dart#L16-L34)

## Platform Exception Subclasses

Each adapter package exports one exception class. The three are structurally identical — a `recoverableCodes` set, an `isRecoverable` predicate, a `fromNative` factory, and a `fromError` bridge from `IAPError` — and differ only in the codes they classify. This is the entire platform-specific error surface: the store's native taxonomy, frozen into a set.

| Class | Package | Recoverable codes |
|---|---|---|
| `IosPurchaseException` | `zuraffa_purchase_ios` | `storekit_no_response`, `channel-error` |
| `MacosPurchaseException` | `zuraffa_purchase_macos` | `storekit_no_response`, `channel-error` |
| `AndroidPurchaseException` | `zuraffa_purchase_android` | `restore_transactions_failed`, `channel-error` |

The recoverable sets are small by design. `channel-error` appears in all three because a platform-channel failure is transient across every store. StoreKit's `storekit_no_response` and Play Billing's `restore_transactions_failed` are the one store-specific code each platform treats as worth retrying. Every other native code — `storekit_unknown`, `billing_unknown` — falls through `isRecoverable` to `false`. Sources: [ios_purchase_exception.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_exception.dart#L14-L36), [macos_purchase_exception.dart](packages/zuraffa_purchase_macos/lib/src/macos_purchase_exception.dart#L14-L36), [android_purchase_exception.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_exception.dart#L14-L36)

## Recoverability: The Fail-Safe Default

The classification rule is uniform across all three subclasses and stated in each class's doc comment: **a code that is not listed is treated as non-recoverable**. This is a fail-safe default, not an oversight. An unknown failure is something the app has to look at, not something to retry blindly — a retry loop over an unrecognised native error would burn the user's patience and possibly their money. The per-adapter tests pin both directions of this rule: a listed code returns `true`, an unlisted code returns `false`, and `fromNative` stamps the resulting exception with the native code and the computed flag. Sources: [ios_purchase_exception.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_exception.dart#L4-L22), [ios_purchase_store_test.dart](packages/zuraffa_purchase_ios/test/ios_purchase_store_test.dart#L59-L72), [android_purchase_store_test.dart](packages/zuraffa_purchase_android/test/android_purchase_store_test.dart#L59-L75), [macos_purchase_store_test.dart](packages/zuraffa_purchase_macos/test/macos_purchase_store_test.dart#L59-L72)

## Errors That Originate Above the Native Layer

Not every `PurchaseException` comes from a native `IAPError`. Several are raised by the shared core itself, at points where the flow knows something the store does not. The **timeout** is raised by `InAppPurchaseStoreApi.purchase` when the terminal transaction never arrives within `purchaseTimeout` — the wait is armed before `startPurchase` so a StoreKit 2 transaction delivered in flight is not dropped, and if the future still resolves empty, the failure is a recoverable `timeout`, not a `store_error`. The **plan-change** failures are raised by the client: `_purchaseParam` throws `plan_change_unsupported` when a request replaces a subscription but no builder was supplied, and `_oldPurchase` throws `plan_change_unknown` when the store never reported the transaction being replaced. The StoreKit dialect raises `plan_change_unsupported` unconditionally for a replacement, because the App Store has no in-app product-change path; the Play dialect raises it only when the old purchase is not a Play Billing purchase. Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L49-L77), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L174-L212), [storekit_dialect.dart](packages/zuraffa_purchase_ios/lib/src/storekit_dialect.dart#L27-L48), [play_dialect.dart](packages/zuraffa_purchase_android/lib/src/play_dialect.dart#L30-L60)

The **port layer** adds the last three. `StoreApiPurchasePort.products` throws `store_unavailable` when `isAvailable()` is false; `purchase` throws `product_unavailable` when the catalog comes back empty, `cancelled` when the terminal transaction is cancelled, and `store_error` when it is failed — the failed transaction's `errorMessage` becomes the detail. These are status-to-exception mappings, not native-error mappings: the store has already resolved the outcome, and the port restates it in the domain's vocabulary. Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L36-L82), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L82-L98)

## From Native Code to Subscription Code: The Translation Boundary

The final translation happens at the `PurchaseSubscriptionStore` adapter, the piece that lets `zuraffa_subscriptions` use a real store. The port contract speaks `SubscriptionException`; the purchase domain speaks `PurchaseException`; the two meet in a single `_translate` wrapper around every port call. The wrapper catches only `PurchaseException` — any other error is a bug somewhere else and propagates unchanged — and restates the failure as a `SubscriptionException` carrying the same message. Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L95-L109), [spec.md](packages/zuraffa_purchase/specs/002-subscription-error-vocabulary/spec.md#L22-L48)

The code mapping is where the boundary bites. The subscription port's vocabulary is *smaller* than the purchase domain's: it has four codes, and only those four travel verbatim. Everything else — `store_error`, `timeout`, `plan_change_unsupported`, and every native code the adapter subclasses carry — is **downgraded to `store_unavailable`**, because an unknown failure is never a success. The `recoverable` flag does not survive the crossing either: `SubscriptionException` has no such field, so the flag is dropped at the boundary.

| Purchase code | Survives as | Reason |
|---|---|---|
| `cancelled` | `cancelled` | in the port vocabulary |
| `product_unavailable` | `product_unavailable` | in the port vocabulary |
| `store_unavailable` | `store_unavailable` | in the port vocabulary |
| `pending` | `pending` | in the port vocabulary |
| `store_error` | `store_unavailable` | not in the port vocabulary |
| `timeout` | `store_unavailable` | not in the port vocabulary |
| `plan_change_*` | `store_unavailable` | not in the port vocabulary |
| any native code | `store_unavailable` | not in the port vocabulary |

Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L111-L117), [port_code_vocabulary.dart](packages/zuraffa_purchase/lib/src/port_code_vocabulary.dart#L1-L21), [spec.md](packages/zuraffa_purchase/specs/002-subscription-error-vocabulary/spec.md#L100-L110)

## The Vocabulary Guard

The four-code set is not a comment — it is a **const set with a guard test**. `portCodeVocabulary` is the adapter's internal copy of `zuraffa_subscriptions`' vocabulary, and because the dependency is `^2.0.0`, a 2.x minor could add a code. The guard test in `purchase_subscription_store_test.dart` reads the installed `zuraffa_subscriptions` source, extracts every `SubscriptionException('...')` code by regex, and compares the result against both the const set and the codes the port's own factories produce. A dependency bump that adds a code fails the guard instead of silently disappearing into the `store_unavailable` fallback. The set is deliberately *not* exported from the package barrel — it is somebody else's vocabulary copied for translation, not a contract of this package. Sources: [port_code_vocabulary.dart](packages/zuraffa_purchase/lib/src/port_code_vocabulary.dart#L1-L21), [purchase_subscription_store_test.dart](packages/zuraffa_purchase/test/purchase_subscription_store_test.dart#L1-L57), [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L27-L39)

## Errors That Are Not PurchaseExceptions

Two failure types sit outside the taxonomy and are worth knowing about. The first is `PurchaseNotWired`, raised by `StoreApiPurchasePort._requireStore` when no platform adapter has been registered. It is **not** a `PurchaseException` — it lives in its own library so the port can raise it without importing the composition root, and it tells the developer to call the adapter's `register*PurchaseDependencies` before using the port. The second is the general rule already stated: any error that is not a `PurchaseException` — a `StateError` from a fake client, a bug in the adapter — propagates through every layer unchanged, because the translation wrappers catch only the typed failure. Sources: [purchase_not_wired.dart](packages/zuraffa_purchase/lib/src/purchase_not_wired.dart#L1-L14), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L95-L100), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L103-L109)

## Summary

The error architecture is a translation pipeline with one rule at every seam: **the native code travels verbatim until it meets a vocabulary that cannot hold it, and at that boundary it degrades to the safest available code rather than to a success**. The adapter subclasses preserve the native taxonomy for callers who want it; the subscription adapter flattens it to the port's four codes for callers who want one type to catch. Recoverability defaults to `false` everywhere a code is unknown, and the only guard against vocabulary drift is a test that reads the upstream source. For the domain-side taxonomy and its factories, see [Typed Failure Taxonomy and Error Translation](14-typed-failure-taxonomy-and-error-translation); for the transport seam the errors flow over, see [Store Client Transport and In-App Purchase Adapter](16-store-client-transport-and-in-app-purchase-adapter); for the store-specific dialects that raise the plan-change failures, see [Platform Dialect Seams and ISO-8601 Period Resolution](19-platform-dialect-seams-and-iso-8601-period-resolution).