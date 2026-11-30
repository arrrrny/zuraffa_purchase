The `zuraffa_purchase` repository is not one package but a **family of five federated siblings** living in a single monorepo, and the first thing to understand about it is the shape of the dependency graph that binds them: a directed acyclic graph whose arrows point in the opposite direction from the familiar Flutter federated-plugin pattern. This page documents that topology — which package may depend on which, why the contract lives at the top of the graph rather than the bottom, how acyclicity is preserved across the family boundary into `zuraffa_subscriptions`, and how the graph is temporarily re-wired for local development without ever being committed in a cyclic or path-dependent state. Everything here is verified from the package manifests and the import statements in `lib/`, not inferred from convention.

Sources: [README.md](README.md#L28-L41)

## The Family at a Glance

Five packages ship from this repository, all sharing the single version `7.6.1` under the fleet's mono-version policy, and each one occupies a distinct topological layer. The table below is the ground truth from the manifests: the in-family column lists exactly the sibling packages a manifest declares in `dependencies:`, and the native column lists the store plugin that package pins.

| Package | Layer | In-family dependencies | Native / store pin | Runtime |
| --- | --- | --- | --- | --- |
| `zuraffa_purchase` | App-facing facade (domain + store seam) | none | none | pure Dart (`sdk: ^3.11.0`) |
| `zuraffa_purchase_platform` | Shared store core | `zuraffa_purchase` | `in_app_purchase: ^3.3.1` (no native pin) | Flutter |
| `zuraffa_purchase_android` | Platform adapter (leaf) | `zuraffa_purchase`, `zuraffa_purchase_platform` | `in_app_purchase_android: ^0.5.5` | Flutter |
| `zuraffa_purchase_ios` | Platform adapter (leaf) | `zuraffa_purchase`, `zuraffa_purchase_platform` | `in_app_purchase_storekit: ^0.4.15` | Flutter |
| `zuraffa_purchase_macos` | Platform adapter (leaf) | `zuraffa_purchase`, `zuraffa_purchase_platform` | `in_app_purchase_storekit: ^0.4.15` | Flutter |

The facade is the only package with **no Flutter dependency at all** — it is pure Dart, which is what allows it to sit at the root of the graph without dragging a UI framework into a headless consumer. The three adapters are symmetric leaves: each depends on both the facade and the platform core, and no adapter depends on another adapter. Sources: [pubspec.yaml](packages/zuraffa_purchase/pubspec.yaml#L9-L19), [pubspec.yaml](packages/zuraffa_purchase_platform/pubspec.yaml#L9-L22), [pubspec.yaml](packages/zuraffa_purchase_android/pubspec.yaml#L13-L22), [pubspec.yaml](packages/zuraffa_purchase_ios/pubspec.yaml#L13-L24), [pubspec.yaml](packages/zuraffa_purchase_macos/pubspec.yaml#L13-L24)

## The Dependency Graph: A DAG Pointing "Up"

Before reading the diagram, one convention: every arrow means **"depends on"** — the package at the tail cannot compile without the package at the head. With that convention fixed, the topology is a clean three-tier DAG with two external roots.

```mermaid
graph TD
    subgraph external["External — zuraffa fleet, hosted"]
        Z["zuraffa ^7.6.1"]
        S["zuraffa_subscriptions ^7.6.1"]
    end
    F["zuraffa_purchase<br/>facade · pure Dart · StoreApi contract"]
    P["zuraffa_purchase_platform<br/>shared store core · Flutter"]
    A["zuraffa_purchase_android<br/>Play Billing adapter"]
    I["zuraffa_purchase_ios<br/>StoreKit adapter"]
    M["zuraffa_purchase_macos<br/>StoreKit adapter"]
    F --> Z
    F --> S
    P --> F
    A --> F
    A --> P
    I --> F
    I --> P
    M --> F
    M --> P
```

Read the middle column carefully: `zuraffa_purchase_platform` depends on `zuraffa_purchase`, and the adapters depend on both. The **app-facing package sits at the top of the graph and the platform code hangs off it** — the inversion is the architecture. The repository's own README states the invariant plainly: the graph is a DAG of the form facade ← platform core ← the three adapters, and it stays acyclic because nothing in the family ever reaches back up. Sources: [README.md](README.md#L33-L37)

## Why Inverted: Dependency Inversion at Package Scale

The standard Flutter federated-plugin topology places a `platform_interface` package at the bottom: the app-facing package depends on the interface, and each platform implementation depends on the same interface, so the interface is the **sink** of the graph. This family inverts that arrangement deliberately. The platform-facing contract — the abstract `StoreApi` class with its `StoreProduct`, `StoreTransaction`, and `StorePurchaseRequest` value types — is declared **inside the facade**, and the platform core plus all three adapters implement it. The facade's barrel file exports the contract as part of its public surface, and a repository-wide grep confirms the reverse edge does not exist: no file under `packages/zuraffa_purchase/lib` imports `zuraffa_purchase_platform` or any adapter.

| Dimension | Standard federated plugin | This family |
| --- | --- | --- |
| Contract location | `platform_interface` package (graph sink) | App-facing facade (graph source) |
| App-facing package depends on | Interface package | Nothing in-family |
| Platform packages depend on | Interface package | Facade **and** shared core |
| New platform = | New leaf + interface unchanged | New leaf, zero facade change |

The payoff of putting the contract at the source is that the facade is **severable**: an app that drives its own store never resolves a single platform package, and the adapters are optional leaves that can be added per-platform without touching the root. The shared `StoreClient` transport seam in the platform core follows the same discipline one tier down — the flow programs against the seam, never against `package:in_app_purchase` directly — which is the same inversion repeated inside the core. Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L1-L39), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L1-L47), [store_client.dart](packages/zuraffa_purchase_platform/lib/src/store_client.dart#L5-L10)

## Acyclicity Across the Family Boundary

A family DAG is only as acyclic as its external edges, and the facade has exactly two: the `zuraffa` framework and `zuraffa_subscriptions`. The second one is the load-bearing edge for topology. `zuraffa_purchase` depends on `zuraffa_subscriptions` so that `PurchaseSubscriptionStore` can implement the subscription package's `SubscriptionStorePort` and hand a real purchase store straight to `SubscriptionService` — but the dependency is strictly one-way, because `zuraffa_subscriptions` pulls in no purchase package. The manifest comment records this as an explicit design constraint rather than an accident, and the class declaration in the facade is the implementation of that seam. If the subscription package ever grew a dependency on any purchase package, the graph would acquire a cycle through the facade and the whole topology would collapse; keeping that edge one-way is therefore a **topological invariant, not a convenience**. Sources: [pubspec.yaml](packages/zuraffa_purchase/pubspec.yaml#L12-L19), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L25)

## Native Pinning Keeps the Leaves Independent

The second topological decision lives in what the platform core **refuses** to depend on. `zuraffa_purchase_platform` declares `in_app_purchase` but pins no native implementation, and its manifest comment gives the reason: the native plugin is pinned by the adapter that owns it, so the shared core never pulls a native plugin an Android consumer can never use. Each leaf therefore carries exactly one native pin, and the pins differ per platform dialect.

| Package | Native pin | Consequence |
| --- | --- | --- |
| `zuraffa_purchase_platform` | none | An Android app never resolves `in_app_purchase_storekit` |
| `zuraffa_purchase_android` | `in_app_purchase_android: ^0.5.5` | Play Billing bundled only for Android consumers |
| `zuraffa_purchase_ios` | `in_app_purchase_storekit: ^0.4.15` | Pinned past 0.4.13 to avoid StoreKit 1 deprecation warnings |
| `zuraffa_purchase_macos` | `in_app_purchase_storekit: ^0.4.15` | Same pin as iOS — one StoreKit dialect, two leaves |

The iOS and macOS manifests add a second subtlety: `in_app_purchase` itself allows any 0.4.x StoreKit version, so the adapter's `^0.4.15` constraint is the only thing actually holding the version — the topology's correctness depends on the leaf, not the core, carrying the constraint. Sources: [pubspec.yaml](packages/zuraffa_purchase_platform/pubspec.yaml#L17-L22), [pubspec.yaml](packages/zuraffa_purchase_android/pubspec.yaml#L19-L22), [pubspec.yaml](packages/zuraffa_purchase_ios/pubspec.yaml#L19-L24), [pubspec.yaml](packages/zuraffa_purchase_macos/pubspec.yaml#L19-L24)

## Composition Happens in the App, Not in the Graph

Because the facade imports no adapter, the family has **no compile-time join point** — the graph is assembled at runtime, in the consuming app, through `get_it`. Each adapter exports a registration function (`registerAndroidPurchaseDependencies`, `registerIosPurchaseDependencies`, and the macOS sibling) that eagerly registers a `StoreApi` singleton, while the facade's `registerPurchaseDependencies` wires the port, service, and subscription store lazily over whatever store is present. The facade even ships a guard for the unwired case: `UnwiredPurchasePort` fails every call with a typed `PurchaseNotWired` error instead of hanging, so a missing adapter surfaces at the first purchase rather than as a silent no-op.

```mermaid
graph LR
    APP["Consumer app"] -->|"registerAndroidPurchaseDependencies (eager)"| G["get_it locator"]
    APP -->|"registerPurchaseDependencies (lazy)"| G
    G -->|"StoreApi singleton"| S["Adapter store<br/>(leaf of the DAG)"]
    G -->|"PurchasePort → PurchaseService<br/>→ PurchaseSubscriptionStore"| L["Facade services<br/>(root of the DAG)"]
```

The registration order is deliberately irrelevant — the port resolves the store when it is *used*, not when it is constructed — which is the mechanism that lets a topologically inverted graph still compose cleanly. The full registration and lazy-resolution mechanics belong to [Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration) and [Lazy Store Resolution and Unwired Port Safeguards](12-lazy-store-resolution-and-unwired-port-safeguards). Sources: [register.dart](packages/zuraffa_purchase_android/lib/src/register.dart#L14-L32), [register.dart](packages/zuraffa_purchase_ios/lib/src/register.dart#L14-L32), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L15-L82)

## Two Resolution Modes: Hosted Constraints and Dev-Time Path Links

The committed manifests tell only half the story, because the family resolves in two distinct modes. In **publish mode** — the state of `git` — every in-family edge is a hosted caret constraint (`zuraffa_purchase: ^7.6.1` and friends), which is what keeps the published tarballs clean and the graph resolvable from pub.dev alone. In **dev mode**, `scripts/restore_dev_setup.sh` rewrites every package's `dependency_overrides` section to point at every *other* family package via `path: ../<name>`, so the whole family resolves from one checkout; that state is explicitly dev-only and never committed, because pub does not strip overrides from the published archive.

| Mode | In-family edge | Where it lives | Committed? |
| --- | --- | --- | --- |
| Publish | Hosted `^7.6.1` | `dependencies:` in each `pubspec.yaml` | Yes |
| Dev | `path: ../<sibling>` | `dependency_overrides` / `pubspec_overrides.yaml` | Never |

The publish pipeline enforces this split mechanically. `prepare_for_publish.sh` bumps all five package versions and re-aligns every in-family constraint to `^<version>` in one pass, then runs a path-dependency check that fails the release if any `path:` appears outside the `dependency_overrides` section; `publish.sh` then publishes strictly in topological order — facade first, platform core second, then the three adapters — waiting until each in-family dependency is not merely API-visible but actually pub-resolvable before starting the next package. One fleet-wide override (`xml: 7.1.0`) is the exception that appears in every manifest, a transitive-resolution pin rather than a family edge. The full release choreography is covered in [Federated Publishing and Version Alignment](26-federated-publishing-and-version-alignment), and the local-linking workflow in [Local Development and Monorepo Linking](7-local-development-and-monorepo-linking). Sources: [PUBLISH.md](PUBLISH.md#L8-L15), [PUBLISH.md](PUBLISH.md#L49-L59), [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L34-L43), [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L89-L107), [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L3-L14)

## Verifying Acyclicity Yourself

The topology is small enough to verify by hand, and the check is worth internalizing because it is the guard against the family drifting into a cycle. The table lists every edge class and whether the codebase permits it; the two grep commands below it prove the forbidden classes are empty in `lib/`.

| Edge | Allowed? | Evidence |
| --- | --- | --- |
| facade → external (`zuraffa`, `zuraffa_subscriptions`) | Yes | Facade manifest `dependencies:` |
| platform core → facade | Yes | Core manifest + `store_client.dart` import |
| adapter → facade, adapter → platform core | Yes | Adapter manifests + `register.dart` imports |
| facade → platform core or any adapter | **No** | Zero hits under `packages/zuraffa_purchase/lib` |
| adapter → adapter | **No** | Zero hits in any `lib/` directory |

```bash
# Forbidden edge 1: the facade reaching down into the platform tier
grep -rln "package:zuraffa_purchase_platform" packages/zuraffa_purchase/lib   # expect: no output

# Forbidden edge 2: any production file importing an adapter package
grep -rn "package:zuraffa_purchase_android\|package:zuraffa_purchase_ios\|package:zuraffa_purchase_macos" \
  packages/*/lib --include="*.dart"                                            # expect: no output
```

Both commands return empty against the current tree, which is the machine-checkable form of the invariant the README states in prose. Run them in CI or before a release and a topology regression fails loudly instead of silently producing a cyclic family. Sources: [README.md](README.md#L33-L37)

## Where to Go Next

With the graph's shape established, the natural next step is the internal structure of the root package — how the facade's two ports (`PurchasePort` for the app, `StoreApi` for the platform) create the seams the whole topology hangs on — in [Hexagonal Architecture and Dual Port Seams](11-hexagonal-architecture-and-dual-port-seams). From there, [Lazy Store Resolution and Unwired Port Safeguards](12-lazy-store-resolution-and-unwired-port-safeguards) covers the runtime mechanism that makes the inverted graph composable, [Federated Publishing and Version Alignment](26-federated-publishing-and-version-alignment) covers the release-order choreography that keeps the hosted graph resolvable, and [Fleet Governance and Contribution Rules](27-fleet-governance-and-contribution-rules) covers the cross-repository rules — including the mono-version policy — that the topology inherits from the wider zuraffa fleet.