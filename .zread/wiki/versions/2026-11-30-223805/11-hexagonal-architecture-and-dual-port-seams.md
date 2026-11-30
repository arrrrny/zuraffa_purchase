The `zuraffa_purchase` family is a ports-and-adapters system, but with a deliberate asymmetry: it exposes **two ports at two different altitudes** instead of one. `PurchasePort` is the *primary* (driving) port the application calls; `StoreApi` is the *secondary* (driven) port that platform adapters implement. A single bridge class, `StoreApiPurchasePort`, is the only place in the codebase where the store's dialect and the domain's vocabulary are permitted to meet. This page describes the shape of that hexagon, the contract of each port, the responsibilities the bridge absorbs, and the compile-time rule that keeps the boundary from eroding.

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L1-L25)

## The Hexagon and Its Two Ports

In strict hexagonal terms, the application core is the purchase domain: the entities (`CatalogProduct`, `PurchaseIntent`, `PurchaseOutcome`, `PurchaseStatus`), the `PurchaseService` facade, and the `PurchaseSubscriptionStore` adapter. None of them performs I/O. `PurchasePort` is the **primary port** — the contract the app drives, expressed entirely in domain types. `StoreApi` is the **secondary port** — the contract the outside world implements, expressed in the store's own vocabulary. The package barrel states the split as two layers, and the split is not cosmetic: the first layer is pure Dart, the second is where every platform concern is allowed to live.

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L1-L25), [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L5-L36), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L1-L47)

Before reading the diagram, one convention: a solid arrow means "calls", and a hexagon-shaped node (`{{…}}`) marks a port. The app tier touches exactly one port; everything below the bridge is an implementation detail of the composition root.

```mermaid
graph TB
    subgraph app["Consumer app"]
        UI["Paywall / entitlement UI"]
        SUBS["SubscriptionService<br/>(zuraffa_subscriptions)"]
    end

    subgraph core["Application core — pure Dart purchase domain"]
        SVC["PurchaseService<br/>thin facade"]
        PS["PurchaseSubscriptionStore<br/>implements a foreign port"]
        ENT["CatalogProduct · PurchaseIntent<br/>PurchaseOutcome · PurchaseStatus"]
    end

    PP{{"PurchasePort<br/>primary / driving"}}
    BR["StoreApiPurchasePort<br/>the bridge"]
    SA{{"StoreApi<br/>secondary / driven"}}

    subgraph platform["Platform core — Flutter"]
        FLOW["InAppPurchaseStoreApi<br/>purchase · restore · finish flow"]
        SC{{"StoreClient<br/>transport seam"}}
        IAP["InAppPurchaseStoreClient"]
    end

    subgraph leaves["Platform adapters — graph leaves"]
        AND["zuraffa_purchase_android"]
        IOS["zuraffa_purchase_ios"]
        MAC["zuraffa_purchase_macos"]
    end

    UI --> SVC
    SUBS --> PS
    SVC --> PP
    PS --> PP
    PP --> BR
    BR --> SA
    SA --> FLOW
    FLOW --> SC
    SC --> IAP
    IAP --> AND
    IAP --> IOS
    IAP --> MAC
    SVC --- ENT
    PS --- ENT
```

The direction of the arrows is the architecture: the core never reaches downward. `PurchaseSubscriptionStore` sits inside the core but points *outward* at a port owned by a different hexagon (`zuraffa_subscriptions`), which is why it is drawn calling `PurchasePort` rather than being called by it.

Sources: [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L6-L35), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L10-L52)

## The Two Contracts Side by Side

The two ports are not redundant, and they are not two interchangeable views of the same operation. They differ in altitude, vocabulary, failure signalling, and lifecycle surface — and each difference is load-bearing.

| Dimension | `PurchasePort` (primary) | `StoreApi` (secondary) |
| --- | --- | --- |
| Altitude | App-facing; the app's contract | Store-facing; the adapter's contract |
| Vocabulary | `CatalogProduct`, `PurchaseIntent`, `PurchaseOutcome`, `PurchaseStatus` | `StoreProduct`, `StorePurchaseRequest`, `StoreTransaction`, `StoreTransactionStatus` |
| Surface | 4 methods: `products`, `purchase`, `restore`, `finish` | 7 members: the same four plus `isAvailable`, `transactions` stream, `dispose` |
| Failure signalling | Typed `PurchaseException` with a stable `code` | `StoreTransactionStatus.failed` + `errorMessage`; `isAvailable` as a pre-check |
| Resolution model | Returns the outcome; no waiting semantics exposed | **Resolves** the outcome — the waiting for a terminal transaction lives behind the contract |
| Lifecycle | Stateless, `const` constructible | Owns resources; `dispose` releases the stream subscription |
| Implemented by | `StoreApiPurchasePort`, `ScriptedPurchasePort`, `UnwiredPurchasePort` | `InAppPurchaseStoreApi`, `RecordingStoreApi`, adapter-built stores |
| Consumed by | `PurchaseService`, `PurchaseSubscriptionStore` | `StoreApiPurchasePort` only |

Sources: [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L10-L36), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L12-L47), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L82-L98)

The decisive difference is the resolution model. `StoreApi.purchase` is documented as returning *the terminal transaction* for the product, and `StoreApi.restore` as returning *everything the store replayed* — the waiting for the purchase sheet to close, and for the restore stream to go quiet, is explicitly stated to live behind the contract because that is the part that differs per store. `PurchasePort` deliberately exposes none of that: it is a four-method facade whose contract is "resolves with its outcome". Pushing the waiting below the secondary port is what keeps the primary port free of timeouts, quiet windows, and stream plumbing.

Sources: [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L1-L11), [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L20-L29)

## The Seam Ladder: Alternating Call and Implement

The family contains a third seam, and it is what makes the topology a *nested* hexagon rather than a single one. `StoreApi` is a port relative to the domain and an implementation relative to the platform core; `StoreClient` is then a port relative to the flow implemented by `InAppPurchaseStoreApi`. Reading the stack from top to bottom, every layer alternates between consuming a contract and satisfying the next one down.

```mermaid
graph TD
    A["App code"] -->|"calls"| B["PurchasePort"]
    B -->|"implemented by"| C["StoreApiPurchasePort"]
    C -->|"calls"| D["StoreApi"]
    D -->|"implemented by"| E["InAppPurchaseStoreApi"]
    E -->|"calls"| F["StoreClient"]
    F -->|"implemented by"| G["InAppPurchaseStoreClient"]
    G -->|"drives"| H["package:in_app_purchase"]
    H -->|"native pin"| I["in_app_purchase_storekit<br/>in_app_purchase_android"]
```

The transport seam is documented in exactly these terms: the domain never talks to `package:in_app_purchase` directly, it talks to `StoreClient`, so the same flow runs over the bundled store plugin, over a native shell the app supplies, or over a fake in a test. The platform core's own barrel describes the layering as a transport seam, a client, an event buffer, the `StoreApi` flow, and three dialect seams through which a platform adapter hands the core the store-specific knowledge it cannot hold itself.

Sources: [store_client.dart](packages/zuraffa_purchase_platform/lib/src/store_client.dart#L5-L27), [zuraffa_purchase_platform.dart](packages/zuraffa_purchase_platform/lib/zuraffa_purchase_platform.dart#L1-L13)

## The Bridge: `StoreApiPurchasePort` as the Anti-Corruption Layer

`StoreApiPurchasePort` is a single class that implements the primary port by delegating to the secondary one. Its own doc comment names its role precisely: it is "the bridge every platform adapter is used through", the adapter supplies the `StoreApi` and this class maps the store's dialect onto the platform-neutral domain. Everything the domain must not know is absorbed here — type mapping, status mapping, error translation, and the availability pre-check.

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L10-L34)

| Store-side construct | Domain-side construct | Translation performed at the bridge |
| --- | --- | --- |
| `StoreProduct` | `CatalogProduct` | Field-for-field copy (`id`, `title`, `description`, `priceMicros`, `currency`, `period`) |
| `StoreTransaction` | `PurchaseOutcome` | Field-for-field copy plus `needsFinish → pendingFinish` |
| `StoreTransactionStatus` | `PurchaseStatus` | Exhaustive `switch` over all five cases |
| `StoreTransactionStatus.cancelled` | `PurchaseException.cancelled()` | Status promoted to a typed failure |
| `StoreTransactionStatus.failed` | `PurchaseException.storeError(...)` | `errorMessage` (or a default) becomes the message |
| `isAvailable() == false` | `PurchaseException.storeNotAvailable()` | Availability pre-check before any query |
| Empty catalog result | `PurchaseException.productUnavailable(id)` | Absence promoted to a typed failure |
| `complete(transactionId)` | `finish(transactionId)` | Idempotence contract preserved verbatim |

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L36-L54), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L102-L118)

The purchase path shows the pattern in miniature: the port calls its own `products` once as a pre-flight check, so the store hands the resolved product to the purchase and the product is not queried twice; it then issues the `StorePurchaseRequest`, branches on `cancelled` and `failed` into typed failures, and only maps the transaction when the store actually completed something. Note that the cancelled and failed branches mean a raised failure never carries a purchase alongside it — the caller cannot receive an outcome and an error at once.

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L56-L82), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L1-L6)

The bridge also carries the null-store guard: when neither a direct `store` nor a `storeResolver` yields an implementation, every call fails with the typed `PurchaseNotWired` rather than hanging. That failure lives in its own library so the port can raise it without importing the composition root, which re-exports it to keep the public API unchanged.

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L95-L100), [purchase_not_wired.dart](packages/zuraffa_purchase/lib/src/purchase_not_wired.dart#L1-L13)

## Three Adapters, Three Directions

The family contains three adapters, and they do not all point the same way. Two are *inward-facing* — they sit over a driven port and translate it into something the core can consume. The third is *outward-facing* — it implements a port owned by a different hexagon, which is how one hexagon's core is plugged into another's.

| Adapter | Direction | Between | Responsibility |
| --- | --- | --- | --- |
| `StoreApiPurchasePort` | Inward | `StoreApi` → `PurchasePort` | Dialect mapping, status→exception promotion, availability pre-check |
| `InAppPurchaseStoreApi` | Inward | `StoreClient` → `StoreApi` | The store-independent flow: terminal-purchase wait, quiet-window restore, idempotent finish |
| `PurchaseSubscriptionStore` | Outward | `PurchasePort` → `SubscriptionStorePort` | Domain-to-domain mapping, expiry derivation, error-vocabulary translation |

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L10-L21), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L6-L15), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L10-L25)

`PurchaseSubscriptionStore` is the piece that lets `zuraffa_subscriptions` use a real store without knowing anything about StoreKit or Play Billing: it maps the purchase domain onto the subscription domain, so products become subscription products and outcomes become store purchases with the expiry derived from the billing period. Its `_translate` helper restates a `PurchaseException` in the port's own vocabulary at the adapter boundary, so a consumer that catches the port's exception type catches the failure too — while any other error is treated as a bug elsewhere and propagates unchanged.

Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L95-L117), [port_code_vocabulary.dart](packages/zuraffa_purchase/lib/src/port_code_vocabulary.dart#L1-L20)

## The Dependency Rule, Statically Enforced

Hexagonal architecture is only as good as its dependency rule, and here the rule is enforced by the build rather than by convention. The app-facing package declares `sdk: ^3.11.0` and no Flutter dependency at all; its only in-family-adjacent dependencies are the `zuraffa` framework and `zuraffa_subscriptions`. The store plugin (`in_app_purchase`) appears exclusively in the platform core's manifest, and each native implementation is pinned by the leaf adapter that owns it.

Sources: [pubspec.yaml](packages/zuraffa_purchase/pubspec.yaml#L9-L19), [pubspec.yaml](packages/zuraffa_purchase_platform/pubspec.yaml#L13-L22), [pubspec.yaml](packages/zuraffa_purchase_android/pubspec.yaml#L20-L22)

| Import from `packages/zuraffa_purchase/lib` | Permitted? | Enforcement |
| --- | --- | --- |
| `package:in_app_purchase/...` | **No** | Zero matches; the facade has no such dependency to resolve |
| `package:zuraffa_purchase_platform/...` | **No** | Zero matches; would invert the DAG |
| `package:zuraffa_purchase_android/ios/macos/...` | **No** | Zero matches; adapters are leaves |
| `package:zuraffa_subscriptions/...` | Yes | Declared dependency, used only by the outward adapter |
| Sibling `src/*.dart` domain files | Yes | The normal internal graph |

The practical consequence is that a StoreKit or Play Billing type *cannot* appear in the core without a manifest change, and a manifest change is visible in review. The verification is a one-liner: `grep -rn "in_app_purchase\|zuraffa_purchase_platform\|zuraffa_purchase_android" packages/zuraffa_purchase/lib` returns nothing.

Sources: [pubspec.yaml](packages/zuraffa_purchase/pubspec.yaml#L9-L19), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L1-L8)

## Substituting Either Port

A hexagonal boundary earns its keep when each side can be replaced independently, and this family ships a scriptable double for *each* port rather than one double for the pair. `RecordingStoreApi` is the store-seam double: every call is recorded and the outcomes are scripted by the caller. `ScriptedPurchasePort` is the port-seam twin, described in its own doc comment as "the domain-level twin of `RecordingStoreApi`" — the store seam has a scriptable double, so the port seam needs one too, so the purchase domain can be driven without a device and without a platform adapter.

Sources: [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L5-L50), [scripted_purchase_port.dart](packages/zuraffa_purchase/lib/src/scripted_purchase_port.dart#L8-L28)

The two doubles meet at the bridge, which is what makes the mapping assertable from both directions: the store double records the `StorePurchaseRequest` the port made, while the port double records the `PurchaseIntent` it was asked to purchase, so the adapter's field mapping can be checked without a native store on either side. The store double additionally exposes an `emit` method, for tests that need a transaction to arrive outside a purchase call.

Sources: [scripted_purchase_port.dart](packages/zuraffa_purchase/lib/src/scripted_purchase_port.dart#L39-L51), [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L52-L58)

## What the Dual-Port Split Buys — and What It Costs

| Dimension | Single-port alternative | This dual-port design |
| --- | --- | --- |
| Store-specific waiting | Leaks into the domain contract | Confined below `StoreApi` |
| Native plugin in the core | Hard to prevent | Impossible without a manifest change |
| Flow reuse across stores | Re-implemented per adapter | Written once in `InAppPurchaseStoreApi` |
| Test substitution | One seam to fake | Two independent seams, two doubles |
| Vocabulary alignment | One vocabulary | Two vocabularies plus a mapping layer to maintain |
| Failure taxonomy | One taxonomy | Two taxonomies plus a translation boundary |

The costs are real and concentrated in one place: the bridge is a hand-written mapping that must stay exhaustive, and the secondary port's vocabulary must track the primary one's rather than drift. The family's answer to drift is a guard test that compares the adapter's internal code vocabulary against the port's own factories, so a dependency bump that adds a code fails there instead of being silently downgraded to the fallback.

Sources: [port_code_vocabulary.dart](packages/zuraffa_purchase/lib/src/port_code_vocabulary.dart#L1-L14), [purchase_subscription_store_test.dart](packages/zuraffa_purchase/test/purchase_subscription_store_test.dart#L9-L17)

## Where to Go Next

The bridge's lazy store lookup and the typed unwired safeguard are examined in [Lazy Store Resolution and Unwired Port Safeguards](12-lazy-store-resolution-and-unwired-port-safeguards). The full failure taxonomy and the rules for translating between vocabularies are in [Typed Failure Taxonomy and Error Translation](14-typed-failure-taxonomy-and-error-translation). The transport seam below `StoreApi` — the client, the event queue, and the dialect typedefs — is covered in [Store Client Transport and In-App Purchase Adapter](16-store-client-transport-and-in-app-purchase-adapter) and [Platform Dialect Seams and ISO-8601 Period Resolution](19-platform-dialect-seams-and-iso-8601-period-resolution). The two scriptable doubles and the harness that wires them are in [Test Doubles and Scriptable Seams](24-test-doubles-and-scriptable-seams). For the package-level DAG that makes the dependency rule enforceable, see [Federated Package Topology and Acyclic Dependencies](10-federated-package-topology-and-acyclic-dependencies).