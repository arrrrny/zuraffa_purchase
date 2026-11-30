Two operations complete the purchase lifecycle after a product has been queried and bought: **restore** recovers the purchases a user already owns (a new device, a reinstall, a "Restore Purchases" button), and **finish** acknowledges a transaction so the store stops replaying it. Both are first-class methods on the app-facing `PurchaseService`, and both are deliberately thin facades over the `PurchasePort` contract. This page walks a beginner through calling them, understanding what comes back, tuning their timing, and troubleshooting the common failure modes. The mechanics underneath — the quiet-window restore and the sequence-guarded queue — are introduced here at a usage level and examined in depth in [Terminal Purchase Waiting and Quiet-Window Restore Flow](18-terminal-purchase-waiting-and-quiet-window-restore-flow) and [Sequence-Guarded Event Queue and Race Prevention](17-sequence-guarded-event-queue-and-race-prevention).
Sources: [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L16-L35), [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L28-L35)

## The Two Operations at a Glance
The purchase port defines exactly four capabilities — products, purchase, restore, and finish — and the service mirrors them one-for-one. Restore answers with a **list** of `PurchaseOutcome` (the store may replay several transactions), while finish answers with nothing (`Future<void>`) because its only job is a side effect on the store. The critical behavioral guarantees are documented on the port itself: restore returns "the purchases the user already owns, as the store replays them," and finish is **idempotent** — a transaction the store does not know is a no-op, not an error. These guarantees are what let you call finish defensively without first checking whether the store still remembers the transaction.
Sources: [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L28-L35), [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L30-L34)

```mermaid
flowchart LR
    App["Your app"] -->|restore| Svc["PurchaseService"]
    App -->|finish txId| Svc
    Svc -->|restore| Port["PurchasePort"]
    Svc -->|finish txId| Port
    Port -->|restore| Adapter["StoreApiPurchasePort"]
    Port -->|finish txId| Adapter
    Adapter -->|restore| Api["StoreApi / InAppPurchaseStoreApi"]
    Adapter -->|complete txId| Api
    Api -->|restore applicationUserName| Client["StoreClient"]
    Api -->|complete txId| Client
    Client --> Store["StoreKit / Play Billing"]
```

## Restoring Purchases
Calling `service.restore()` asks the store to replay everything the current user already owns. The returned list contains one `PurchaseOutcome` per replayed transaction, each carrying a `status` of `PurchaseStatus.restored`, the `transactionId`, the `productId`, and — crucially — a `pendingFinish` flag that tells you whether the transaction still needs to be acknowledged. A restore that finds nothing returns an **empty list**, not an error: an empty restore is a legitimate answer for a user who owns nothing. Under the hood the restore does not resolve the instant the store goes quiet for a moment; it waits for a **quiet window** so that a slow restore is never mistaken for an empty one, with a hard timeout as a ceiling.
Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L84-L89), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L79-L93), [purchase_outcome.dart](packages/zuraffa_purchase/lib/src/purchase_outcome.dart#L22-L24)

```dart
final outcomes = await service.restore();

for (final outcome in outcomes) {
  // outcome.status == PurchaseStatus.restored
  await grantEntitlement(outcome.productId, outcome.expiresAt);

  // A restored transaction usually still needs finishing.
  if (outcome.pendingFinish) {
    await service.finish(outcome.transactionId);
  }
}
```

The restore flow always follows the same four steps, and the quiet-window settle is the one that surprises beginners most — the call appears to "hang" for a couple of seconds even when the store has already answered, because it is waiting to be sure no more transactions are coming.
Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L80-L93), [store_event_queue.dart](packages/zuraffa_purchase_platform/lib/src/store_event_queue.dart#L135-L173)

```mermaid
flowchart TD
    A["await service.restore()"] --> B["Arm the queue collector<br/>(quiet window + hard timeout)"]
    B --> C["client.restore(applicationUserName)"]
    C --> D{"Store replays transactions<br/>on the stream?"}
    D -->|yes| E["Collect each; restart quiet timer"]
    E --> D
    D -->|quiet for restoreQuietPeriod| F["Resolve with collected list"]
    D -->|hard restoreTimeout hits| F
    C -->|throws| G["Cancel the wait; rethrow"]
```

## Finishing Transactions
Finishing acknowledges a transaction on the store so it stops being replayed. You call `service.finish(transactionId)` with the id taken from any `PurchaseOutcome` whose `pendingFinish` is `true`. The single most important rule is that **finish is idempotent**: passing an id the store does not recognize is a silent no-op, so you never need to guard the call with a "does this exist?" check. This is enforced at the transport layer, where an unknown id, an already-acknowledged purchase, and a still-pending transaction are each treated as a safe early return rather than an error. Because a pending transaction cannot be completed, finish quietly skips it too — the store will reject a completion of something that has not been paid for yet.
Sources: [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L31-L35), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L149-L165)

| Situation at finish time | What happens | Why |
|---|---|---|
| Transaction id unknown to the store | No-op, resolves normally | Finish is idempotent by contract |
| Purchase already acknowledged | No-op, resolves normally | The store no longer waits for it |
| Purchase still `pending` | Skipped, resolves normally | A pending transaction cannot be completed |
| Purchase awaiting acknowledgement | `completePurchase` called, id forgotten | The normal, successful path |

The `pendingFinish` flag on `PurchaseOutcome` is the bridge between the two operations: it is `true` until the app finishes the transaction, and it is populated directly from the store's own `pendingCompletePurchase` / `needsFinish` state. This means the same finish discipline applies whether the outcome came from a fresh purchase or from a restore.
Sources: [purchase_outcome.dart](packages/zuraffa_purchase/lib/src/purchase_outcome.dart#L22-L24), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L237-L251)

## Tuning Restore and Finish Timing
The restore flow is governed by three timing knobs, all exposed when you build the platform store and all defaulted to sensible values. Beginners rarely need to touch them, but knowing they exist explains the "pause" a restore seems to have and gives you a lever when a store is unusually slow or unusually chatty.

| Option | Default | Meaning |
|---|---|---|
| `restoreQuietPeriod` | 2 seconds | How long the stream must stay silent before the restore settles |
| `restoreTimeout` | 1 minute | The hard ceiling on a restore, regardless of activity |
| `restoreAccountId` | `null` | The account id the store replays purchases for |

`restoreAccountId` matters when your app attributes purchases to a user account: the store expects the **same** account id at restore time that it was given at purchase time. Passing it (or leaving it `null` when you do not attribute purchases) keeps the replay scoped to the right user. These options are surfaced identically by the iOS/macOS and Android store builders, so the same tuning code works on every platform.
Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L34-L40), [ios_purchase_store.dart](packages/zuraffa_purchase_ios/lib/src/ios_purchase_store.dart#L16-L34), [android_purchase_store.dart](packages/zuraffa_purchase_android/lib/src/android_purchase_store.dart#L16-L34)

## Troubleshooting
Most confusion around restore and finish comes from a small set of recurring situations. The table below maps each symptom to its cause and the fix, all grounded in the documented behavior of the flow.

| Symptom | Likely cause | What to do |
|---|---|---|
| `restore()` returns an empty list, but the user owns a subscription | The store genuinely replayed nothing, or the account id does not match purchase time | Verify `restoreAccountId` matches the id used at purchase; confirm the store is reachable |
| `restore()` seems to hang for ~2 seconds | The quiet window is doing its job — it waits for the stream to go quiet | This is expected; lower `restoreQuietPeriod` only if you understand the risk of a premature empty result |
| A restored transaction keeps being replayed | It was never finished | Call `service.finish(outcome.transactionId)` when `outcome.pendingFinish` is `true` |
| `finish()` throws on an unknown id | It should not — finish is idempotent | If it throws, the failure is coming from below the client; check the store adapter's error mapping |
| A purchase outcome has `pendingFinish == false` | The store already acknowledged it | No finish call is needed; skip it |

Sources: [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L79-L96), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L149-L165), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L84-L93)

## Driving Restore and Finish in a Test
You do not need a device to exercise these paths. Two scriptable doubles ship as supported API: `RecordingStoreApi` at the store seam and `ScriptedPurchasePort` at the port seam. The recording store lets you script exactly which transactions a restore replays and records every id the port asked it to complete, so you can assert both the returned outcomes and the finish calls. The scripted port does the same at the domain level, recording finished ids in order and only counting successful finishes. This is the same seam the platform's own tests use to verify the quiet-window settle and the idempotent complete.
Sources: [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L91-L100), [scripted_purchase_port.dart](packages/zuraffa_purchase/lib/src/scripted_purchase_port.dart#L87-L94), [in_app_purchase_store_api_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_store_api_test.dart#L210-L257)

```dart
final store = RecordingStoreApi(
  restoredTransactions: [
    StoreTransaction(
      transactionId: 'tx-1',
      productId: 'pro.monthly',
      status: StoreTransactionStatus.restored,
      purchasedAt: 1700000000000,
      needsFinish: true,
    ),
  ],
);

final port = StoreApiPurchasePort(store: store);
final outcomes = await port.restore();
await port.finish(outcomes.single.transactionId);

expect(store.completedTransactionIds, ['tx-1']);
```

## Where to Go Next
Now that you can restore and finish, the natural next step depends on what you want to understand more deeply. If the two-second "pause" and the empty-restore guarantee still feel like magic, read [Terminal Purchase Waiting and Quiet-Window Restore Flow](18-terminal-purchase-waiting-and-quiet-window-restore-flow) for the full mechanics, and [Sequence-Guarded Event Queue and Race Prevention](17-sequence-guarded-event-queue-and-race-prevention) for how the queue keeps a restored transaction from being mistaken for a fresh purchase. To see how restored outcomes become subscription entitlements with an expiry, follow [Subscription Entitlement Mapping and Billing Periods](15-subscription-entitlement-mapping-and-billing-periods) and [Integrating with Zuraffa Subscriptions](3-integrating-with-zuraffa-subscriptions). If you want to confirm the whole family is wired correctly before relying on restore, revisit [Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration).