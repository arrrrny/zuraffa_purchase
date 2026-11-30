Testing an in-app purchase package without a phone, a store account, or a real payment is only possible if the package's contracts can be *driven* — fed scripted answers and watched as they record what happened. This page explains the two **scriptable seams** that ship inside the production library (`RecordingStoreApi` and `ScriptedPurchasePort`), the **test-local fakes** that stand in for the third-party store plugin and the transport layer, and the simple rules that keep every double honest. By the end you will know which double to reach for at each layer, what each one records, and how the TDD subjects use them to exercise the *real* implementation.

## What a Seam Is — and Why It Needs a Double

A **seam** is a contract boundary where one layer hands control to another: the domain speaks to a `PurchasePort`, the platform code speaks to a `StoreApi`, and the store flow runs over a `StoreClient`. A **test double** is a stand-in that implements the same contract, so the layer above it can run unchanged — no device, no network, no store account. The package deliberately places a double at *every* seam, so each layer can be tested in isolation while the layers above still run their real code.

The relationship is a simple ladder: each contract has exactly one double, and each double answers only for its own layer. The two doubles that ship in `lib/src` sit at the domain and store seams; the fakes in the platform and native packages sit at the transport and plugin seams underneath them.

```mermaid
flowchart TD
    subgraph Domain["zuraffa_purchase (app-facing)"]
        PS["PurchaseService / PurchaseSubscriptionStore<br/>(real code)"]
        PP["PurchasePort contract"]
        SP["ScriptedPurchasePort<br/>SHIPPED double"]
        SA["StoreApi contract"]
        RA["RecordingStoreApi<br/>SHIPPED double"]
        PS --> PP
        PP -.-> SP
        SA -.-> RA
    end
    subgraph Platform["zuraffa_purchase_platform"]
        SC["StoreClient contract"]
        FS["FakeStoreClient<br/>test-local fake"]
        IAP["InAppPurchaseStoreApi / StoreEventQueue<br/>(real code)"]
        SC -.-> FS
        IAP --> SC
    end
    subgraph Plugin["in_app_purchase plugin"]
        IP["InAppPurchasePlatform (static singleton)"]
        FP["FakeInAppPurchasePlatform<br/>test-local fake"]
        IP -.-> FP
    end
    RA --> SA
    FS --> IP
```

Two terms are worth fixing before going further. A **fake** is a double with real behavior written by hand (it records calls and answers with scripted data); a **stub** is a double that only exists to satisfy an interface, with empty bodies. The package uses both, and the distinction matters when you read the tests.

Sources: [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L1-L47), [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L5-L36), [store_client.dart](packages/zuraffa_purchase_platform/lib/src/store_client.dart#L5-L39)

## The Twin Doubles: One per Seam

The defining decision of this codebase is that the two most important doubles are **not test files** — they live in `lib/src` and are exported from the package barrel, which makes them *public API*. The README states the intent plainly: `RecordingStoreApi` "is a supported part of the API, not an implementation detail: it is the scriptable store double an app uses to drive the store without a device and without a platform adapter." Because they ship, consuming apps can drive their own store logic in tests, and the TDD subjects can import them from the public barrel exactly as an app would.

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L27-L39), [README.md](packages/zuraffa_purchase/README.md#L43-L48)

### RecordingStoreApi — the store seam's double

`RecordingStoreApi` implements the platform-facing `StoreApi` contract and follows one pattern everywhere: **script the inputs, record the calls, broadcast the events**. You construct it with a `catalog`, an optional `onPurchase` handler that produces the transaction for a purchase, a list of `restoredTransactions` to replay, and an `available` flag for reachability. Every call the port makes is then recorded in a public list — `purchaseRequests`, `completedTransactionIds` — so a test can assert not just the answer but *what the store was asked to do*.

The subtlety that makes this double genuinely useful is the **broadcast**: `purchase` and `restore` do not only return their transactions, they also push them onto the store's transaction stream. That mirrors a real store, where the outcome arrives as an event, and it lets the event-driven machinery above (the queue and the waiting flow) be exercised end-to-end. A test that needs a transaction to arrive *outside* a purchase call uses `emit()` directly. When no `onPurchase` handler is scripted, the default answer is a completed purchase with id `tx-<productId>` — deterministic and easy to assert.

Sources: [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L5-L58), [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L60-L100)

### ScriptedPurchasePort — the domain seam's twin

`ScriptedPurchasePort` is described in its own documentation as "the domain-level twin of `RecordingStoreApi`": the store seam has a scriptable double, so the port seam needs one too, letting the purchase domain be driven "without a device and without a platform adapter." It implements `PurchasePort` with the same record-and-script shape — `purchaseIntents` records what was purchased (so the adapter's field mapping can be asserted through the public double), `finishedTransactionIds` records finishes, and `catalog` / `outcome` / `restored` supply the answers.

Two design details are deliberate teaching points. First, the scripted `failure` is typed `Object?`, not `PurchaseException?` — the comment explains why: a test double must be able to raise "something the domain does not own — a test double for a store that answers with nonsense," which is how the domain's error translation gets tested against foreign errors. Second, the default `outcome` uses `purchasedAt: 0` (the Unix epoch) on purpose: the adapter derives expiry from `purchasedAt + billingPeriod`, so the default outcome is *already expired* once it passes through the adapter — the doc comment tells you to pass a real timestamp for a meaningful expiry. Also note that `finish` records the id only when it *succeeds*; a call that raised the scripted failure "did not finish anything," and the test asserts exactly that.

Sources: [scripted_purchase_port.dart](packages/zuraffa_purchase/lib/src/scripted_purchase_port.dart#L8-L51), [scripted_purchase_port.dart](packages/zuraffa_purchase/lib/src/scripted_purchase_port.dart#L53-L100)

### Comparing the twins

| Aspect | `RecordingStoreApi` | `ScriptedPurchasePort` |
|---|---|---|
| Contract implemented | `StoreApi` (platform-facing) | `PurchasePort` (domain-facing) |
| Answers with | `StoreTransaction` objects | `PurchaseOutcome` objects |
| Scripted failure | Not supported (script via `onPurchase`) | Any `Object?` via `failure` |
| Records | `purchaseRequests`, `completedTransactionIds` | `purchaseIntents`, `finishedTransactionIds` |
| Event behavior | Broadcasts on the transaction stream; `emit()` for out-of-band events | None (synchronous answers) |
| Shipped as | Public API, exported from the barrel | Public API, exported from the barrel |

Sources: [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L21-L50), [scripted_purchase_port.dart](packages/zuraffa_purchase/lib/src/scripted_purchase_port.dart#L23-L72)

## Test-Local Fakes: Standing In for the Plugin and the Transport

Not every seam gets a shipped double. Where the seam faces a **third-party type** the package cannot change, or where the scenario is meaningful only inside the test suite, the double lives in the test file itself. There are three such fakes, and each teaches a different trick.

**`FakeStoreClient`** (in the platform package's store-api test) fakes the `StoreClient` transport seam. Its distinctive feature is `emitOnStart`: transactions emitted *while `startPurchase` is still in flight*. That reproduces the StoreKit 2 shape, where the store reports the purchase before the purchase call returns — the exact race the real store flow must survive. The fake can also be scripted to throw from `startPurchase` or `restore`, and it records `purchaseRequests` and `completed` just like the shipped doubles.

Sources: [in_app_purchase_store_api_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_store_api_test.dart#L7-L61)

**`FakeInAppPurchasePlatform`** (in the platform package's client test) fakes the `in_app_purchase` plugin itself. Because the plugin's API is a **static singleton**, the fake cannot be injected — instead the test *replaces* the singleton (`InAppPurchasePlatform.instance = platform`) and, crucially, sets `debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia` first. The comment explains the trap: the plugin registers the native store of the host platform the first time it is asked, "which opens a real channel to a store that is not there"; a platform the plugin knows nothing about keeps it from doing that. The fake then scripts the catalog, an optional `queryError`, an `acceptPurchase` refusal flag, and records `purchaseParams` and `completed`.

Sources: [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L12-L86), [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L127-L141)

**`_FakeStoreClient`** (duplicated in the Android, iOS, and macOS package tests) is a minimal **stub**: every method has an empty or trivial body, because those tests only need *something* that satisfies `StoreClient` to prove that `createAndroidPurchaseStore` builds a `StoreApi` over the injected client and that DI registration keeps the first store. No recording, no scripting — a stub doing exactly one job.

Sources: [android_purchase_store_test.dart](packages/zuraffa_purchase_android/test/android_purchase_store_test.dart#L9-L47)

### Shipped double vs. test-local fake

| Question | Shipped double (`lib/src`) | Test-local fake (`test/`) |
|---|---|---|
| Who may use it? | Any app or test, via the public barrel | Only the test file it lives in |
| Why does it exist? | The seam is part of the package's public contract | The seam faces a third-party type, or the scenario is test-only |
| Examples | `RecordingStoreApi`, `ScriptedPurchasePort` | `FakeStoreClient`, `FakeInAppPurchasePlatform`, `_FakeStoreClient` |
| Extra powers | Broadcast streams, out-of-band `emit()` | Singleton replacement, in-flight emission, platform override |

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L36-L37), [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L129-L135)

## How the Doubles Drive the Real Implementation

The payoff of all this scripting is visible in the TDD subjects under `lib/tdd`. A subject is the *implementation* half of a behavior: it wires the **real** `PurchaseService` (or `PurchaseSubscriptionStore`) over a double and returns the observable outcome, while the paired test asserts that outcome. Nothing in the production domain is faked — only the store at the bottom is scripted. The unit-lane wiring script describes the pattern in one sentence: "the subject drives the REAL implementation over the scriptable `RecordingStoreApi` and returns the observable outcome."

```mermaid
sequenceDiagram
    participant T as Test (u1_test.dart)
    participant S as Subject (u1_subject.dart)
    participant Svc as PurchaseService (REAL)
    participant D as RecordingStoreApi (double)
    T->>S: subject_u1(['pro.monthly', 'ghost.product'])
    S->>D: new with scripted catalog
    S->>Svc: products(ids) via StoreApiPurchasePort
    Svc->>D: isAvailable() + queryProducts(ids)
    D-->>Svc: filtered StoreProduct list
    Svc-->>S: List<CatalogProduct>
    S-->>T: products (asserted: ids, price, currency)
```

The subject for behavior U1 is the canonical example: it builds a `RecordingStoreApi` with two catalog products, wraps it in the real `StoreApiPurchasePort`, calls `PurchaseService.products`, and asserts that the ids the store does not offer are absent while the offered ones travel with their price and currency. The error-path twin (spec 002, U1) swaps in a `ScriptedPurchasePort` with a scripted `failure` and asserts the domain translates it into a `SubscriptionException`. The seam-wiring scripts that generate these subjects are covered on the next page; the mutation testing that proves the tests can fail is covered in [Running Tests and Mutation Verification](8-running-tests-and-mutation-verification).

Sources: [u1_subject.dart](packages/zuraffa_purchase/lib/tdd/001-purchase-store/u1_subject.dart#L28-L45), [u1_subject.dart](packages/zuraffa_purchase/lib/tdd/002-subscription-error-vocabulary/u1_subject.dart#L37-L51), [wire_unit_seams.py](packages/zuraffa_purchase/tool/wire_unit_seams.py#L1-L10)

## Rules of the Road for Beginners

Four conventions keep the doubles trustworthy, and each is enforced by a test you can read. **Record everything the double was asked** — `di_test.dart` drives the real DI registration over `RecordingStoreApi` and asserts both the wiring and the answers, so a regression in either shows up. **Script failures as foreign objects when testing translation** — the `Object?` failure on `ScriptedPurchasePort` exists so the domain can be proven against errors it does not own. **Respect documented stub values** — the epoch `purchasedAt` default is a feature, not a bug; pass a real stamp when the scenario needs a live expiry. **Close what you open** — both shipped doubles hold a broadcast `StreamController` and expose `close()`/`dispose()`, and the platform fakes are closed in `tearDown`, so a test never leaks a stream into the next one.

Sources: [di_test.dart](packages/zuraffa_purchase/test/di_test.dart#L6-L33), [scripted_purchase_port_test.dart](packages/zuraffa_purchase/test/scripted_purchase_port_test.dart#L107-L128), [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L52-L61)

## Where to Go Next

To see the scripts that generate the subjects and wire the seams mechanically, continue to [TDD Harness and Seam Wiring Scripts](25-tdd-harness-and-seam-wiring-scripts). For the theory behind placing a double at each contract boundary, read [Hexagonal Architecture and Dual Port Seams](11-hexagonal-architecture-and-dual-port-seams) and [Lazy Store Resolution and Unwired Port Safeguards](12-lazy-store-resolution-and-unwired-port-safeguards). To understand what the platform-side fakes are standing in for, see [Store Client Transport and In-App Purchase Adapter](16-store-client-transport-and-in-app-purchase-adapter) and [Sequence-Guarded Event Queue and Race Prevention](17-sequence-guarded-event-queue-and-race-prevention).