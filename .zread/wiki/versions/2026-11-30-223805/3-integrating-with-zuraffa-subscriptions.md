Your app already sells subscriptions through the platform store (StoreKit or Play Billing), and now you want a second capability: deciding **what the user is entitled to** based on those real purchases. That is the job of `zuraffa_subscriptions` — but it refuses to know anything about StoreKit, Play Billing, or receipts. This page shows you the one class that bridges the two worlds: `PurchaseSubscriptionStore`. By the end, you will have a `SubscriptionService` running on real store transactions, with every purchase-domain detail translated at a single, well-defined boundary.

Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L10-L25), [README.md](packages/zuraffa_purchase/README.md#L73-L83)

## How the Two Packages Fit Together

The relationship between the two packages is deliberately **one-way**. `zuraffa_purchase` depends on `zuraffa_subscriptions` for the `SubscriptionStorePort` contract, and `zuraffa_subscriptions` depends on no purchase package at all. This keeps the whole family a directed acyclic graph: the subscription layer can be tested, reused, and published without ever dragging a store adapter along. The dependency is declared once, in the app-facing package's manifest, with a comment that states the rule explicitly.

Sources: [pubspec.yaml](packages/zuraffa_purchase/pubspec.yaml#L12-L19), [README.md](README.md#L33-L37)

The diagram below shows the full integration path. Read it bottom-up: a platform adapter (macOS, iOS, or Android) registers a `StoreApi` on the `get_it` locator; `registerPurchaseDependencies` wires a `PurchasePort` over that store; and `PurchaseSubscriptionStore` adapts that port into the `SubscriptionStorePort` that `SubscriptionService` consumes. Your app code only ever touches the top two layers.

```mermaid
graph TD
    A["Your app"] --> B["SubscriptionService<br/>(zuraffa_subscriptions)"]
    B --> C["PurchaseSubscriptionStore<br/>implements SubscriptionStorePort"]
    C --> D["PurchasePort<br/>(purchase domain)"]
    D --> E["StoreApiPurchasePort<br/>(lazy store resolution)"]
    E --> F["StoreApi<br/>(registered by platform adapter)"]
    F --> G["StoreKit / Play Billing"]

    style C fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
```

The green node is the entire subject of this page. Everything below it is covered by [Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration) and the platform-adapter chapters; everything above it belongs to the `zuraffa_subscriptions` package itself.

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L3-L24), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L53-L82)

## The Bridge Class at a Glance

`PurchaseSubscriptionStore` is a single class with four constructor parameters, all but one optional. You will normally construct it with nothing but the purchase port — the DI registration in the next section does exactly that — but the optional parameters exist for stores that do not report expiry dates themselves.

| Parameter | Default | Purpose |
|-----------|---------|---------|
| `port` (required) | — | The `PurchasePort` all store transactions come from |
| `billingPeriod` | 31 days | Fallback billing-cycle length used to derive an expiry |
| `billingPeriods` | `{}` | Per-product-id billing-cycle overrides (e.g. a yearly plan) |
| `now` | system clock | Injectable clock (epoch ms) used when the store reports no purchase date |

Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L25-L52)

One naming detail matters before you write any code: the purchase package deliberately calls its catalog type `CatalogProduct`, **not** `Product`, because `zuraffa_subscriptions` exports a `Product` entity of its own and both packages land in the same import graph in your app. The bridge class converts one into the other, so you never mix them up.

Sources: [catalog_product.dart](packages/zuraffa_purchase/lib/src/catalog_product.dart#L1-L6)

## Wiring It Up: Step by Step

Integration happens in your app's composition root (typically `main()`), and it is three registrations plus one construction. The flow is:

```mermaid
flowchart LR
    S1["1. Register platform<br/>adapter store"] --> S2["2. registerPurchaseDependencies<br/>(wires port, service,<br/>subscription store)"]
    S2 --> S3["3. Resolve<br/>PurchaseSubscriptionStore"]
    S3 --> S4["4. Construct<br/>SubscriptionService(store: ...)"]

    style S2 fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
```

**Step 1 — register the platform adapter.** Call the register function of the adapter matching your target platform: `registerMacosPurchaseDependencies`, `registerIosPurchaseDependencies`, or `registerAndroidPurchaseDependencies`. This puts a live `StoreApi` on the locator. **Step 2 — call `registerPurchaseDependencies(getIt)`.** This single call registers the `PurchasePort` (lazily, over whatever `StoreApi` is present), the `PurchaseService`, and — the reason you are here — the `PurchaseSubscriptionStore` as a lazy singleton. **Step 3 and 4 — resolve the store and hand it to `SubscriptionService`.** The package's own barrel documentation shows the canonical three lines.

```dart
import 'package:zuraffa/zuraffa.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart';
import 'package:zuraffa_purchase_macos/zuraffa_purchase_macos.dart';

void main() {
  registerMacosPurchaseDependencies(getIt);
  registerPurchaseDependencies(getIt);

  final subs = SubscriptionService(
    store: getIt<PurchaseSubscriptionStore>(),
  );
  // runApp(MyApp());
}
```

Because the port resolves the store **lazily** — at first use, not at registration — the order of steps 1 and 2 does not actually matter; whichever `StoreApi` is registered when a call happens is the one the subscription store speaks to. If no adapter was registered at all, every call fails fast with the typed `PurchaseNotWired` error instead of hanging silently, so a mis-wired app surfaces at the first purchase rather than in production.

Sources: [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L39-L82), [register.dart](packages/zuraffa_purchase_macos/lib/src/register.dart#L6-L32), [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L13-L24), [purchase_not_wired.dart](packages/zuraffa_purchase/lib/src/purchase_not_wired.dart#L1-L13)

## How Data Is Translated at the Boundary

The bridge implements all four `SubscriptionStorePort` methods by delegating to the purchase port and reshaping the results. The table below is the complete contract — there is no hidden fifth path.

| `SubscriptionStorePort` method | Delegates to | Returns |
|-------------------------------|--------------|---------|
| `fetchProducts(productIds)` | `port.products(productIds)` | `List<Product>` with an ISO-8601 `period` label |
| `purchase(request)` | `port.purchase(PurchaseIntent(...))` | A single `StorePurchase` |
| `restore()` | `port.restore()` | `List<StorePurchase>` |
| `finishPurchase(transactionId)` | `port.finish(transactionId)` | Nothing (void) |

Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L54-L93)

Three field-level mappings are worth knowing as a beginner. First, a subscription `PurchaseRequest` carries `appAccountUserId` and `oldPurchaseId` (for plan changes); these travel verbatim into the `PurchaseIntent`'s `appAccountId` and `oldPurchaseId`, so store-side fraud attribution and upgrade/downgrade replacement keep working across the boundary. Second, purchase statuses map one-to-one — `purchased`, `restored`, `pending`, `cancelled`, and `failed` all keep their names — so a consumer that branches on `PurchaseState` sees exactly the taxonomy the purchase domain defines. Third, the `period` label is derived as an ISO-8601 duration (`P1M`, `P1Y`) from the product's own period when the store reports one, falling back to the configured billing period otherwise.

Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L71-L83), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L119-L129), [purchase_status.dart](packages/zuraffa_purchase/lib/src/purchase_status.dart#L1-L21)

| Purchase status | Subscription state |
|-----------------|--------------------|
| `PurchaseStatus.purchased` | `PurchaseState.purchased` |
| `PurchaseStatus.restored` | `PurchaseState.restored` |
| `PurchaseStatus.pending` | `PurchaseState.pending` |
| `PurchaseStatus.cancelled` | `PurchaseState.cancelled` |
| `PurchaseStatus.failed` | `PurchaseState.failed` |

Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L149-L155)

## Error Translation: One Vocabulary, One Boundary

The subscription port contract speaks `SubscriptionException`; the purchase domain speaks `PurchaseException`. The two meet **only** inside the bridge's private `_translate` helper: a `PurchaseException` is caught and restated as a `SubscriptionException` carrying the same `code` and message, while any other error is treated as a bug elsewhere and propagates unchanged. This means your app can catch one exception type — `SubscriptionException` — and still branch on the familiar codes.

The set of codes that travel verbatim is pinned in a small internal constant, and only four codes are in it:

| Code | Travels verbatim? | Notes |
|------|-------------------|-------|
| `cancelled` | yes | User dismissed the purchase sheet |
| `product_unavailable` | yes | Store does not offer the product |
| `store_unavailable` | yes | Store cannot be reached at all |
| `pending` | yes | Purchase is deferred (parental approval, payment retry) |
| anything else | no | Downgraded to `store_unavailable` — an unknown failure is never a success |

Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L95-L117), [port_code_vocabulary.dart](packages/zuraffa_purchase/lib/src/port_code_vocabulary.dart#L1-L20)

This fallback is safe rather than silent because a **guard test** continuously compares the bridge's vocabulary against the installed `zuraffa_subscriptions` package — both against the codes its exception factories produce and against the codes declared in its source. If a future dependency bump adds a new code, the test fails instead of the code quietly disappearing into the `store_unavailable` fallback.

Sources: [purchase_subscription_store_test.dart](packages/zuraffa_purchase/test/purchase_subscription_store_test.dart#L8-L26)

## Billing Periods and Expiry: The One Decision You May Need to Make

A `StorePurchase` needs an `expiresAt`, and the bridge derives it in priority order: the store's own reported expiry wins; otherwise `purchasedAt + billingPeriod` is used. A **pending** purchase never gets an expiry — it has not happened yet — so its `expiresAt` is always null. The subtlety is that the platform adapters *do* report expiry themselves (from the billing period the store reports for the product), so in a normal integration you configure nothing. The fallback exists for stores that do not date their purchases, and because one global period cannot be right for more than one plan, a yearly plan should be named per-product rather than expiring after a month:

```dart
final store = PurchaseSubscriptionStore(
  port: getIt<PurchasePort>(),
  billingPeriod: const Duration(days: 31),        // monthly default
  billingPeriods: {
    'pro.yearly': const Duration(days: 365),      // per-plan override
  },
);
```

The `now` parameter is the injectable clock (epoch milliseconds), used as the fallback timestamp when the store reports no purchase date — valuable in tests, where you want deterministic expiries. For the full rules of entitlement mapping and billing-period resolution, continue to [Subscription Entitlement Mapping and Billing Periods](15-subscription-entitlement-mapping-and-billing-periods).

Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L29-L52), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L131-L147)

## Integration Checklist and Common Pitfalls

| Pitfall | Symptom | Fix |
|---------|---------|-----|
| Using `Product` instead of `CatalogProduct` | Name collision with `zuraffa_subscriptions` | Import `zuraffa_purchase` types only through the bridge; never construct subscription `Product`s by hand |
| Expecting `PurchaseException` from subscription calls | `catch` clause never fires | Catch `SubscriptionException`; the bridge translates at the boundary |
| Configuring `billingPeriods` unnecessarily | Wrong expiry for unlisted plans | Leave defaults alone when your adapter reports expiry (all first-party adapters do) |
| Assuming registration order matters | Fear of "registering too late" | The port resolves the store lazily; either order works |
| No adapter registered | `PurchaseNotWired` at first call | Call `register*PurchaseDependencies` before any purchase operation |

Sources: [catalog_product.dart](packages/zuraffa_purchase/lib/src/catalog_product.dart#L1-L6), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L95-L109), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L44-L49)

## Next Steps

You now have the bridge wired. The natural progression from here is:

1. **[Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration)** — understand exactly what `registerPurchaseDependencies` registers and why lazy resolution protects you.
2. **[Querying Products and Launching Purchases](5-querying-products-and-launching-purchases)** — drive the purchase port directly when you need the purchase-domain view instead of the subscription view.
3. **[Restoring and Finishing Transactions](6-restoring-and-finishing-transactions)** — complete the transaction lifecycle the subscription store delegates to.
4. **[Subscription Entitlement Mapping and Billing Periods](15-subscription-entitlement-mapping-and-billing-periods)** — go deeper on how `expiresAt` and entitlements are resolved from real store data.
5. **[Typed Failure Taxonomy and Error Translation](14-typed-failure-taxonomy-and-error-translation)** — the full catalogue of `PurchaseException` codes the bridge draws from.