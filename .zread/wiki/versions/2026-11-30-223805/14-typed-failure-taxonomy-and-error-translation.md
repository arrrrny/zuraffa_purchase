The purchase domain has exactly **one failure type** and **two translation boundaries**. `PurchaseException` is the type every layer raises, carrying a stable machine `code`, a human-readable `message` and a `recoverable` flag; the boundaries are where a native store error (`IAPError` from `package:in_app_purchase`) becomes a `PurchaseException`, and where a `PurchaseException` becomes the `SubscriptionException` that `zuraffa_subscriptions` documents. This page documents the taxonomy itself, the four sites where failures are born, and the two translations — the failure-side counterpart to the entity catalog in [Purchase Domain Entities and Value Objects](13-purchase-domain-entities-and-value-objects).

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L1-L33), [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L1-L25)

## One Type, Three Vocabularies

Three vocabularies meet in this package, and each is owned by a different party. The **native vocabulary** belongs to the store plugin — `in_app_purchase_storekit` and `in_app_purchase_android` report their own codes, and this package never rewrites the list. The **purchase vocabulary** belongs to `zuraffa_purchase` and is defined by the `PurchaseException` factories. The **port vocabulary** belongs to `zuraffa_subscriptions`, whose `SubscriptionException` factories are the source of truth; `zuraffa_purchase` keeps a *copy* of the four codes it forwards, in `portCodeVocabulary`, and a guard test fails when the copy drifts from the dependency.

Sources: [port_code_vocabulary.dart](packages/zuraffa_purchase/lib/src/port_code_vocabulary.dart#L1-L21), [purchase_subscription_store_test.dart](packages/zuraffa_purchase/test/purchase_subscription_store_test.dart#L9-L33)

```mermaid
flowchart LR
    subgraph native["native store vocabulary"]
        E["IAPError(code, message)"]
    end
    subgraph purchase["purchase domain vocabulary"]
        PE["PurchaseException(code, message, recoverable)"]
    end
    subgraph port["subscription port vocabulary"]
        SE["SubscriptionException(code, message)"]
    end
    E -->|"StoreErrorFactory"| PE
    PE -->|"PurchaseSubscriptionStore._translate"| SE
```

Sources: [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L34-L38), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L95-L109)

| Vocabulary | Owner | Type | Carries `recoverable`? |
| --- | --- | --- | --- |
| Native store codes | `in_app_purchase` plugin family | `IAPError.code` | No — derived from a per-platform allow-list |
| Purchase domain | `zuraffa_purchase` | `PurchaseException` | Yes |
| Subscription port | `zuraffa_subscriptions` | `SubscriptionException` | No — dropped at the boundary |

Sources: [ios_purchase_exception.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_exception.dart#L1-L22), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L19-L33)

## Anatomy of PurchaseException

`PurchaseException` is a plain `implements Exception` class with a `const` constructor taking `code`, `message` and a required `recoverable` flag, plus named factories for each condition. The class is deliberately small: there is no `cause`, no stack-trace decoration and no sealed hierarchy in the domain package — the *subclassing* happens one layer down, in the platform adapters, where a store's native code is preserved by extending this type rather than by encoding it in a string.

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L19-L33)

```mermaid
classDiagram
    class PurchaseException {
        +String code
        +String message
        +bool recoverable
        +toString() String
    }
    class IosPurchaseException {
        +Set recoverableCodes
        +fromNative(code, message)$
        +fromError(error)$
    }
    class MacosPurchaseException {
        +Set recoverableCodes
        +fromNative(code, message)$
        +fromError(error)$
    }
    class AndroidPurchaseException {
        +Set recoverableCodes
        +fromNative(code, message)$
        +fromError(error)$
    }
    PurchaseException <|-- IosPurchaseException
    PurchaseException <|-- MacosPurchaseException
    PurchaseException <|-- AndroidPurchaseException
```

Sources: [ios_purchase_exception.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_exception.dart#L14-L37), [macos_purchase_exception.dart](packages/zuraffa_purchase_macos/lib/src/macos_purchase_exception.dart#L14-L37), [android_purchase_exception.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_exception.dart#L14-L37)

The code table below is the contract. It is reproduced in the class's own doc comment, in the package README, and it is the list a caller branches on; the `Recoverable` column is the factory's default, not a runtime property of the store.

| Code | Meaning | Recoverable | Raised by |
| --- | --- | --- | --- |
| `cancelled` | the user dismissed the purchase sheet | yes | `StoreApiPurchasePort` |
| `product_unavailable` | the store does not offer the product | no | `StoreApiPurchasePort`, `InAppPurchaseStoreClient` |
| `store_unavailable` | the store cannot be reached at all | no | `StoreApiPurchasePort` |
| `store_error` | the store answered with an error | yes (overridable) | `StoreApiPurchasePort`, `InAppPurchaseStoreClient` |
| `timeout` | the store did not settle in time | yes | `InAppPurchaseStoreApi` |
| `pending` | the purchase is deferred | yes | factory only — no production raising site |
| `plan_change_unsupported` | the store cannot replace a subscription | no | `InAppPurchaseStoreClient`, StoreKit/Play dialects |
| `plan_change_unknown` | the subscription being replaced is unknown | yes | `InAppPurchaseStoreClient` |

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L9-L18), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L56-L82), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L69-L76)

One historical trap is worth naming explicitly: `PurchaseException.storeUnavailable` still exists, but it is now an **alias of `storeError`** and carries the `store_error` code. The *name* survived a rename; the *code* did not. A caller that branches on the string `store_unavailable` must use `storeNotAvailable()`, which is the store that cannot be reached and nothing else.

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L50-L82), [CHANGELOG.md](packages/zuraffa_purchase/CHANGELOG.md#L22-L31)

## Recoverability Is a Per-Condition Decision

`recoverable` answers one question — *can the caller sensibly retry the same request?* — and the three store-connectivity codes are the clearest illustration of why they cannot share a value. An unreachable store is **not** recoverable, because the store is not there and retrying the identical request changes nothing. A store that *answers* with an error **is** recoverable by default, because the same request may succeed later. A timeout is recoverable and is deliberately distinct from both: the sheet was opened and the store never answered, so the caller may show a different message and make a different retry decision.

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L50-L93)

| Condition | Code | Recoverable | Why |
| --- | --- | --- | --- |
| Store unreachable | `store_unavailable` | no | retrying the same request changes nothing |
| Store answered with an error | `store_error` | yes (default) | the same request may succeed later |
| Store never settled | `timeout` | yes | the sheet opened; a later attempt may settle |
| Unknown native code | *native code* | no | an unknown failure is something to look at, not retry blindly |

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L61-L93), [ios_purchase_exception.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_exception.dart#L5-L22)

The flag is advisory at the boundary, not structural: `SubscriptionException` has no `recoverable` field, so the flag is **dropped** when a purchase failure crosses into the subscription port. The spec states this as an explicit non-goal — the port is not widened to carry it.

Sources: [spec.md](packages/zuraffa_purchase/specs/002-subscription-error-vocabulary/spec.md#L108-L110), [spec.md](packages/zuraffa_purchase/specs/002-subscription-error-vocabulary/spec.md#L179-L181)

## Where a Failure Is Born

Failures originate at four distinct layers, and knowing which layer raised one tells you what the caller can do about it. The composition root raises `PurchaseNotWired` when no adapter registered a store; the port adapter raises the four *domain* conditions (`store_unavailable`, `product_unavailable`, `cancelled`, `store_error`); the shared store flow raises `timeout` and the plan-change conditions; and the native error factory converts the plugin's `IAPError` into a `PurchaseException` subclass.

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L15-L37), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L36-L100)

```mermaid
flowchart TD
    A["app: service.purchase(intent)"] --> B{"store registered?"}
    B -- "no" --> C["PurchaseNotWired"]
    B -- "yes" --> D["StoreApiPurchasePort.purchase"]
    D --> E["products(): isAvailable()"]
    E -- "false" --> F["store_unavailable"]
    E -- "true" --> G{"catalog empty?"}
    G -- "yes" --> H["product_unavailable"]
    G -- "no" --> I["StoreApi.purchase"]
    I --> J["InAppPurchaseStoreApi: wait for terminal"]
    J --> K["InAppPurchaseStoreClient.startPurchase"]
    K --> L["native IAPError via StoreErrorFactory"]
    K --> M["plan_change_unsupported / plan_change_unknown"]
    J -- "no terminal in time" --> N["timeout"]
    I -- "cancelled" --> O["cancelled"]
    I -- "failed" --> P["store_error"]
```

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L56-L82), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L49-L77), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L107-L121)

| Layer | Type raised | Codes produced | Canonical file |
| --- | --- | --- | --- |
| Composition root | `PurchaseNotWired` | — (its own type) | `di.dart` |
| Port adapter | `PurchaseException` | `store_unavailable`, `product_unavailable`, `cancelled`, `store_error` | `store_api_purchase_port.dart` |
| Store flow | `PurchaseException` | `timeout` | `in_app_purchase_store_api.dart` |
| Transport client | `PurchaseException` (+ platform subclass) | `product_unavailable`, `store_error`, `plan_change_*`, native codes | `in_app_purchase_client.dart` |
| Platform dialect | `PurchaseException` | `plan_change_unsupported` | `storekit_dialect.dart`, `play_dialect.dart` |

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L36-L100), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L107-L222), [storekit_dialect.dart](packages/zuraffa_purchase_ios/lib/src/storekit_dialect.dart#L34-L48)

Note the ordering inside `StoreApiPurchasePort.purchase`: it calls `products()` first, so an unavailable store surfaces as `store_unavailable` before the catalog is even consulted, and only a reachable store with an empty catalog produces `product_unavailable`. The port's contract states that ids the store does not offer are *absent from the result* rather than an error — `product_unavailable` is the purchase-path consequence of that absence, not a catalog-query failure.

Sources: [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L13-L26), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L56-L65)

## Native Error Translation: The StoreErrorFactory Seam

The shared core cannot depend on `in_app_purchase_storekit` or `in_app_purchase_android`, so it does not know their error codes. Instead it declares a **seam** — `typedef StoreErrorFactory = PurchaseException Function(IAPError error)` — and each platform adapter supplies the mapping when it builds its store. The fallback, when no factory is supplied, is `PurchaseException.storeError('${error.message} (${error.code})')`: the native code survives inside the message, and the condition is the generic recoverable one.

Sources: [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L34-L38), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L214-L222)

Each adapter then subclasses `PurchaseException` so the native code becomes the `code` itself, and decides recoverability from a small allow-list. The rule is uniform across the three adapters: a code in the list is worth retrying, and **anything not listed is non-recoverable** — an unknown failure is something the app has to look at, not something to retry blindly.

Sources: [ios_purchase_exception.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_exception.dart#L4-L36), [android_purchase_exception.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_exception.dart#L4-L36)

| Adapter | Native codes treated as recoverable | Factory entry point |
| --- | --- | --- |
| iOS (`in_app_purchase_storekit`) | `storekit_no_response`, `channel-error` | `IosPurchaseException.fromError` |
| macOS (`in_app_purchase_storekit`) | `storekit_no_response`, `channel-error` | `MacosPurchaseException.fromError` |
| Android (`in_app_purchase_android`) | `restore_transactions_failed`, `channel-error` | `AndroidPurchaseException.fromError` |

Sources: [ios_purchase_exception.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_exception.dart#L16-L36), [macos_purchase_exception.dart](packages/zuraffa_purchase_macos/lib/src/macos_purchase_exception.dart#L16-L36), [android_purchase_exception.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_exception.dart#L16-L36)

The wiring is one line per adapter: the platform factory passes `errorFactory: IosPurchaseException.fromError` (or the Android/macOS equivalent) into the shared `InAppPurchaseStoreClient`, alongside the period resolver and the purchase-parameter builder. A test double can inject its own factory to prove the seam is honoured — the platform test injects one that prefixes the code and forces `recoverable: false`, and asserts both values arrive intact.

Sources: [ios_purchase_store.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_store.dart#L16-L34), [android_purchase_store.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_store.dart#L16-L34), [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L330-L357)

## The Second Translation: Purchase Domain → Subscription Port

The second boundary exists because the two packages disagree about which exception type a caller catches. `SubscriptionStorePort` documents `SubscriptionException`, and `SubscriptionController` catches `on SubscriptionException` at four call sites; a raw `PurchaseException` escaping the adapter would be missed by a consumer that follows the documented contract. `PurchaseSubscriptionStore` therefore wraps every port call in `_translate`, which catches **only** `PurchaseException` and rethrows it as `SubscriptionException(code, message)` — same machine code, same message, different type.

Sources: [spec.md](packages/zuraffa_purchase/specs/002-subscription-error-vocabulary/spec.md#L12-L35), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L95-L109)

```mermaid
flowchart TD
    A["port call: products / purchase / restore / finish"] --> B{"throws PurchaseException?"}
    B -- "no" --> C["propagates unchanged"]
    B -- "yes" --> D{"code in portCodeVocabulary?"}
    D -- "yes" --> E["SubscriptionException(same code, same message)"]
    D -- "no" --> F["SubscriptionException('store_unavailable', same message)"]
```

Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L103-L117), [port_code_vocabulary.dart](packages/zuraffa_purchase/lib/src/port_code_vocabulary.dart#L15-L20)

| Incoming code | Outgoing code | Rule |
| --- | --- | --- |
| `cancelled` | `cancelled` | verbatim |
| `product_unavailable` | `product_unavailable` | verbatim |
| `store_unavailable` | `store_unavailable` | verbatim |
| `pending` | `pending` | verbatim |
| anything else (e.g. `teapot`) | `store_unavailable` | an unknown failure is never a success |
| not a `PurchaseException` | *unchanged* | only the typed failure is translated |

Sources: [spec.md](packages/zuraffa_purchase/specs/002-subscription-error-vocabulary/spec.md#L132-L143), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L111-L117)

Two properties of this translation are easy to get wrong and are pinned by tests. First, the **message survives**: the store's own error text is carried across, so the original detail is not lost. Second, **non-`PurchaseException` errors propagate untouched** — a `FormatException` from a bug in the adapter stays a `FormatException` and never masquerades as a store failure. The acceptance test for this asserts exactly that pair of facts.

Sources: [spec.md](packages/zuraffa_purchase/specs/002-subscription-error-vocabulary/spec.md#L102-L106), [a11_test.dart](packages/zuraffa_purchase/test/tdd/002-subscription-error-vocabulary/a11_test.dart#L22-L41)

The vocabulary copy is guarded rather than trusted. `portCodeVocabulary` is a hand-maintained set of the four codes the port forwards, and `purchase_subscription_store_test.dart` compares it twice: once against the codes the installed `SubscriptionException` factories actually produce, and once against the codes parsed out of the installed package's source. A `zuraffa_subscriptions` bump that adds a code therefore fails the guard instead of silently falling into the `store_unavailable` fallback.

Sources: [port_code_vocabulary.dart](packages/zuraffa_purchase/lib/src/port_code_vocabulary.dart#L1-L14), [purchase_subscription_store_test.dart](packages/zuraffa_purchase/test/purchase_subscription_store_test.dart#L34-L57)

## Status Is Not Failure

`PurchaseStatus` and `PurchaseException` overlap in two values, and the overlap is intentional but asymmetric. `pending` is a **status** the port resolves with — a deferred purchase is not a failure, and the port contract says so explicitly — while `PurchaseException.pending()` exists for an adapter that must raise instead. `cancelled` is likewise both a status and a code, but on the purchase path the status is *converted* into the exception, so a caller of `purchase()` sees a thrown `cancelled` and never an outcome in that state. `failed` is the mirror image: the purchase path throws `store_error` for it, so an outcome carrying `PurchaseStatus.failed` can only arrive through `restore()`, where a replayed transaction is reported rather than raised.

Sources: [purchase_status.dart](packages/zuraffa_purchase/lib/src/purchase_status.dart#L1-L22), [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L20-L29), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L73-L81)

| Channel | Type | Values | Reaches the app via |
| --- | --- | --- | --- |
| Outcome status | `PurchaseStatus` | `purchased`, `restored`, `pending`, `cancelled`, `failed` | a returned `PurchaseOutcome` |
| Raised failure | `PurchaseException.code` | 8 domain codes + native codes | a thrown exception |
| Overlap | both | `pending`, `cancelled` | status on restore, code on the purchase path |

Sources: [purchase_status.dart](packages/zuraffa_purchase/lib/src/purchase_status.dart#L5-L21), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L9-L18), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L102-L118)

## What a Raised Failure Never Does

The taxonomy's most load-bearing invariant is negative: **a raised failure grants nothing**. There is no return value beside a thrown `PurchaseException`, so a caller cannot accidentally treat a failure as a purchase, and the spec states that a raised typed failure must not be reported as one. The U12 behaviour test enforces this by driving a real `StoreApiPurchasePort` over a scriptable store for a product the store does not offer, then asserting that `product_unavailable` was raised — twice in the collected set, once from the factory list and once from the live call — and that no outcome was produced.

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L1-L4), [spec.md](packages/zuraffa_purchase/specs/001-purchase-store/spec.md#L229-L233), [u12_test.dart](packages/zuraffa_purchase/test/tdd/001-purchase-store/u12_test.dart#L20-L58)

Two adjacent behaviours complete the picture. `finish` is **idempotent by contract**, so a transaction the store does not know is a no-op rather than an error — the absence of a failure is deliberate there. And an unwired port fails **loudly** with `PurchaseNotWired`, whose message names the registration call that fixes it, so a mis-registered adapter surfaces at the first purchase instead of hanging or silently doing nothing.

Sources: [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L31-L35), [purchase_not_wired.dart](packages/zuraffa_purchase/lib/src/purchase_not_wired.dart#L1-L14), [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L50-L61)

## Where to Go Next

The failure taxonomy is the negative space of the domain; the positive space is documented in [Purchase Domain Entities and Value Objects](13-purchase-domain-entities-and-value-objects), and the expiry/period side of the same outcomes in [Subscription Entitlement Mapping and Billing Periods](15-subscription-entitlement-mapping-and-billing-periods). For the layer that raises most of these codes, read [Store Client Transport and In-App Purchase Adapter](16-store-client-transport-and-in-app-purchase-adapter); for the per-platform subclasses and their allow-lists, read [Native Error Mapping and Platform Exceptions](23-native-error-mapping-and-platform-exceptions); and for the `PurchaseNotWired` safeguard in particular, read [Lazy Store Resolution and Unwired Port Safeguards](12-lazy-store-resolution-and-unwired-port-safeguards).