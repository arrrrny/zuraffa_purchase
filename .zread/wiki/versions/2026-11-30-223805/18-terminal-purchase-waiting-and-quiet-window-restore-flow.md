The store's transaction stream is a firehose with no memory, but the `StoreApi` contract promises something quite different: `purchase` **resolves with the terminal transaction for one product**, and `restore` **resolves with everything the store replayed**. `InAppPurchaseStoreApi` is the single place where that promise is kept — it is the flow layer that sits above the transport seam (`StoreClient`) and below the domain port, and it is deliberately the only class in the core that owns *waiting*. Everything else in the platform package is either a type mapping (the client) or a buffering primitive (the queue); the two waits, their ordering relative to the store request, their cancellation, and their failure surfaces are all defined here.

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L6-L40), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L6-L32), [store_client.dart](packages/zuraffa_purchase_platform/lib/src/store_client.dart#L5-L27)

## Two Waits with Opposite Settlement Semantics

The class exposes exactly two awaited operations, and they are structurally inverse. A purchase waits for **one** matching event and takes the first; a restore waits for the stream to **go quiet** and takes everything. The table below is the whole contract in one view, because the asymmetry is the design, not an accident of implementation.

| Dimension | `purchase` | `restore` |
|---|---|---|
| Queue primitive | `waitForTerminal(productId, timeout)` | `collect(quietPeriod, timeout)` |
| Settles on | First non-`restored`, non-`pending` transaction for the product | Quiet period elapsing with no new arrival |
| Result shape | `StoreTransaction` (the first) | `List<StoreTransaction>` (arrival order, unmodifiable) |
| Empty result meaning | The store never answered → typed `timeout` | The user owns nothing → legitimately empty list |
| Hard ceiling | `purchaseTimeout` (default 2 min) | `restoreTimeout` (default 1 min) |
| Idle window | none | `restoreQuietPeriod` (default 2 s), restarted per arrival |
| Account scoping | `StorePurchaseRequest.appAccountId` | `restoreAccountId` → `client.restore(applicationUserName:)` |

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L19-L40), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L49-L93), [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L88-L173)

The empty-result asymmetry is the reason two primitives exist at all. For a purchase, silence is a **failure** — the sheet was opened and the store never produced a terminal transaction, so the flow converts the empty list into `PurchaseException.timeout` with a message naming the product and the elapsed seconds. For a restore, silence is an **answer** — an empty list is returned verbatim and the domain maps it to "no entitlements". Collapsing the two into one primitive would force one of these meanings to be wrong.

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L69-L76), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L84-L93), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L84-L89)

## The Arming Discipline: Arm, Ask, Await

Both operations follow one ordering rule, and it is the same rule in both: **arm the wait, then ask the store, then await**. The waiter's subscription is live before `startPurchase` / `restore` is invoked, so an event the store emits *while the request is still in flight* is captured rather than dropped. This is not defensive style; it is a shipped fix. StoreKit 2 (`in_app_purchase_storekit >= 0.4`, the default) delivers the purchased transaction before `SK2Product.purchase` returns, and because the queue's controller is a broadcast stream with no replay buffer, an event that arrives before the waiter subscribes is lost forever — the purchase then hangs until `purchaseTimeout` and fails with a misleading timeout. The regression is named in the changelog as the Pro→Max upgrade hang.

```mermaid
sequenceDiagram
    autonumber
    participant App
    participant API as InAppPurchaseStoreApi
    participant Q as StoreEventQueue
    participant C as StoreClient
    participant S as Store

    App->>API: purchase(request)
    API->>Q: waitForTerminal(productId, purchaseTimeout)
    Q-->>API: PendingStoreEvent (subscription live)
    API->>C: startPurchase(request)
    C->>S: buyNonConsumable(param)
    S-->>C: accepted
    C-->>API: accepted
    Note over S,Q: StoreKit 2 may emit the transaction here,<br/>while startPurchase is still in flight
    S-->>C: transaction batch
    C-->>Q: List<StoreTransaction>
    Q-->>API: first matching terminal transaction
    API-->>App: StoreTransaction
```

The second half of the discipline is cancellation. If the store **rejects** the request — `startPurchase` or `restore` throws — the already-armed wait is cancelled before the error is rethrown, so a failed request does not leave a live subscription and a pending timer behind. Cancellation is quiet by contract: `PendingStoreEvent.cancel()` tears down the timer and the subscription and the future *never completes*, which is safe precisely because the caller has already stopped caring (it is propagating the store's own error).

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L49-L93), [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L20-L29), [CHANGELOG.md](packages/zuraffa_purchase_platform/CHANGELOG.md#L5-L8)

## The Quiet Window, Restated as a Flow

`restore` delegates the windowing to `collect`, whose behaviour is worth restating at flow level because the failure mode it prevents is invisible in the API signature. A restore on a real store is not a single callback: StoreKit and Play Billing both replay transactions in batches, and a user with several subscriptions produces a burst that can span seconds. A naive "wait for the first batch, then return" reports a **slow restore as an empty one**, which the app then renders as "you own nothing" — the most damaging possible wrong answer in a purchase SDK.

```mermaid
flowchart TD
    A["restore() called"] --> B["collect(quietPeriod, timeout) armed<br/>startSeq = current seq"]
    B --> C["client.restore(applicationUserName: restoreAccountId)"]
    C -->|"throws"| D["pending.cancel()<br/>rethrow store error"]
    C -->|"accepted"| E{"event.seq >= startSeq?"}
    E -- "no (earlier session replay)" --> E
    E -- "yes" --> F["append to collected<br/>restart quietTimer"]
    F --> E
    E -- "quietTimer fires" --> G["settle: unmodifiable collected"]
    E -- "hardTimer fires" --> H["settle: unmodifiable collected<br/>(partial, but bounded)"]
    B -- "quietTimer fires with no arrivals" --> G
    G --> I["List<StoreTransaction> → domain restore()"]
    H --> I
```

Two timers, one settle. The `quietTimer` is cancelled and re-armed on every accepted arrival, so the window measures *silence*, not total duration; the `hardTimer` is the absolute ceiling and exists so that a store which emits continuously cannot pin the restore open forever. Whichever fires first calls the same `finish()`, which is idempotent via `completer.isCompleted` and returns an unmodifiable snapshot of the collected list in arrival order. The sequence guard (`event.seq < startSeq`) applies here too, so a restore never absorbs a transaction the queue had already sequenced before the restore began.

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L79-L93), [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L135-L173)

## Failure Surfaces

The flow layer has exactly three failure surfaces, and keeping them distinct is what lets the domain make different retry decisions. A store error raised by the transport is **propagated unchanged** (the client has already mapped it to a typed domain failure via its `errorFactory`); a silent purchase becomes a **typed `timeout`**; a restore that stays quiet is **not a failure at all**. The table also records what the immediate consumer does with each shape, which is the boundary this page shares with the port mapping.

| Condition | Surface at `StoreApi` | Type / code | Recoverable | Consumer reaction |
|---|---|---|---|---|
| `startPurchase` / `restore` throws | Propagated as-is | Whatever the client's `errorFactory` produced | per type | Rethrown to the caller |
| Purchase silent for `purchaseTimeout` | `PurchaseException.timeout` | `timeout` | `true` | Typed failure; distinct message and retry |
| Purchase resolves `cancelled` / `failed` | Returned as a transaction | `cancelled` / `failed` status | — | Port maps to `PurchaseException.cancelled()` / `storeError` |
| Restore quiet for `restoreQuietPeriod` | Empty list | — | — | "No entitlements" |
| Restore exceeds `restoreTimeout` | Partial list | — | — | Whatever arrived before the ceiling |

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L63-L92), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L84-L93), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L66-L89)

Note the deliberate placement of the `cancelled` / `failed` decision. `waitForTerminal` treats only `restored` and `pending` as disqualifying, so a dismissed sheet and a failed purchase both **settle** the wait; the flow returns them, and the port — not the flow — converts them into typed failures. This keeps the flow store-agnostic: it resolves "the terminal transaction of this request" and knows nothing about which statuses the domain considers errors.

Sources: [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L116-L123), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L22-L32), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L73-L81)

## Configuration and Per-Platform Defaults

Four knobs govern the flow, and all four are threaded unchanged from the platform adapter's registration function down to the constructor, so an app configures the flow at the same call site where it registers the store. Defaults are identical across iOS, macOS and Android — the flow is shared, and only the client's dialect seams differ.

| Knob | Default | Effect | Overridable at |
|---|---|---|---|
| `purchaseTimeout` | 2 min | Ceiling on the terminal wait; also interpolated into the timeout message | `registerIosPurchaseDependencies` / `createIosPurchaseStore` (and macOS / Android equivalents) |
| `restoreQuietPeriod` | 2 s | Idle window that must elapse before a restore settles | same |
| `restoreTimeout` | 1 min | Absolute ceiling on a restore | same |
| `restoreAccountId` | `null` | Account id replayed to the store as `applicationUserName` | same |

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L34-L40), [register.dart](packages/zuraffa_purchase_ios/lib/src/register.dart#L14-L32), [ios_purchase_store.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_store.dart#L16-L34), [android_purchase_store.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_store.dart#L15-L34)

The eager registration in the adapter is part of the flow's correctness, not just its ergonomics: the store is registered as a singleton at app start so the queue's single source subscription is live before any replay arrives, because a transaction the store replays on launch is only delivered to a listener that was already subscribed.

Sources: [register.dart](packages/zuraffa_purchase_ios/lib/src/register.dart#L6-L13), [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L59-L61)

## Precision Notes for Implementers

Four details are routinely misread and are worth stating explicitly, because each one changes what a reader believes the code guarantees.

**The `fromSeq` watermark is unused by the flow.** `waitForTerminal` accepts an optional `fromSeq`, and its doc comment describes it as "the sequence the store had reached when it accepted the purchase request" — but `InAppPurchaseStoreApi` never passes it, so the effective lower bound is the sequence at *arm* time, which is *before* the request. The 7.3.9 arming fix and the older "start from the accepted sequence" wording therefore describe two different watermarks; the code implements the former. The guard still excludes earlier-session replays, because those were sequenced when the queue began listening at registration, long before the purchase was armed.

Sources: [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L88-L104), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L50-L62), [CHANGELOG.md](packages/zuraffa_purchase_platform/CHANGELOG.md#L35-L42)

**The spec and the implementation disagree on the timeout code.** The specification's edge case says a purchase that never reaches a terminal state "times out with a typed recoverable `store_unavailable` failure", while the implementation raises `PurchaseException.timeout` (`code: 'timeout'`, `recoverable: true`) and the changelog explicitly argues for that choice — "the sheet was opened and the store never answered, which is a different condition with a different retry decision". The code and changelog agree; the spec line is stale.

Sources: [spec.md](packages/zuraffa_purchase/specs/001-purchase-store/spec.md#L165-L169), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L84-L93), [CHANGELOG.md](packages/zuraffa_purchase_platform/CHANGELOG.md#L40-L43)

**`transactions` is a re-publication, not a replay.** The API's `transactions` getter is an `async*` loop over the queue's broadcast `events`, yielding each event as a **single-element list**. It therefore has no buffering and no sequence filtering of its own: a late subscriber sees only what arrives after it subscribes, and the batch shape of the source is not preserved.

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L98-L106), [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L63-L86)

**`dispose()` does not settle in-flight waits.** Disposal cancels the queue's source subscription and closes the controller; it does not complete pending futures. A wait that is in flight when the store is torn down settles on its own timer — empty, since no further events can arrive — which is why disposal is safe to call repeatedly and why callers must not treat it as a cancellation point.

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L105-L106), [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L175-L180), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L41-L46)

## Verification Surface

The flow is verified at two levels: the queue primitives are driven directly against a raw broadcast `StreamController`, and the same behaviours are re-driven through `InAppPurchaseStoreApi` over a scriptable `StoreClient` whose `emitOnStart` reproduces the StoreKit 2 delivery order. The StoreKit case is the one that would silently regress — it is the only test that fails if the arming order is ever inverted.

| Behaviour | Assertion | Test |
|---|---|---|
| StoreKit 2 in-flight delivery | Purchase resolves with `tx-sk2` | `in_app_purchase_store_api_test.dart` |
| Terminal transaction for the product | Resolves with `tx-1` | `in_app_purchase_store_api_test.dart` |
| `restored` / `pending` at the API level | Typed `timeout`, `recoverable: true` | `in_app_purchase_store_api_test.dart` |
| Silent purchase | Typed `timeout` naming the product | `in_app_purchase_store_api_test.dart` |
| `startPurchase` throws | Error propagated, no hang | `in_app_purchase_store_api_test.dart` |
| Restore with two batches | Both transactions, in order | `in_app_purchase_store_api_test.dart` |
| Silent restore | Empty list | `in_app_purchase_store_api_test.dart` |
| `restore` throws | Error propagated | `in_app_purchase_store_api_test.dart` |
| Quiet period vs. hard ceiling | Ceiling wins when quiet never comes | `store_event_queue_test.dart` |
| `fromSeq` watermark | Older event excluded, newer accepted | `store_event_queue_test.dart` |

Sources: [in_app_purchase_store_api_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_store_api_test.dart#L112-L249), [store_event_queue_test.dart](packages/zuraffa_purchase_platform/test/store_event_queue_test.dart#L121-L193)

## Where to Go Next

The flow's mechanics are now established; the natural next step is the dialect layer that supplies the client's store-specific knowledge — billing period resolution and ISO-8601 period handling — in [Platform Dialect Seams and ISO-8601 Period Resolution](19-platform-dialect-seams-and-iso-8601-period-resolution). For the queue primitives this page consumes (sequence stamping, the four guards, the bounded `recent` buffer), read [Sequence-Guarded Event Queue and Race Prevention](17-sequence-guarded-event-queue-and-race-prevention); for the transport seam and the `in_app_purchase` adapter that sits beneath the flow, read [Store Client Transport and In-App Purchase Adapter](16-store-client-transport-and-in-app-purchase-adapter). To see how the resolved transactions become domain outcomes — including the `cancelled` / `failed` mapping and the typed `timeout` — continue with [Querying Products and Launching Purchases](5-querying-products-and-launching-purchases) and [Restoring and Finishing Transactions](6-restoring-and-finishing-transactions), then [Typed Failure Taxonomy and Error Translation](14-typed-failure-taxonomy-and-error-translation).