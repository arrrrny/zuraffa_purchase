In a federated hexagonal architecture, the composition root must bridge two objects with fundamentally different lifecycles: an **eagerly initialized platform store** that must subscribe to native transaction streams from process startup, and a **lazily constructed application service graph** that should only materialize when a consumer actually needs it. This page examines the internal mechanics of **Lazy Store Resolution** in `StoreApiPurchasePort` and the **Unwired Port Safeguards** (`PurchaseNotWired` and `UnwiredPurchasePort`) that prevent registration order bugs and missing platform adapters from causing silent no-ops or indefinite hangs.

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L39-L82), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L10-L35)

## The Lifetime Asymmetry Between Store and Service

At the heart of the dependency injection topology lies a deliberate asymmetry between how the platform adapter registers `StoreApi` and how the core package registers `PurchasePort`, `PurchaseService`, and `PurchaseSubscriptionStore`. Platform adapters (`registerMacosPurchaseDependencies`, `registerIosPurchaseDependencies`, and `registerAndroidPurchaseDependencies`) register the concrete `StoreApi` **eagerly** via `getIt.registerSingleton<StoreApi>(...)`. Eager registration is architecturally mandatory because `StoreApi` exposes a `transactions` stream that replays unfinished historical transactions on app launch; if the store were lazy, any transaction emitted by the native platform before the first purchase call would be lost to a broadcast stream with no active listener.

Conversely, `registerPurchaseDependencies` in the core package registers `PurchasePort`, `PurchaseService`, and `PurchaseSubscriptionStore` as **lazy singletons** (`getIt.registerLazySingleton(...)`). Under `GetIt` semantics, a lazy singleton factory is not executed at registration time—it is deferred until the first call to `getIt<T>()`. This ensures that constructing the service graph incurs zero overhead during app bootstrap if the paywall is never opened.

Sources: [register.dart](packages/zuraffa_purchase_macos/lib/src/register.dart#L6-L32), [register.dart](packages/zuraffa_purchase_ios/lib/src/register.dart#L6-L32), [register.dart](packages/zuraffa_purchase_android/lib/src/register.dart#L6-L32), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L37-L46), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L64-L81)

The diagram below illustrates the registration state on the `GetIt` locator before and after the platform adapter runs. Notice that resolving `PurchasePort` early instantiates the `StoreApiPurchasePort` wrapper, but does not capture a `StoreApi` instance.

```mermaid
graph TD
    subgraph Phase1["Phase 1: registerPurchaseDependencies(getIt)"]
        P1["getIt&lt;PurchasePort&gt;()<br/>(Lazy Singleton)"]
        S1["getIt&lt;PurchaseService&gt;()<br/>(Lazy Singleton)"]
        SS1["getIt&lt;PurchaseSubscriptionStore&gt;()<br/>(Lazy Singleton)"]
        R1["storeResolver closure<br/>Checks getIt.isRegistered&lt;StoreApi&gt;()"]
        P1 --> R1
        S1 --> P1
        SS1 --> P1
    end

    subgraph Phase2["Phase 2: registerMacosPurchaseDependencies(getIt)"]
        SA2["getIt&lt;StoreApi&gt;()<br/>(Eager Singleton — Stream Active)"]
    end

    R1 -. "Resolved dynamically on every port method call" .-> SA2
```

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L53-L82), [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L17-L24)

## Mechanics of Lazy Store Resolution

The mechanism that makes registration order irrelevant is the separation between **port resolution** (constructing the `StoreApiPurchasePort` instance) and **store resolution** (looking up the `StoreApi` instance at the moment a port method is invoked). `StoreApiPurchasePort` exposes a `const` constructor accepting two mutually complementary fields: an optional direct `StoreApi? store` for eager/compiled injection, and an optional `StoreApi? Function()? storeResolver` closure for deferred service-locator lookup.

When `registerPurchaseDependencies` wires the default `PurchasePort` on `GetIt`, it injects a resolver closure that checks `getIt.isRegistered<StoreApi>()` at call time and returns either the registered `StoreApi` singleton or `null`. Every public operation on `StoreApiPurchasePort` (`products`, `purchase`, `restore`, and `finish`) begins by invoking the private `_requireStore()` method, which evaluates `store ?? storeResolver?.call()` on each invocation rather than caching the result in a constructor field.

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L21-L38), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L56-L58), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L84-L100), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L64-L71)

### Avoiding Lifetime Pinning

Without per-call resolution, a classic service-locator failure mode occurs: if an application resolves `getIt<PurchasePort>()` early during bootstrap and stores that reference in a global variable or state container before the platform adapter has registered `StoreApi`, a constructor-injected `StoreApi` would be permanently pinned to `null` for the lifetime of the process. By deferring the lookup into `storeResolver`, an early-resolved `PurchasePort` remains dynamically bound to whatever `StoreApi` is present on `getIt` when a transaction is actually requested.

The sequence diagram below traces the **early-resolution, late-registration** scenario verified by the test suite: the app wires the purchase family, resolves and holds `PurchasePort` while `StoreApi` is still absent, registers the macOS adapter afterward, and successfully queries products through the already-held port instance.

```mermaid
sequenceDiagram
    autonumber
    participant App
    participant GetIt
    participant Port as StoreApiPurchasePort
    participant Mac as macOS StoreApi

    App->>GetIt: registerPurchaseDependencies(getIt)
    Note over GetIt: Registers lazy PurchasePort with storeResolver
    App->>GetIt: port = getIt<PurchasePort>()
    GetIt-->>App: port (storeResolver captures getIt, not StoreApi)
    Note over App: Holds `port` before adapter registration

    App->>GetIt: registerMacosPurchaseDependencies(getIt)
    Note over GetIt: Eagerly registers Mac StoreApi singleton

    App->>Port: port.products(['pro.monthly'])
    Port->>GetIt: isRegistered<StoreApi>() ? getIt<StoreApi>() : null
    GetIt-->>Port: Mac StoreApi instance
    Port->>Mac: isAvailable() & queryProducts({'pro.monthly'})
    Mac-->>Port: List<StoreProduct>
    Port-->>App: List<CatalogProduct>
```

Sources: [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L63-L95), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L34-L54), [CHANGELOG.md](packages/zuraffa_purchase/CHANGELOG.md#L43-L45)

The table below contrasts the three resolution strategies operating across the purchase stack and summarizes their respective lifecycles and guarantees.

| Resolution Target | Registration Mechanism | Instantiation Timing | Lookup Timing | Primary Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `StoreApi` | `registerSingleton<StoreApi>` | At `register*PurchaseDependencies` | Once at registration | Keep native transaction stream subscribed from launch |
| `PurchasePort` / `PurchaseService` / `PurchaseSubscriptionStore` | `registerLazySingleton<T>` | First `getIt<T>()` call | Once at first resolution | Avoid building service graph until needed |
| `StoreApi` inside `StoreApiPurchasePort` | `storeResolver` closure | Never cached in port | **Every port method call** | Decouple port lifetime from store registration order |

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L64-L81), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L22-L34), [u13_test.dart](packages/zuraffa_purchase/test/tdd/001-purchase-store/u13_test.dart#L27-L47)

## Unwired Port Safeguards

When neither a direct `store` is provided nor `storeResolver` finds a registered `StoreApi`, the system must fail predictably rather than throwing an untyped `NoSuchMethodError` on `null`, deadlocking on a stream listener, or silently returning an empty catalog. The architecture enforces two complementary safeguards: the `_requireStore()` guard inside `StoreApiPurchasePort` and the standalone `UnwiredPurchasePort` implementation of `PurchasePort`.

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L95-L100), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L15-L37)

### The Typed `PurchaseNotWired` Exception

Both safeguards raise `PurchaseNotWired`, a minimal `Exception` implementation whose `toString()` method provides immediate, actionable diagnostic guidance:

```dart
PurchaseNotWired: no store was registered — call the platform adapter's
register*PurchaseDependencies before using the port.
```

Sources: [purchase_not_wired.dart](packages/zuraffa_purchase/lib/src/purchase_not_wired.dart#L1-L13), [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L121-L129)

To preserve strict acyclic package dependencies within the core library, `PurchaseNotWired` resides in its own isolated file (`src/purchase_not_wired.dart`) with zero `import` statements. This allows `store_api_purchase_port.dart` (the bridge layer) to throw `PurchaseNotWired` without importing `di.dart` (the composition root), while `di.dart` re-exports `purchase_not_wired.dart` (`export 'purchase_not_wired.dart';`) so that the public barrel file `zuraffa_purchase.dart` exposes a unified API surface.

Sources: [purchase_not_wired.dart](packages/zuraffa_purchase/lib/src/purchase_not_wired.dart#L1-L5), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L1-L13), [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L27-L39)

### Dual Enforcement at the Port Seam

First, inside `StoreApiPurchasePort`, the private getter `_store` evaluates `store ?? storeResolver?.call()`, and `_requireStore()` checks whether the result is `null` at the very top of `products`, `purchase`, `restore`, and `finish`. Because `_requireStore()` executes synchronously before any `await` or event-queue subscription, an unwired store fails immediately at the first operation.

Second, `di.dart` defines `UnwiredPurchasePort`, a `const` implementation of `PurchasePort` that routes all four contract methods (`products`, `purchase`, `restore`, and `finish`) through `Never _fail() => throw const PurchaseNotWired()`. This provides a ready-made sentinel implementation for any composition root or test harness that needs an explicit `PurchasePort` placeholder before platform wiring occurs.

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L36-L37), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L57-L58), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L85-L98), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L20-L37), [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L50-L61), [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L97-L105)

### Distinction Between Wiring Failure and Store Unavailability

In the error taxonomy of `zuraffa_purchase`, `PurchaseNotWired` is strictly separated from `PurchaseException` (`store_unavailable`). `PurchaseNotWired` indicates a **developer composition-root error** (the platform adapter registration call was omitted in `main()`), whereas `PurchaseException.storeNotAvailable()` indicates a **runtime store condition** where a registered `StoreApi` responded `false` to `isAvailable()`. Furthermore, when `PurchaseSubscriptionStore` translates failures from `PurchasePort` into `SubscriptionException`, its `_translate` wrapper catches only `PurchaseException`; `PurchaseNotWired` propagates untranslated so that wiring defects are never masked as subscription store errors.

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L38-L41), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L95-L109), [README.md](packages/zuraffa_purchase/README.md#L33-L35)

The comparison table below summarizes how the two unwired safeguards and the runtime availability check differ in scope and behavior.

| Mechanism | Type / Location | Trigger Condition | Failure Signature | Scope of Effect |
| :--- | :--- | :--- | :--- | :--- |
| `StoreApiPurchasePort._requireStore()` | Private method in `store_api_purchase_port.dart` | `store` is null and `storeResolver?.call()` returns `null` | Throws `const PurchaseNotWired()` | Guards the default `PurchasePort` wired by `di.dart` |
| `UnwiredPurchasePort` | Class in `di.dart` (implements `PurchasePort`) | Any method called on an `UnwiredPurchasePort` instance | Throws `const PurchaseNotWired()` via `_fail()` | Explicit `const` null-object port implementation |
| `PurchaseException.storeNotAvailable()` | Typed exception in `purchase_exception.dart` | Registered `StoreApi.isAvailable()` returns `false` | Throws `PurchaseException` (`store_unavailable`) | Runtime reachability of a wired native store |

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L15-L37), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L36-L41), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L95-L100), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L103-L109)

## Where to Go Next

Having examined how `StoreApiPurchasePort` resolves `StoreApi` lazily per call and enforces `PurchaseNotWired` when unwired, continue to [Purchase Domain Entities and Value Objects](13-purchase-domain-entities-and-value-objects) to explore the immutable data structures flowing across these seams, or review [Typed Failure Taxonomy and Error Translation](14-typed-failure-taxonomy-and-error-translation) for the complete mapping between `PurchaseException`, `StoreTransactionStatus`, and `SubscriptionException`. For hands-on wiring examples, see [Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration) and [Hexagonal Architecture and Dual Port Seams](11-hexagonal-architecture-and-dual-port-seams).