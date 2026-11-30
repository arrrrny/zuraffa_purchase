Every in-app purchase flow begins with two questions: *what can the store sell me right now?* and *can I buy it?* This page walks a beginner through the first two calls you will make against `zuraffa_purchase` — `PurchaseService.products(...)` to fetch the catalog, and `PurchaseService.purchase(...)` to launch a purchase — and shows how the service maps the platform store's native dialect onto a small, typed, platform-neutral result you can branch on with confidence. The scope here is deliberately narrow: querying and buying. Restoring and finishing are covered in [Restoring and Finishing Transactions](6-restoring-and-finishing-transactions), and the wiring that puts a store behind the service is covered in [Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration).

## The Two Calls You Will Make First
`PurchaseService` is a thin facade: it holds a `PurchasePort` and forwards each call to it, adding no logic of its own. That means the behavior you read on the service is exactly the behavior the port guarantees, and the port in turn is a platform-neutral contract that every store adapter implements. You will spend most of your time on just two of its methods — `products(...)` to resolve the catalog, and `purchase(...)` to launch a buy.

Sources: [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L16-L35), [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L5-L36)

The diagram below shows the happy path for a single product: you resolve the service from the locator, query the product, build an intent from the resolved product's id, and launch the purchase. Each arrow is a real method hop you can find in the source — the service forwards to the port, and the port (via `StoreApiPurchasePort`) translates the store's answer into domain types.

```mermaid
sequenceDiagram
    participant App
    participant Svc as PurchaseService
    participant Port as PurchasePort
    participant Adapter as StoreApiPurchasePort
    participant Store as StoreApi

    App->>Svc: products(['pro.monthly'])
    Svc->>Port: products(ids)
    Port->>Adapter: (impl) products(ids)
    Adapter->>Store: isAvailable() + queryProducts(ids)
    Store-->>Adapter: List<StoreProduct>
    Adapter-->>App: List<CatalogProduct>

    App->>Svc: purchase(PurchaseIntent(productId))
    Svc->>Port: purchase(intent)
    Port->>Adapter: (impl) purchase(intent)
    Adapter->>Store: purchase(StorePurchaseRequest)
    Store-->>Adapter: StoreTransaction
    Adapter-->>App: PurchaseOutcome
```

Sources: [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L22-L28), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L36-L82)

## Step 1: Query the Catalog
To show a product to the user, first ask the store what it actually offers. Call `products(...)` with the list of store product ids you care about; the store answers with only the ids it recognizes. **An id the store does not offer is simply absent from the result — it is not an error.** This is a deliberate design choice: you can request a full catalog of ids and render whatever comes back, without pre-validating each id.

Sources: [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L13-L18), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L36-L54)

```dart
final service = getIt<PurchaseService>();

final products = await service.products(['pro.monthly', 'pro.yearly']);

for (final product in products) {
  debugPrint('${product.title} — ${product.priceMicros} ${product.currency}');
}
```

Each returned item is a `CatalogProduct` — the package's own catalog type, deliberately not named `Product` so it never collides with the `Product` entity that `zuraffa_subscriptions` exports into the same import graph. The fields you will read are summarized below.

Sources: [catalog_product.dart](packages/zuraffa_purchase/lib/src/catalog_product.dart#L1-L41)

| Field | Type | Meaning |
|---|---|---|
| `id` | `String` | The store's product id — the same id you query and purchase with |
| `title` | `String` | The store's display title |
| `description` | `String` | The store's display description |
| `priceMicros` | `int` | Price in micro-units of `currency` (`9.99` USD → `9900000`) |
| `currency` | `String` | ISO currency code, e.g. `USD` |
| `period` | `String?` | ISO-8601 billing period for subscriptions (`P1M`, `P3M`, `P1Y`); `null` for one-off products |

Sources: [catalog_product.dart](packages/zuraffa_purchase/lib/src/catalog_product.dart#L6-L41)

A note on price that saves beginners real confusion: `priceMicros` is an integer of *micro-units*, and the adapter normalizes the store's raw price at the adapter boundary — the store's locale-formatted price string is never parsed in the domain. The billing period is an ISO-8601 duration, so a monthly plan is `P1M` and a yearly plan is `P1Y`.

Sources: [catalog_product.dart](packages/zuraffa_purchase/lib/src/catalog_product.dart#L17-L32)

Before querying, the adapter checks that the store is reachable at all. If `isAvailable()` returns `false`, the call fails with a typed `PurchaseException` carrying the `store_unavailable` code rather than returning an empty list — so an unreachable store is distinguishable from a store that simply has no matching products.

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L37-L42), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L50-L59)

## Step 2: Build a PurchaseIntent
A purchase is described by a `PurchaseIntent`. The only required field is `productId`; the other two are optional and cover attribution and plan changes. Build the intent from the `id` of a `CatalogProduct` you already resolved, which guarantees you are buying something the store actually offers.

Sources: [purchase_intent.dart](packages/zuraffa_purchase/lib/src/purchase_intent.dart#L1-L19)

| Field | Type | Required | Meaning |
|---|---|---|---|
| `productId` | `String` | yes | The store product id to buy |
| `appAccountId` | `String?` | no | The app account the purchase is attributed to, for store-side fraud checks and receipt attribution; `null` for an anonymous purchase |
| `oldPurchaseId` | `String?` | no | The transaction id of the purchase being replaced (an upgrade or downgrade); `null` for a plain purchase |

Sources: [purchase_intent.dart](packages/zuraffa_purchase/lib/src/purchase_intent.dart#L2-L18)

```dart
final intent = PurchaseIntent(
  productId: product.id,
  appAccountId: currentUserId, // optional
);
```

If you set `oldPurchaseId`, you are asking the store to *replace* an existing subscription rather than buy a second, separate one — the store either replaces the subscription or refuses the purchase, so the user is never charged twice for overlapping entitlements. Plan changes are covered in depth in [Subscription Plan Changes and Proration Handling](22-subscription-plan-changes-and-proration-handling).

Sources: [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L100-L121)

## Step 3: Launch the Purchase
Call `purchase(intent)` and await a `PurchaseOutcome`. Under the hood the port does three things in order: it queries the catalog once for the intent's product (so the purchase path never queries the product twice), it rejects the purchase if the product is not offered, and it hands the request to the store and maps the store's answer onto the domain. The flowchart below traces that exact path.

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L56-L82)

```mermaid
flowchart TD
    A[service.purchase intent] --> B[require store]
    B --> C[products: intent.productId]
    C --> D{catalog empty?}
    D -- yes --> E[throw product_unavailable]
    D -- no --> F[store.purchase request]
    F --> G{store status}
    G -- cancelled --> H[throw cancelled]
    G -- failed --> I[throw store_error]
    G -- purchased/pending/restored --> J[map to PurchaseOutcome]
    J --> K[return outcome]
```

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L56-L82)

```dart
final outcome = await service.purchase(
  PurchaseIntent(productId: 'pro.monthly'),
);

debugPrint('status: ${outcome.status}, finish: ${outcome.pendingFinish}');
```

The store reports its own status vocabulary; the port maps each native status onto a single platform-neutral `PurchaseStatus`, so your branching code never speaks in StoreKit or Play Billing terms. Note that a **cancelled** purchase and a **deferred** purchase are handled differently: a cancelled purchase raises a typed `cancelled` failure, while a deferred purchase resolves normally with an outcome in the `pending` status — because a deferred purchase may still complete later.

Sources: [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L73-L81), [purchase_status.dart](packages/zuraffa_purchase/lib/src/purchase_status.dart#L1-L21)

| `PurchaseStatus` | Meaning | Is it a failure? |
|---|---|---|
| `purchased` | The store completed the purchase | no |
| `restored` | The store replayed a purchase the user already owned | no |
| `pending` | The store deferred the purchase (parental approval, payment retry) | no — may complete later |
| `cancelled` | The user dismissed the purchase sheet | surfaced as a `cancelled` exception |
| `failed` | The purchase failed | surfaced as a `store_error` exception |

Sources: [purchase_status.dart](packages/zuraffa_purchase/lib/src/purchase_status.dart#L5-L21), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L73-L80)

## Reading the Outcome
The `PurchaseOutcome` is the receipt of a successful (or deferred) purchase. The two fields you will branch on most are `status` and `pendingFinish`. When `pendingFinish` is `true`, the transaction still has to be acknowledged on the store side — you finish it later, which is covered in [Restoring and Finishing Transactions](6-restoring-and-finishing-transactions).

Sources: [purchase_outcome.dart](packages/zuraffa_purchase/lib/src/purchase_outcome.dart#L3-L37)

| Field | Type | Meaning |
|---|---|---|
| `transactionId` | `String` | The store's transaction identifier (never empty) |
| `productId` | `String` | The store product id that was purchased |
| `status` | `PurchaseStatus` | The outcome of the attempt |
| `purchasedAt` | `int` | When the store says the purchase happened, epoch milliseconds |
| `expiresAt` | `int?` | When the purchase expires, epoch ms; `null` for one-off or pending purchases |
| `pendingFinish` | `bool` | `true` until the app acknowledges the transaction on the store |
| `receipt` | `String?` | The receipt / server-verification payload, when the store supplies one |

Sources: [purchase_outcome.dart](packages/zuraffa_purchase/lib/src/purchase_outcome.dart#L4-L37)

## When Things Go Wrong: Typed Failures
Both calls fail with a typed `PurchaseException` that carries a stable machine-readable `code` and a `recoverable` flag, so a caller that branches on the code can always tell the conditions apart. A raised failure never grants a purchase alongside it — you never receive an outcome and an error at the same time. The codes relevant to querying and buying are:

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L1-L33)

| Code | Meaning | Recoverable |
|---|---|---|
| `cancelled` | The user dismissed the purchase sheet | yes |
| `product_unavailable` | The store does not offer the product | no |
| `store_unavailable` | The store cannot be reached at all | no |
| `store_error` | The store answered with an error | yes (by default) |
| `timeout` | The store did not settle in time | yes |
| `pending` | The purchase is deferred | yes |

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L9-L18)

A `timeout` is not the same as an unreachable store: with a timeout the sheet was opened and the store never answered, so you may show a different message and make a different retry decision. The timeout originates in the store flow, which arms a waiter before the purchase request is accepted and raises `PurchaseException.timeout(...)` when no terminal transaction arrives in time.

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L84-L93), [in_app_purchase_store_api.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_store_api.dart#L49-L77)

There is one more failure worth knowing as a beginner: `PurchaseNotWired`. If no platform adapter has been registered, every call fails with this typed error instead of hanging or silently doing nothing — a mis-registered adapter surfaces at the first purchase, never as a silent no-op.

Sources: [purchase_not_wired.dart](packages/zuraffa_purchase/lib/src/purchase_not_wired.dart#L1-L13), [di.dart](packages/zuraffa_purchase/lib/src/di.dart#L15-L37)

The table below contrasts the naive approach (catching everything as one undifferentiated error) with the typed approach the package is built for. The "after" column is what lets you write precise, testable UI branches.

| Before (naive) | After (typed) |
|---|---|
| `try { await buy(); } catch (e) { showError('Purchase failed'); }` | `on PurchaseException catch (e) { switch (e.code) { case 'cancelled': return; case 'store_unavailable': showOffline(); default: showError(e.message); } }` |
| One generic "something went wrong" dialog | Distinct messages and retry rules per `code`, driven by `recoverable` |
| Cancellation treated as an error | `cancelled` recognized as a normal, recoverable outcome |

Sources: [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L19-L33), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L35-L40)

## Trying It Without a Device
You do not need a real device or a platform adapter to exercise these two calls. `RecordingStoreApi` is a supported, scriptable `StoreApi` double: you give it a catalog and an `onPurchase` handler, and it records every call while returning the outcomes you scripted. This is exactly how the package's own tests drive the real `PurchaseService` and `StoreApiPurchasePort` end to end.

Sources: [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L1-L50), [README.md](packages/zuraffa_purchase/README.md#L43-L68)

```dart
final store = RecordingStoreApi(
  catalog: const [
    StoreProduct(
      id: 'pro.monthly',
      title: 'Pro monthly',
      description: 'monthly plan',
      priceMicros: 4990000,
      currency: 'USD',
    ),
  ],
  onPurchase: (request) async => StoreTransaction(
    transactionId: 'tx-1',
    productId: request.productId,
    status: StoreTransactionStatus.purchased,
    purchasedAt: 1700000000000,
  ),
);

final service = PurchaseService(port: StoreApiPurchasePort(store: store));

final products = await service.products(['pro.monthly']);
final outcome = await service.purchase(
  const PurchaseIntent(productId: 'pro.monthly'),
);
```

Sources: [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L60-L101), [u1_subject.dart](packages/zuraffa_purchase/lib/tdd/001-purchase-store/u1_subject.dart#L27-L47)

Because the double records its `purchaseRequests`, you can assert the mapping the port performs — for example that `appAccountId` and `oldPurchaseId` travelled from your `PurchaseIntent` into the store request unchanged.

Sources: [recording_store_api.dart](packages/zuraffa_purchase/lib/src/recording_store_api.dart#L31-L40), [recording_store_api_test.dart](packages/zuraffa_purchase/test/recording_store_api_test.dart#L7-L30)

## Troubleshooting
| Symptom | Likely cause | What to do |
|---|---|---|
| `products(...)` returns `[]` | None of the requested ids are offered by the store | Verify the ids match the store's configured product ids; an absent id is not an error |
| `PurchaseException` with `store_unavailable` | The store could not be reached, or no adapter is registered | Confirm the platform adapter is registered; see [Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration) |
| `PurchaseNotWired` on the first call | No platform adapter registered a `StoreApi` | Register the platform adapter before using the service |
| `PurchaseException` with `product_unavailable` | The intent's `productId` is not in the store catalog | Resolve the product via `products(...)` first and buy a returned `id` |
| `PurchaseException` with `cancelled` | The user dismissed the purchase sheet | Treat as a normal, recoverable outcome — do not show an error |
| `PurchaseException` with `timeout` | The store never reached a terminal state in time | Inspect the `purchaseTimeout`; the purchase may still complete later |
| Outcome has `pendingFinish == true` | The transaction still needs acknowledging | Finish it later; see [Restoring and Finishing Transactions](6-restoring-and-finishing-transactions) |

Sources: [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L13-L26), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L56-L82), [purchase_exception.dart](packages/zuraffa_purchase/lib/src/purchase_exception.dart#L9-L18)

## Where to Go Next
Now that you can query products and launch purchases, continue with [Restoring and Finishing Transactions](6-restoring-and-finishing-transactions) to acknowledge purchases and recover entitlements the user already owns. To understand how the store gets behind the service in the first place — and why the order you register things in does not matter — read [Dependency Injection and Platform Registration](4-dependency-injection-and-platform-registration). For the full set of typed failure codes and how each is translated from the native stores, see [Typed Failure Taxonomy and Error Translation](14-typed-failure-taxonomy-and-error-translation), and for the shape of the domain entities returned here, see [Purchase Domain Entities and Value Objects](13-purchase-domain-entities-and-value-objects).