A plan change is the purchase of a second subscription that must **not** produce a second entitlement. This page documents how the federated packages express that constraint: plan change is modeled as a nullable identifier on an otherwise ordinary purchase, proration is delegated wholesale to Play Billing rather than computed in Dart, and the App Store path refuses the operation outright rather than degrading into a double purchase. The central architectural claim is that the invariant *"never buy the target plan as a second purchase"* is enforced at **three independent guard points**, so no single missing seam can violate it.

## A Field, Not an Operation

The design decision that governs everything else on this page is that there is no `changePlan()` method anywhere in the codebase. A plan change is a `PurchaseIntent` whose `oldPurchaseId` is non-null; a plain purchase is the same intent with the field left null. The field is documented as *"The transaction id of the purchase being replaced — an upgrade or a downgrade. Null for a plain purchase"*, and it travels verbatim from the app-facing intent through the domain port into the platform-facing request without ever being reinterpreted or wrapped in a distinct type.

This has a direct consequence for the composition of the system: every layer that already handles a plain purchase handles a plan change for free, because the two are the same code path with one nullable input. The `StoreApiPurchasePort` maps `intent.oldPurchaseId` straight into `StorePurchaseRequest.oldPurchaseId`, and the `PurchaseSubscriptionStore` adapter performs the only renaming in the whole chain — `request.oldPurchaseId` from the subscription domain into `PurchaseIntent.oldPurchaseId`. The absence of a dedicated operation is what makes the refusal guarantees enforceable at the transport layer rather than dependent on the caller remembering to call the right method.

Sources: [purchase_intent.dart](packages/zuraffa_purchase/lib/src/purchase_intent.dart#L1-L19), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L100-L121), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L56-L82), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L71-L83)

## Platform Dialect Asymmetry

Because the purchase parameter is a federated type — `GooglePlayPurchaseParam` on Android, `PurchaseParam` on iOS — the shared core cannot construct it. The core therefore declares a `StorePurchaseParamBuilder` seam and each platform adapter supplies its own implementation, exactly as it does for the period resolver and the error factory. The builder receives the request, the resolved product, and the **plugin's own `PurchaseDetails` for the transaction being replaced**, which is the only shape in which a native store will accept a replacement.

The three adapters do not agree on capability, and the disagreement is deliberate rather than accidental:

| Platform | Builder | Behavior on `oldPurchase != null` | Proration control |
|---|---|---|---|
| Android | `playPurchaseParam` | Builds `GooglePlayPurchaseParam` with `ChangeSubscriptionParam` | Hardcoded `ReplacementMode.withTimeProration` |
| iOS | `storekitPurchaseParam` | Throws `plan_change_unsupported` | None — no in-app path |
| macOS | `storekitPurchaseParam` | Throws `plan_change_unsupported` | None — no in-app path |

The StoreKit builders carry the rationale in their own doc comment: *"The App Store has no product-change path in `in_app_purchase_storekit`: a plan change is made in the App Store itself and reaches the app through the transaction stream."* This is why the asymmetry is not a gap to be filled — a StoreKit plan change is a user action taken outside the app, and the app's correct behavior is to observe the resulting transaction, not to attempt one.

Sources: [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L16-L32), [play_dialect.dart](packages/zuraffa_purchase_android/lib/src/play_dialect.dart#L30-L60), [storekit_dialect.dart](packages/zuraffa_purchase_ios/lib/src/storekit_dialect.dart#L27-L48), [storekit_dialect.dart](packages/zuraffa_purchase_macos/lib/src/storekit_dialect.dart#L27-L48)

## The Refusal Invariant at Three Guard Points

The invariant that a plan change must never become a second purchase is not left to any single component. It is asserted at three layers, each of which fails closed, so removing or misconfiguring any one of them still cannot produce a double charge.

```mermaid
flowchart TD
    A["PurchaseIntent<br/>oldPurchaseId = tx-old"] --> B["StoreApiPurchasePort<br/>maps field verbatim"]
    B --> C["InAppPurchaseStoreApi.purchase<br/>arms terminal waiter"]
    C --> D["InAppPurchaseStoreClient._purchaseParam"]
    D --> E{"purchaseParamBuilder<br/>supplied?"}
    E -- "no" --> F["plan_change_unsupported<br/>GUARD 1: core"]
    E -- "yes" --> G{"_oldPurchase resolves<br/>in _byTransactionId?"}
    G -- "no" --> H["plan_change_unknown<br/>GUARD 2: core"]
    G -- "yes" --> I["adapter builder invoked"]
    I --> J{"platform"}
    J -- "StoreKit" --> K["plan_change_unsupported<br/>GUARD 3: adapter"]
    J -- "Play Billing" --> L["ChangeSubscriptionParam<br/>withTimeProration"]
    F --> Z["no purchase param built<br/>store never charged"]
    H --> Z
    K --> Z
    L --> M["single replacement transaction"]
```

The first guard fires when the core was constructed without a builder and a replacement was requested anyway: *"the store was not given a plan-change builder"*. The second fires when the builder exists but the named transaction was never observed by the client: *"the store did not report the transaction …"*. The third is the adapter-level refusal inside `storekitPurchaseParam`. Critically, all three abort **before** `purchases.buyNonConsumable` is reached, which the tests assert directly by checking that the platform recorded no purchase parameters at all.

Note also the interaction with the terminal-waiter ordering: `InAppPurchaseStoreApi.purchase` arms `waitForTerminal` *before* calling `startPurchase`, and wraps the call in a `try/catch` that cancels the pending waiter and rethrows. A guard-point exception therefore propagates synchronously to the caller instead of hanging until `purchaseTimeout` expires — the refusal is immediate, not a two-minute stall.

Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L167-L212), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L49-L77), [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L506-L556)

## Proration Is Delegated, Never Computed

The most important clarification for an advanced reader: **this library performs no proration arithmetic whatsoever.** A repository-wide search for proration yields exactly one construct — the enum value `ReplacementMode.withTimeProration` passed into `ChangeSubscriptionParam`. There is no credit calculation, no remaining-period proration, no price differential, and no configuration surface through which an app could select a different mode. `createAndroidPurchaseStore` exposes timeouts and a restore account id, but no proration parameter.

Proration is therefore a **policy decision the package makes on the app's behalf**, and the policy is Play Billing's time-based proration: the user is charged the prorated difference for the remainder of the current cycle and the new plan takes effect immediately. Any app that needs a different mode — `immediateWithoutTimeProration`, `deferred`, or Play's `immediateChargeProratedPrice` — cannot express that through this package as currently written and would need to supply its own `StoreClient` implementation rather than its own builder.

The Android builder also enforces a type precondition before it can prorate at all: if the replaced transaction is not a `GooglePlayPurchaseDetails`, it refuses with *"the purchase being replaced was not reported as a Play Billing purchase"*. This matters in a federated app where a single `InAppPurchase` plugin instance could theoretically surface differently-typed details, and it is verified by a dedicated test that passes a bare `PurchaseDetails`.

Sources: [play_dialect.dart](packages/zuraffa_purchase_android/lib/src/play_dialect.dart#L30-L60), [android_purchase_store.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_store.dart#L16-L34), [play_dialect_test.dart](packages/zuraffa_purchase_android/test/play_dialect_test.dart#L167-L195)

## The Proration Expiry Gap

Because proration is delegated, the transaction that comes back is a genuine Play Billing replacement — but the expiry the package derives for it is **not** proration-aware. `_expiresAt` computes `purchasedAt + period` using the period remembered for the *product*, where the period comes from the first infinitely-recurring pricing phase of the offer. The consequence is precise and worth stating plainly: after a mid-cycle upgrade, the derived `expiresAt` is one full period from the upgrade date, not the original cycle boundary that Play Billing actually prorated against.

Two conditions must both hold for an expiry to be derived at all — the status must be `purchased` or `restored`, and the client must have seen the product so that a period label was cached. The second condition is satisfied on the normal path because `StoreApiPurchasePort.purchase` queries the catalog before purchasing and the client caches the resolved `ProductDetails`. Where no period is known, `expiresAt` is null and the downstream `PurchaseSubscriptionStore` falls back to `purchasedAt + billingPeriod`, which has the same drift.

For an advanced integrator the practical guidance is to treat `expiresAt` as an approximation for prorated plan changes and to prefer the store's own authoritative expiry — or a server-side receipt validation — when the exact renewal boundary matters for entitlement gating. This is a documented consequence of the delegation choice, not a defect in the replacement itself.

Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L224-L268), [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L40-L58), [play_dialect.dart](packages/zuraffa_purchase_android/lib/src/play_dialect.dart#L22-L28), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L131-L147)

## The Old Transaction Must Already Be Known

A plan change can only be expressed for a transaction the client has actually observed, because the native replacement API requires the plugin's own `PurchaseDetails` object — not merely an id string. The client keeps a `_byTransactionId` map populated as transactions flow through the stream and as products are resolved, and `_oldPurchase` performs a hard lookup against it, raising `plan_change_unknown` on a miss.

This creates an ordering dependency that is easy to miss when wiring an app: **the unfinished-purchase replay must run before a plan change is attempted**, because that replay is what populates the map for a subscription purchased in an earlier session. The store replays unfinished transactions at launch, which is why the platform adapters register the store eagerly — a replayed transaction is only delivered to a listener that was already subscribed. Note that `plan_change_unknown` is marked `recoverable: true` while `plan_change_unsupported` is `recoverable: false`, which encodes the intended caller behavior: an unknown old transaction is a timing problem worth retrying after a restore, whereas an unsupported store will never succeed.

Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L47-L66), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L198-L212), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L102-L122), [register.dart](packages/zuraffa_purchase_ios/lib/src/register.dart#L6-L32)

## Failure Taxonomy and the Vocabulary Cliff

The two plan-change failures are typed `PurchaseException` factories with stable codes and explicit recoverability. The taxonomy is precise about *why* each exists — the unsupported case is documented as raised *"instead of buying the target plan as a new purchase: a second purchase leaves the user with both entitlements and charges them twice."*

| Code | Recoverable | Raised when | Correct caller response |
|---|---|---|---|
| `plan_change_unsupported` | `false` | No builder, StoreKit adapter, or non-Play old purchase | Do not retry; surface a manual-change path |
| `plan_change_unknown` | `true` | Old transaction id not in the client's map | Restore, then retry |

There is, however, a **vocabulary cliff** at the subscription boundary that an advanced integrator must know about. `PurchaseSubscriptionStore._translate` restates purchase failures as `SubscriptionException` and passes the code through only if it appears in `portCodeVocabulary` — which contains exactly `cancelled`, `product_unavailable`, `store_unavailable`, and `pending`. Neither plan-change code is in that set, because the set is a mirror of `zuraffa_subscriptions`' own factory vocabulary and is guarded by a test that compares it against the port's factories and source. The result is that an app consuming purchases through `SubscriptionService` sees a plan-change refusal as **`store_unavailable`**, with the original message preserved but the code and the `recoverable` flag lost.

This is by design — the vocabulary is owned by a package that has no concept of plan change — but it means code-based branching on plan-change failures is only available to apps that talk to `PurchasePort` or `StoreApi` directly. Apps on the subscription facade must branch on the message or, preferably, avoid triggering the failure at all by checking platform capability before offering an upgrade.

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L102-L122), [port_code_vocabulary.dart](packages/zuraffa_purchase/lib/src/port_code_vocabulary.dart#L15-L20), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L95-L117), [purchase_subscription_store_test.dart](packages/zuraffa_purchase/test/purchase_subscription_store_test.dart#L8-L26)

## Sequence of an Android Upgrade

The end-to-end ordering below is the composition of the guard points, the waiter arming, and the proration delegation. It is the sequence an integrator should have in mind when diagnosing a plan change that either hangs or double-charges.

```mermaid
sequenceDiagram
    participant App
    participant Sub as PurchaseSubscriptionStore
    participant Port as StoreApiPurchasePort
    participant Api as InAppPurchaseStoreApi
    participant Client as InAppPurchaseStoreClient
    participant Play as Play Billing

    App->>Sub: purchase(oldPurchaseId: tx-old)
    Sub->>Port: PurchaseIntent(oldPurchaseId)
    Port->>Api: queryProducts (caches period)
    Port->>Api: purchase(StorePurchaseRequest)
    Api->>Api: arm waitForTerminal BEFORE start
    Api->>Client: startPurchase
    Client->>Client: _oldPurchase(tx-old) from map
    Note over Client: miss → plan_change_unknown
    Client->>Play: buyNonConsumable(ChangeSubscriptionParam, withTimeProration)
    Play-->>Client: replacement transaction on stream
    Client-->>Api: queued event
    Api-->>Port: terminal StoreTransaction
    Port-->>Sub: PurchaseOutcome
    Sub-->>App: StorePurchase (code may degrade)
```

## Verifying Plan-Change Behavior

Coverage for this area is spread across four test files, each asserting a distinct layer of the invariant. The pattern to follow when extending it is that every new guard must be proven to leave the platform's recorded purchase parameters empty — that assertion is what distinguishes "refused" from "attempted and failed".

| Test file | What it proves |
|---|---|
| `play_dialect_test.dart` | Plain param, `ChangeSubscriptionParam` with `oldPurchaseDetails.purchaseID`, and refusal for a non-Play old purchase |
| `in_app_purchase_client_test.dart` | Builder receives the old details; refusal with no builder; `plan_change_unknown` for an unreported transaction |
| `storekit_dialect_test.dart` (iOS + macOS) | `plan_change_unsupported` on any replacement request |
| `scripted_purchase_port_test.dart` | The `oldPurchaseId → oldPurchaseId` mapping is observable through the public double |

Sources: [play_dialect_test.dart](packages/zuraffa_purchase_android/test/play_dialect_test.dart#L133-L196), [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L472-L556), [scripted_purchase_port_test.dart](packages/zuraffa_purchase/test/scripted_purchase_port_test.dart#L56-L63)

## Where to Go Next

Having established how plan changes are expressed and refused, the natural continuations are the pages that own the surrounding machinery. [Platform Dialect Seams and ISO-8601 Period Resolution](19-platform-dialect-seams-and-iso-8601-period-resolution) covers the sibling seams — `StorePeriodResolver` and `StoreErrorFactory` — that the plan-change builder sits beside, and is the right next read for the expiry approximation described above. [Quiet-Window Restore Flow](18-terminal-purchase-waiting-and-quiet-window-restore-flow) details the replay that must precede a plan change, since `plan_change_unknown` is fundamentally a restore-ordering failure. [Native Error Mapping and Platform Exceptions](23-native-error-mapping-and-platform-exceptions) covers how the surrounding native taxonomy decides recoverability. Finally, [Subscription Entitlement Mapping and Billing Periods](15-subscription-entitlement-mapping-and-billing-periods) is the correct place to resolve the proration expiry question authoritatively, since it owns how entitlements are derived downstream.