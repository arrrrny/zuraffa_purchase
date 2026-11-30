`zuraffa_purchase` is the typed in-app purchase layer for the Zuraffa ecosystem. It gives an app a single, platform-neutral way to query products, launch a purchase, restore what a user already owns, and finish (acknowledge) a transaction — while the actual StoreKit and Play Billing work is delegated to federated adapter packages. This page is the map: what the family contains, how the pieces fit together, and where to go next. It deliberately stays at the "what exists and why" level; the mechanics of each seam live on their own pages.

Sources: [README.md](README.md#L14-L44), [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L1-L25)

## What Problem It Solves

A Flutter app that sells digital goods normally has to talk to two very different native stores: Apple's StoreKit (iOS and macOS) and Google Play Billing (Android). Each has its own types, its own error codes, and its own quirks around deferred purchases, restores, and plan changes. `zuraffa_purchase` removes that burden from the app by exposing one small contract — the `PurchasePort` — and pushing every store-specific detail behind it. The app codes against `PurchasePort` and `PurchaseService`; the platform packages supply the store. Because the contract is platform-neutral, the domain never sees a StoreKit or Play Billing type, and a consuming app can be tested with an in-memory fake instead of a real store.

Sources: [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L5-L36), [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L6-L35)

## The Federated Package Family

The repository is a monorepo of five packages. The app-facing package depends on the shared store core, and the three platform adapters depend on that same core — a directed acyclic graph (DAG) with no cycles. `zuraffa_purchase` additionally depends on `zuraffa_subscriptions` for a subscription seam, and because `zuraffa_subscriptions` depends on no purchase package, the whole graph stays acyclic.

| Package | Role | Depends on |
| --- | --- | --- |
| `zuraffa_purchase` | App-facing: `PurchasePort`, `PurchaseService`, `PurchaseSubscriptionStore`, typed failures, DI registration | `zuraffa`, `zuraffa_subscriptions` |
| `zuraffa_purchase_platform` | Shared store core: `StoreClient` transport, `in_app_purchase` client, event queue, `StoreApi` flow | `zuraffa_purchase`, `in_app_purchase` |
| `zuraffa_purchase_macos` | macOS adapter (StoreKit via `in_app_purchase_storekit`) | `zuraffa_purchase_platform` |
| `zuraffa_purchase_ios` | iOS adapter (StoreKit via `in_app_purchase_storekit`) | `zuraffa_purchase_platform` |
| `zuraffa_purchase_android` | Android adapter (Play Billing via `in_app_purchase_android`) | `zuraffa_purchase_platform` |

Sources: [README.md](README.md#L23-L41), [pubspec.yaml](packages/zuraffa_purchase/pubspec.yaml#L12-L19), [pubspec.yaml](packages/zuraffa_purchase_platform/pubspec.yaml#L13-L22)

## Architecture at a Glance

The diagram below shows the dependency direction (arrows point from a package to what it depends on) and the two seams that make the design work: the app-facing `PurchasePort` and the platform-facing `StoreApi`. The app talks only to `PurchasePort`; each adapter implements `StoreApi`; the shared core bridges the two.

```mermaid
graph TD
    App["Consuming App"] -->|uses| PS["PurchaseService"]
    PS -->|over| PP["PurchasePort (domain seam)"]
    PP -->|implemented by| SP["StoreApiPurchasePort"]
    SP -->|speaks to| SA["StoreApi (store seam)"]
    SA -->|implemented by| CORE["InAppPurchaseStoreApi (shared core)"]
    CORE -->|over| SC["StoreClient (transport seam)"]
    SC -->|implemented by| IAP["InAppPurchaseStoreClient"]
    IAP -->|drives| PLUGIN["package:in_app_purchase"]
    MAC["zuraffa_purchase_macos"] -.->|supplies StoreApi| CORE
    IOS["zuraffa_purchase_ios"] -.->|supplies StoreApi| CORE
    AND["zuraffa_purchase_android"] -.->|supplies StoreApi| CORE
    SUBS["PurchaseSubscriptionStore"] -->|adapts to| SUBPORT["SubscriptionStorePort"]
    PP --> SUBS
```

The key idea for a newcomer: there are **two contracts and a bridge**. `PurchasePort` is what the app sees; `StoreApi` is what an adapter implements; `StoreApiPurchasePort` maps the store's dialect onto the domain. The shared core (`InAppPurchaseStoreApi`) runs the same purchase/restore flow regardless of store, and the platform adapters only fill in the store-specific knowledge through three small seams.

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L3-L24), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L1-L47), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L10-L34)

## Project Layout

The top two levels of the repository are shown below. Each package is self-contained with its own `lib`, `test`, `example`, and `pubspec.yaml`.

```
.
├── AGENTS.md                     # fleet contribution rules
├── PUBLISH.md                    # federated publish pipeline
├── README.md                     # monorepo overview
├── packages
│   ├── zuraffa_purchase/         # app-facing package (port, service, DI, TDD harness)
│   │   ├── lib/tdd/              # spec-driven TDD subjects
│   │   ├── specs/                # spec-driven development records
│   │   └── example/
│   ├── zuraffa_purchase_platform/    # shared store core
│   ├── zuraffa_purchase_macos/       # macOS / StoreKit adapter
│   ├── zuraffa_purchase_ios/         # iOS / StoreKit adapter
│   └── zuraffa_purchase_android/     # Android / Play Billing adapter
└── scripts/                      # publish + dev-setup scripts
```

Sources: [README.md](README.md#L23-L44), [pubspec.yaml](packages/zuraffa_purchase/pubspec.yaml#L1-L6)

## Two Layers Inside the App-Facing Package

The `zuraffa_purchase` package itself is split into two conceptual layers. The **domain layer** is platform-neutral: the `PurchasePort` contract, the `PurchaseService` facade, the typed `PurchaseException` taxonomy, and the entities the domain speaks in (`CatalogProduct`, `PurchaseOutcome`, `PurchaseStatus`, `PurchaseIntent`). The **store seam layer** is the `StoreApi` contract that adapters implement, plus `StoreApiPurchasePort`, which maps the store's dialect onto the domain. On top of both sits `PurchaseSubscriptionStore`, which adapts the purchase port to `zuraffa_subscriptions`' `SubscriptionStorePort` so a real store can be handed straight to a `SubscriptionService`.

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L3-L24), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L10-L52)

## What You Get (Feature Summary)

| Capability | Entry point | Notes |
| --- | --- | --- |
| Query products | `PurchaseService.products(ids)` | Unknown ids are simply absent, not an error |
| Launch a purchase | `PurchaseService.purchase(intent)` | Cancelled → typed `cancelled`; deferred → `pending` outcome |
| Restore purchases | `PurchaseService.restore()` | Returns everything the store replayed |
| Finish a transaction | `PurchaseService.finish(id)` | Idempotent; unknown id is a no-op |
| Typed failures | `PurchaseException` | Stable machine-readable `code` + `recoverable` flag |
| Subscription bridging | `PurchaseSubscriptionStore` | Implements `SubscriptionStorePort` |
| Dependency injection | `registerPurchaseDependencies(getIt)` | Lazy store resolution; safe registration order |

Sources: [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L16-L35), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L1-L33), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L39-L82)

## How the Pieces Connect (Narrative)

At startup the app registers a platform store and then the purchase family. The macOS (and iOS/Android) adapter registers its `StoreApi` eagerly so the store's transaction stream is live from the first frame, then `registerPurchaseDependencies` wires the `PurchasePort` over it, the `PurchaseService` over the port, and the `PurchaseSubscriptionStore` over the port. The port resolves the store **lazily** — when a call is made, not when it is resolved — so registration order does not matter and a port resolved too early is not permanently pinned to an "unwired" store. If no adapter registered at all, every call fails fast with a typed `PurchaseNotWired` error rather than hanging silently.

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L15-L82), [register.dart](packages/zuraffa_purchase_macos/lib/src/register.dart#L6-L32), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L10-L34)

## Where to Go Next

Follow the catalog in order to build understanding from the ground up:

1. [Quick Start](2-quick-start) — get a minimal purchase running end to end.
2. [Integrating with Zuraffa Subscriptions](3-integrating-with-zuraffa-subscriptions) — wire the purchase store into `SubscriptionService`.
3. [Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration) — understand `registerPurchaseDependencies` and lazy resolution.
4. [Querying Products and Launching Purchases](5-querying-products-and-launching-purchases) — the two core flows.
5. [Restoring and Finishing Transactions](6-restoring-and-finishing-transactions) — completing the purchase lifecycle.

For the deeper "why", continue into [Federated Package Topology and Acyclic Dependencies](10-federated-package-topology-and-acyclic-dependencies) and [Hexagonal Architecture and Dual Port Seams](11-hexagonal-architecture-and-dual-port-seams). To contribute, read [Local Development and Monorepo Linking](7-local-development-and-monorepo-linking), [Running Tests and Mutation Verification](8-running-tests-and-mutation-verification), and [Spec-Driven Development and TDD Workflow](9-spec-driven-development-and-tdd-workflow).