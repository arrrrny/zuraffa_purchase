The store's transaction stream is a **firehose with no memory**: it emits batches of `StoreTransaction` objects as the platform decides, replaying unfinished purchases at launch, reporting a purchase while the purchase call is still in flight, and staying silent for minutes at a time. `StoreEventQueue` converts that firehose into two deterministic waits — a *terminal purchase* and a *settled restore* — and it does so under a **monotonic sequence guard** that makes "which event belongs to this attempt?" a question with a numeric answer rather than a heuristic. This page documents the queue's internal mechanics: the single-subscription fan-out, the sequence lower bound, the status filter, the arming order that closes the in-flight window, and the cancellation and disposal semantics that keep an abandoned wait from leaking or resolving. The transport the queue sits on is covered in [Store Client Transport and In-App Purchase Adapter](16-store-client-transport-and-in-app-purchase-adapter); the flow-level narrative of purchase and restore timing belongs to [Terminal Purchase Waiting and Quiet-Window Restore Flow](18-terminal-purchase-waiting-and-quiet-window-restore-flow).

## The Two Races the Queue Closes

Every purchase implementation faces the same pair of ordering hazards, and they pull in opposite directions. The first is **loss by lateness**: the queue's broadcast controller has no replay buffer, so an event emitted before a waiter subscribes is dropped permanently, and the purchase then hangs until its timeout expires. This is not hypothetical — StoreKit 2 (via `in_app_purchase_storekit >= 0.4`) delivers the purchased transaction while `SK2Product.purchase` is still in flight, which produced the Pro→Max upgrade hang recorded in the platform changelog. The second hazard is **resolution by an event that was never this attempt's outcome**: a transaction the store replays from an earlier session, or a restored/deferred one, must not settle a fresh purchase, because the caller would then grant entitlement on the strength of a leftover record. The queue answers the first hazard with **arming order** (subscribe before asking) and the second with a **sequence lower bound** plus a **status predicate**.

Sources: [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L5-L18), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L50-L62), [CHANGELOG.md](packages/zuraffa_purchase_platform/CHANGELOG.md#L5-L8)

## One Subscription, One Total Order

The queue subscribes to the store's stream **exactly once**, in its constructor, and from that point on it is the single point of arrival for every transaction in the process. Each incoming batch is flattened: `_onBatch` walks the list and mints one `StoreEvent` per transaction, stamping it with `_nextSeq++` before adding it to the bounded diagnostic buffer and pushing it to the broadcast controller. Because Dart's event loop is single-threaded, the increment and the dispatch are never interleaved with a listener's own execution, so the sequence numbers form a **total order of arrival** without any lock, mutex, or atomic primitive. The `seq` getter exposes the *next* value, which is precisely what a new waiter needs as its starting point.

The diagram below shows the fan-out: one source subscription on the left, the per-transaction sequence assignment in the middle, and the two consumer surfaces on the right — the broadcast `events` stream (re-published by the store API as `transactions`) and the waiters armed by `waitForTerminal` / `collect`.

```mermaid
flowchart LR
    S["StoreClient.transactionStream<br/>List&lt;StoreTransaction&gt; batches"] --> Q["StoreEventQueue._onBatch"]
    Q -->|"for each transaction"| N["_nextSeq++<br/>StoreEvent(seq, tx)"]
    N --> R["_recent (bounded, 64)"]
    N --> C["_controller (broadcast)"]
    C --> W1["waitForTerminal waiter"]
    C --> W2["collect waiter"]
    C --> T["StoreApi.transactions<br/>(re-published, filtered by nothing)"]
```

Two consequences follow from this shape. First, the **`recent` buffer is diagnostic, not authoritative**: it is capped at `recentLimit = 64` and is never consulted to settle a wait, so correctness never depends on how far back the buffer reaches. Second, the broadcast controller means every consumer is responsible for its own subscription lifetime — there is no replay to fall back on, which is exactly why arming order matters so much.

Sources: [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L31-L86), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L95-L106), [store_client.dart](packages/zuraffa_purchase_platform/lib/src/store_client.dart#L13-L15)

## The Sequence Guard

Both wait primitives compute a `startSeq` and then discard every event strictly below it: `if (event.seq < startSeq) return;`. The comparison is a **strict lower bound on a half-open interval**, so an event stamped with exactly `startSeq` — the first event minted after the waiter's snapshot — is accepted. By default `startSeq` is `_nextSeq` read at arm time (`fromSeq ?? _nextSeq`); the optional `fromSeq` parameter exists for a caller that must arm *after* the store has accepted a request and wants to pin the boundary to an earlier watermark. The store API's own comment describes that watermark as "the sequence the store had reached when it accepted the purchase request," but the shipped flow does not use `fromSeq` at all: it arms first, so the effective boundary is the sequence at arm time. The parameter is a supported extension point, not a path the current flow takes.

The table below separates the four independent guards, because they are frequently conflated. Each one is individually testable, and each one blocks a different class of wrong resolution.

| Guard | Mechanism | Blocks | Location |
|---|---|---|---|
| Temporal (arming order) | Waiter subscribes before `startPurchase` / `restore` | Event lost to broadcast, purchase hangs to timeout | `purchase` / `restore` bodies |
| Sequence (lower bound) | `event.seq < startSeq` → ignore | Replay of an earlier session's unfinished transaction | `waitForTerminal`, `collect` |
| Product identity | `event.transaction.productId != productId` → ignore | A concurrent purchase of another product settling this wait | `waitForTerminal` |
| Status predicate | `restored` and `pending` → ignore | A restored or deferred transaction posing as a fresh outcome | `waitForTerminal` |

Sources: [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L88-L123), [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L135-L163), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L56-L58)

## Arming Before the Request

The purchase path is ordered deliberately: **arm, then ask, then await**. `_queue.waitForTerminal(...)` is called before `client.startPurchase(request)`, so the subscription is already live when the store answers; only the request's acceptance is awaited afterwards. If `startPurchase` throws, the pending wait is cancelled and the error rethrown, which prevents an orphaned listener and timer from surviving a failed attempt. The regression test encodes the exact StoreKit 2 shape — a fake client that emits during `startPurchase` via `emitOnStart` — and asserts the purchase still resolves with that transaction rather than expiring.

The before/after contrast below is the whole content of the 7.3.9 fix: the same broadcast queue, the same sequence guard, with only the subscription's position relative to the request changed.

| Aspect | Before (wait armed after the request) | After (wait armed before the request) |
|---|---|---|
| StoreKit 2 in-flight delivery | Event dropped; purchase hangs to `purchaseTimeout` | Event captured; purchase resolves immediately |
| Replayed transaction from an earlier session | Excluded by seq guard | Still excluded — the guard is independent of arm order |
| `startPurchase` throws | Wait already armed, then abandoned | Wait armed, then cancelled explicitly, error rethrown |
| Failure surface | Typed `timeout` after 2 minutes | The store's own error, or a typed `timeout` only if truly silent |

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L49-L77), [in_app_purchase_store_api_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_store_api_test.dart#L129-L147), [in_app_purchase_store_api_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_store_api_test.dart#L18-L21)

## Status Filtering and the Deferred Asymmetry

`waitForTerminal` treats only two statuses as disqualifying: `restored` ("a restored transaction is not the outcome of a fresh purchase") and `pending` ("a deferred purchase has not reached a terminal state"). Everything else that matches product and sequence settles the wait — including `cancelled` and `failed`, which are terminal *for the request* even though they are not successful outcomes. This produces a **documented asymmetry worth knowing before you build on the contract**: `StoreApi.purchase` states that "a deferred purchase resolves with a transaction in the `pending` status," yet at the `InAppPurchaseStoreApi` layer a `pending` transaction never settles the wait and the call instead fails with the typed `timeout` failure. A deferred outcome is still observable, but through the other two surfaces: the unfiltered `transactions` stream, and `collect()`, which applies no status predicate at all and therefore returns restored, pending, and purchased transactions alike with their states preserved.

| Status | Settles `waitForTerminal`? | Rationale in code | Reachable via `collect()` / `transactions` |
|---|---|---|---|
| `purchased` | Yes | The fresh outcome | Yes |
| `cancelled` | Yes | Terminal for the request; caller maps it | Yes |
| `failed` | Yes | Terminal for the request; caller maps it | Yes |
| `restored` | No | Not this purchase's outcome | Yes |
| `pending` | No | Has not reached a terminal state | Yes |

Sources: [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L116-L123), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L22-L32), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L112-L118), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L84-L93)

## The Quiet-Window Collector

`collect()` inverts the problem: instead of waiting for *one* matching event, it waits for the stream to **go quiet**. It arms two timers — a `quietTimer` that is cancelled and re-armed on every arrival, and a `hardTimer` that is the absolute ceiling — and settles when either the quiet period elapses or the ceiling is hit, whichever comes first. The sequence guard applies identically (`startSeq = _nextSeq` at arm time), so a restore cannot collect transactions that arrived before it was requested. Re-arming the quiet timer is what prevents a **slow restore from being reported as an empty one**: a store that dribbles out restored transactions over several seconds keeps pushing the window forward, while a genuinely silent store settles empty at `quietPeriod`.

```mermaid
flowchart TD
    A["collect() armed<br/>startSeq = _nextSeq"] --> B{"event.seq >= startSeq?"}
    B -- no --> B
    B -- yes --> C["append to collected<br/>restart quietTimer"]
    C --> B
    B -- "quietTimer fires" --> D["finish: unmodifiable collected"]
    B -- "hardTimer fires" --> E["finish: unmodifiable collected"]
    A -- "quietTimer fires with no arrivals" --> D
```

The restore path wires this to the same arm-then-ask ordering as purchase, and cancels the pending wait if `client.restore(...)` throws. Defaults are a 2-second quiet period against a 1-minute ceiling, overridable per adapter at registration.

Sources: [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L135-L173), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L79-L93), [macos_purchase_store.dart](packages/zuraffa_purchase_macos/lib/src/macos_purchase_store.dart#L16-L34)

## Cancellation, Idempotence, and Disposal

A waiter is represented by `PendingStoreEvent`, which wraps the future together with a `cancel` closure that tears down both the timer and the subscription. Cancellation is **quiet by contract**: "Abandons the wait. The future never completes." That is a deliberate choice — a caller that stopped caring must not be resolved by a late event, and a `Future` that completes into an abandoned `await` is harder to reason about than one that simply never fires. Every settle path runs through a `finish` helper guarded by `completer.isCompleted`, so a timeout racing an arrival, or a quiet timer racing the hard ceiling, completes the future exactly once; the same helper cancels the sibling timer and the subscription, so no resource outlives its wait.

Disposal is deliberately narrow: `dispose()` cancels the queue's single source subscription and closes the broadcast controller, and nothing more. It does **not** complete in-flight waits — those settle on their own timers (empty, if the stream is gone) — and it is safe to call repeatedly, matching the `StoreApi.dispose()` contract that a store "releases the subscription here, so a torn-down store does not keep the process alive." The store API delegates its own `dispose()` straight to the queue, which is why the platform changelog can claim both that the subscription is released and that the diagnostic buffer is bounded.

Sources: [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L20-L29), [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L109-L114), [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L175-L179), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L41-L46), [CHANGELOG.md](packages/zuraffa_purchase_platform/CHANGELOG.md#L47-L49)

## Verification Surface

The queue is verified at two levels: unit tests drive a raw broadcast `StreamController` directly against `StoreEventQueue`, and the store API tests drive the same behaviors through a scriptable `StoreClient` whose `emitOnStart` reproduces the StoreKit 2 delivery order. Note that the mutation audit in `mutation-test.xml` scopes the **domain package's `lib/src` only**, so the queue's guard branches are pinned by these unit tests rather than by a mutation score; the harness and gate mechanics are described in [Running Tests and Mutation Verification](8-running-tests-and-mutation-verification) and the doubles in [Test Doubles and Scriptable Seams](24-test-doubles-and-scriptable-seams).

| Behavior under test | Assertion | Test |
|---|---|---|
| Terminal event for the requested product | Resolves with `tx-1` | `store_event_queue_test.dart` |
| Other product's transaction | Times out empty | `store_event_queue_test.dart` |
| Event that arrived before the wait | Ignored; resolves on `tx-fresh` only | `store_event_queue_test.dart` |
| Explicit `fromSeq` watermark | Older event excluded, newer accepted | `store_event_queue_test.dart` |
| `restored` / `pending` transactions | Wait stays open, times out empty | `store_event_queue_test.dart` |
| Silent store | Empty result at `timeout` | `store_event_queue_test.dart` |
| Batched arrivals + quiet period | Collected in arrival order | `store_event_queue_test.dart` |
| Quiet period vs. hard ceiling | Ceiling wins when quiet never comes | `store_event_queue_test.dart` |
| StoreKit 2 in-flight delivery | Purchase resolves with `tx-sk2` | `in_app_purchase_store_api_test.dart` |
| Restored/pending at API level | Typed `timeout`, `recoverable: true` | `in_app_purchase_store_api_test.dart` |
| `startPurchase` / `restore` throws | Error propagated, no hang | `in_app_purchase_store_api_test.dart` |

Sources: [store_event_queue_test.dart](packages/zuraffa_purchase_platform/test/store_event_queue_test.dart#L29-L194), [in_app_purchase_store_api_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_store_api_test.dart#L112-L208), [mutation-test.xml](packages/zuraffa_purchase/mutation-test.xml#L1-L16)

## Where to Go Next

With the queue's mechanics established, the natural continuation is the flow that consumes it — how the terminal wait and the quiet window are presented as `StoreApi.purchase` and `StoreApi.restore`, and how timeouts surface as typed failures — in [Terminal Purchase Waiting and Quiet-Window Restore Flow](18-terminal-purchase-waiting-and-quiet-window-restore-flow). For the transport whose stream the queue subscribes to, including batch mapping and the product-detail cache, see [Store Client Transport and In-App Purchase Adapter](16-store-client-transport-and-in-app-purchase-adapter); for the store-specific knowledge handed to that transport, see [Platform Dialect Seams and ISO-8601 Period Resolution](19-platform-dialect-seams-and-iso-8601-period-resolution). The StoreKit 2 delivery order that motivated the arming fix is examined from the native side in [StoreKit Integration on iOS and macOS](20-storekit-integration-on-ios-and-macos), and the `timeout` failure's place in the taxonomy in [Typed Failure Taxonomy and Error Translation](14-typed-failure-taxonomy-and-error-translation).