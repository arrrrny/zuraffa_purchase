Before an app can query a single product, the purchase family must be **registered on a service locator** — the object that hands out ready-made instances instead of making every caller build its own. This page is the wiring manual for that step: which packages register what, in which order, and why the design tolerates almost any order you choose. By the end you will be able to wire a real store on iOS, macOS, or Android in two function calls, inject your own fakes for tests, and recognize the typed failure that fires when the wiring is missing. The mechanism is deliberately small — two registration functions and a lazy lookup — but each piece exists to close a specific failure window, so every section below explains the *why* alongside the *how*.

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L1-L24), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L39-L82)

## The Two-Registration Model

Dependency injection (DI) in this family means one thing concretely: **registering implementations on a `GetIt` locator** so the rest of the app can resolve them by type. The wiring happens in two distinct steps, each owned by a different package, and understanding the split is the single most important idea on this page. The **platform adapter package** (one of `zuraffa_purchase_ios`, `zuraffa_purchase_macos`, or `zuraffa_purchase_android`) registers the concrete `StoreApi` — the object that actually talks to StoreKit or Play Billing. The **core package** `zuraffa_purchase` then registers the purchase family — port, service, and subscription store — *over* whatever store is on the locator. The core never imports a platform package; the dependency arrow points one way only, which is what keeps the federated family acyclic.

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L1-L24), [pubspec.yaml](packages/zuraffa_purchase/pubspec.yaml#L12-L19)

The diagram below shows the registered object graph after both steps have run. Read it bottom-up: the native store is the foundation, each layer above is registered on the locator and resolves the layer beneath it when a call actually happens.

```mermaid
graph TD
    subgraph App["Your app code"]
        A["getIt&lt;PurchaseService&gt;()"]
        B["getIt&lt;PurchaseSubscriptionStore&gt;()"]
    end
    subgraph Core["zuraffa_purchase (lazy singletons)"]
        C["PurchaseService"]
        D["PurchaseSubscriptionStore"]
        E["PurchasePort<br/>(StoreApiPurchasePort + resolver)"]
    end
    subgraph Adapter["Platform adapter (eager singleton)"]
        F["StoreApi<br/>(InAppPurchaseStoreApi)"]
        G["StoreClient<br/>(transport seam)"]
    end
    H["Native store<br/>StoreKit / Play Billing"]
    A --> C
    B --> D
    C --> E
    D --> E
    E -. "looks up at call time" .-> F
    F --> G
    G --> H
```

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L53-L82), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L6-L15), [store_client.dart](packages/zuraffa_purchase_platform/lib/src/store_client.dart#L5-L10)

## Step 1: Register the Platform Store

Pick the registration function that matches the platform your app runs on and call it with your locator. Each adapter package exports exactly one such function, and all three share an identical shape — only the store they build differs. The store is registered **eagerly** (as a plain singleton, built immediately), and the doc comment states the reason plainly: the store's transaction stream must be live from the moment the app starts, because a transaction the store replays on launch is only delivered to a listener that was already subscribed.

Sources: [register.dart](packages/zuraffa_purchase_macos/lib/src/register.dart#L6-L32), [register.dart](packages/zuraffa_purchase_ios/lib/src/register.dart#L6-L32), [register.dart](packages/zuraffa_purchase_android/lib/src/register.dart#L6-L32)

| Function | Package | Store it builds | Platform reached |
|---|---|---|---|
| `registerMacosPurchaseDependencies` | `zuraffa_purchase_macos` | `createMacosPurchaseStore()` | StoreKit via `in_app_purchase` |
| `registerIosPurchaseDependencies` | `zuraffa_purchase_ios` | `createIosPurchaseStore()` | StoreKit via `in_app_purchase` |
| `registerAndroidPurchaseDependencies` | `zuraffa_purchase_android` | `createAndroidPurchaseStore()` | Play Billing via `in_app_purchase` |

Sources: [register.dart](packages/zuraffa_purchase_macos/lib/src/register.dart#L14-L32), [ios_purchase_store.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_store.dart#L16-L34), [android_purchase_store.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_store.dart#L16-L34)

Every parameter besides the locator is optional, and each one is a tuning knob forwarded to the store builder. You will rarely need them as a beginner — the defaults are production-sane — but they are your escape hatch when a store behaves differently than expected.

| Parameter | Default | What it controls |
|---|---|---|
| `store` | `null` | A pre-built `StoreApi` to register instead of creating one (tests, custom stores) |
| `purchaseTimeout` | 2 minutes | How long a purchase may take to reach a terminal state |
| `restoreQuietPeriod` | 2 seconds | How long the restore stream must stay quiet before a restore settles |
| `restoreTimeout` | 1 minute | The hard ceiling on a restore |
| `restoreAccountId` | `null` | The account id the store replays purchases for |

Sources: [register.dart](packages/zuraffa_purchase_macos/lib/src/register.dart#L14-L31), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L15-L40)

One guard makes this step safe to call more than once: the function returns immediately if a `StoreApi` is already registered, so **the first registration wins** and a second call is a no-op rather than a crash or a silent replacement.

Sources: [register.dart](packages/zuraffa_purchase_macos/lib/src/register.dart#L22-L23), [macos_purchase_store_test.dart](packages/zuraffa_purchase_macos/test/macos_purchase_store_test.dart#L49-L57)

## Step 2: Wire the Purchase Family

With a store on the locator, call `registerPurchaseDependencies` from the core package. This is the **composition root** — the single place where the purchase family is assembled — and the spec pins its behavior down as a hard requirement (FR-013): it must register the port, the service, and the subscription store as lazy singletons, repeated resolution must yield identical instances, and an injected port must be honored.

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L39-L82), [spec.md](packages/zuraffa_purchase/specs/001-purchase-store/spec.md#L234-L238)

```dart
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase_macos/zuraffa_purchase_macos.dart';

registerMacosPurchaseDependencies(getIt); // step 1 — the store
registerPurchaseDependencies(getIt);      // step 2 — the family

final service = getIt<PurchaseService>();
```

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L17-L24), [README.md](packages/zuraffa_purchase/README.md#L15-L31)

The function registers three types, and the table below is the complete inventory of what lands on your locator. Note the registration *kind*: the store was eager, but everything in the family is a **lazy singleton** — built the first time it is resolved, then reused — so an app that never purchases never pays for the wiring.

| Registered type | Kind | Built over | Notes |
|---|---|---|---|
| `PurchasePort` | lazy singleton | `StoreApiPurchasePort` with a store *resolver* | The seam every call flows through |
| `PurchaseService` | lazy singleton | `PurchasePort` | The thin app-facing facade |
| `PurchaseSubscriptionStore` | lazy singleton | `PurchasePort` | Bridges to `zuraffa_subscriptions` |

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L64-L81), [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L6-L20), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L10-L25)

The `PurchaseService` is intentionally a thin facade: it holds a `PurchasePort` and forwards `products`, `purchase`, `restore`, and `finish` to it, so the app-facing surface never changes even when the store behind it does. The `PurchaseSubscriptionStore` goes one step further and adapts the purchase port onto `SubscriptionStorePort`, which is what lets a consuming app hand a real store straight to `SubscriptionService` without writing any adapter of its own — that integration is covered step by step in [Integrating with Zuraffa Subscriptions](3-integrating-with-zuraffa-subscriptions).

Sources: [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L16-L35), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L10-L24)

## Why Order Does Not Matter: Lazy Store Resolution

Here is the design's cleverest property, and the one beginners find surprising: **you can call the two registration functions in either order** — even resolve the port *before* the adapter has registered — and the app still works. The trick lives in `StoreApiPurchasePort`, which accepts either a store handed over directly or a `storeResolver` closure. The composition root always uses the resolver form, and the resolver runs **when a call needs the store, not when the port is resolved**. A port resolved early is therefore never pinned to an unwired store for the lifetime of the process; whichever `StoreApi` is on the locator at call time is the one it speaks to.

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L10-L34), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L64-L71)

The sequence diagram below walks through the "early resolution" scenario — the exact case a test in the suite pins down. The app wires the family first, grabs the port while no store exists yet, registers the adapter afterward, and the very first call still reaches the real store.

```mermaid
sequenceDiagram
    participant App
    participant Loc as GetIt locator
    participant Port as StoreApiPurchasePort
    participant Store as StoreApi
    App->>Loc: registerPurchaseDependencies(getIt)
    Note over Loc: port/service/store registered lazily
    App->>Loc: resolve PurchasePort (early!)
    Loc-->>App: port (holds a resolver, not a store)
    App->>Loc: registerMacosPurchaseDependencies(getIt)
    Note over Loc: StoreApi registered eagerly
    App->>Port: products(['pro.monthly'])
    Port->>Loc: isRegistered<StoreApi>() ? getIt<StoreApi>() : null
    Loc-->>Port: the macOS store
    Port->>Store: queryProducts(...)
    Store-->>Port: catalog products
    Port-->>App: mapped CatalogProduct list
```

Sources: [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L63-L95), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L34-L54)

The practical takeaway for your app's `main()`: the conventional order (adapter first, family second) is recommended only because the store's stream should be live as early as possible — but if your startup code resolves `PurchaseService` before the adapter runs, nothing breaks. The deep-dive page [Lazy Store Resolution and Unwired Port Safeguards](12-lazy-store-resolution-and-unwired-port-safeguards) dissects this mechanism and its failure windows in full.

Sources: [register.dart](packages/zuraffa_purchase_macos/lib/src/register.dart#L6-L13), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L44-L49)

## The Unwired Safeguard: PurchaseNotWired

What happens if you skip step 1 entirely — or call the family registration but never register any platform adapter? The design's answer is **fail loudly at the first purchase, never hang or no-op**. When the resolver finds no `StoreApi` on the locator, every port call throws the typed `PurchaseNotWired` exception, whose message names the exact fix: call the platform adapter's `register*PurchaseDependencies` before using the port. Two classes cooperate here: `UnwiredPurchasePort` is the fallback port that raises on every method, and `StoreApiPurchasePort._requireStore()` raises the same typed failure when its resolver comes back empty.

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L15-L37), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L95-L100), [purchase_not_wired.dart](packages/zuraffa_purchase/lib/src/purchase_not_wired.dart#L1-L13)

`PurchaseNotWired` deliberately lives in its own tiny library so the port can raise it without importing the composition root — the root re-exports it, so the package's public API is unchanged. For you as a developer, the value is diagnostic speed: a mis-registered adapter surfaces at the first `products` call with a message that tells you which function to call, instead of a silent empty catalog that looks like a store problem. The test suite pins this behavior explicitly — an unwired port must throw `PurchaseNotWired`, not hang.

Sources: [purchase_not_wired.dart](packages/zuraffa_purchase/lib/src/purchase_not_wired.dart#L1-L5), [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L50-L61), [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L97-L105)

## Injecting Your Own Implementations

Both registration functions accept optional implementations, which is how the family stays testable without a device. `registerPurchaseDependencies(getIt, store: ..., port: ...)` lets you hand in a pre-built `StoreApi` or even a pre-built `PurchasePort`; the precedence rule is simple and tested — **an injected port wins over the store**, and any type you inject is only registered if nothing of that type is registered yet.

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L51-L63), [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L107-L118)

| You want to inject… | Parameter | Typical use |
|---|---|---|
| A fake store | `store:` on either register function | Driving the family without a platform adapter |
| A fake port | `port:` on `registerPurchaseDependencies` | Testing the service or subscription store in isolation |
| A custom transport | `client:` on `create*PurchaseStore` | Supplying your own `StoreClient` implementation |

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L53-L63), [ios_purchase_store.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_store.dart#L16-L29)

The family ships two scriptable doubles as **supported public API**, not test-only internals: `RecordingStoreApi` (a scriptable `StoreApi` that records every call and answers with scripted outcomes) and `ScriptedPurchasePort` (its domain-level twin, which can be told to raise any failure). Because they are exported from the main library, an app can also drive the store itself without any platform adapter — the store seam has a double at both levels, so either seam can be exercised in isolation. The full catalog of doubles and scripting patterns is in [Test Doubles and Scriptable Seams](24-test-doubles-and-scriptable-seams).

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L36-L37), [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L5-L21), [scripted_purchase_port.dart](packages/zuraffa_purchase/lib/src/scripted_purchase_port.dart#L8-L23)

Constructor injection is the pattern everywhere underneath the locator, too: `PurchaseService(port: ...)`, `PurchaseSubscriptionStore(port: ..., billingPeriod: ..., now: ...)`, and `StoreApiPurchasePort(store: ..., storeResolver: ...)` all take their collaborators as required or optional constructor parameters. The locator is just the app-wide instance of that same pattern — nothing in the domain knows `GetIt` exists.

Sources: [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L16-L20), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L47-L52), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L21-L28)

## Registration Rules at a Glance

Every behavior on this page reduces to five guarantees, each one pinned by a test. Keep this table as your checklist when wiring a new platform or debugging a registration that "did not take."

| Guarantee | What it means for you | Verified in |
|---|---|---|
| First registration wins | Calling any register function twice never replaces an existing implementation | [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L35-L48) |
| Order independence | Adapter and family can be registered in either order; early port resolution still reaches a late store | [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L63-L95) |
| Lazy family, eager store | The store's stream is live from startup; the family is built on first use | [register.dart](packages/zuraffa_purchase_macos/lib/src/register.dart#L6-L13) |
| Loud unwired failure | Missing store surfaces as typed `PurchaseNotWired` at the first call, never a hang | [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L50-L61) |
| Injected port wins | A `port:` you pass in is registered as-is, over any store | [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L107-L118) |

Sources: [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L35-L118), [spec.md](packages/zuraffa_purchase/specs/001-purchase-store/spec.md#L234-L238)

## Where to Go Next

You now have a wired family on your locator — the natural next step is using it. [Querying Products and Launching Purchases](5-querying-products-and-launching-purchases) walks through `PurchaseService.products` and `purchase` against the instances you just registered, and [Restoring and Finishing Transactions](6-restoring-and-finishing-transactions) covers the `restore` and `finish` calls that complete the purchase lifecycle. If subscriptions are your goal, jump straight to [Integrating with Zuraffa Subscriptions](3-integrating-with-zuraffa-subscriptions) to hand `PurchaseSubscriptionStore` to `SubscriptionService`. For the architectural reasoning behind the two-seam split, continue with [Hexagonal Architecture and Dual Port Seams](11-hexagonal-architecture-and-dual-port-seams) and [Federated Package Topology and Acyclic Dependencies](10-federated-package-topology-and-acyclic-dependencies); for platform-specific store construction, see [StoreKit Integration on iOS and macOS](20-storekit-integration-on-ios-and-macos) and [Play Billing Integration on Android](21-play-billing-integration-on-android). A quick refresher on the minimal setup is always available in [Quick Start](2-quick-start).