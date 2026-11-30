Every package in the Zuraffa fleet speaks a small, carefully chosen vocabulary, and `zuraffa_purchase` is no exception: its entire app-facing domain is built from just **four types** — `CatalogProduct`, `PurchaseIntent`, `PurchaseOutcome` and `PurchaseStatus`. This page walks through each of them, explains what kind of object each one is, and shows how the platform adapters' raw store data is translated into these platform-neutral shapes. By the end you should be able to read any purchase-related API in the package and know exactly what flows in and what flows out. The package's own library documentation frames these four types as "the entities the domain speaks in," alongside the `PurchasePort` contract and the `PurchaseService` facade that carry them.

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L1-L25)

## The Domain in Four Types

Before diving into the individual types, it helps to know two ideas from domain-driven design that this package applies strictly. An **entity** is defined by its identity — change its data and it is still "the same thing" in some contexts — while a **value object** is defined entirely by its fields: two value objects with identical fields are interchangeable, and there is no hidden identity beyond the data. In this package, `CatalogProduct` and `PurchaseOutcome` are value objects in practice: they are immutable, they can be created with `const`, and they implement field-by-field equality. `PurchaseIntent` is a simple command object — a request to launch a purchase — and `PurchaseStatus` is an **enum**, the closed set of outcomes a purchase attempt can have. The spec's "Key Entities" section enumerates exactly these four types and their attributes, and the package deliberately keeps the list this short so the domain stays learnable in one sitting.

Sources: [spec.md](packages/zuraffa_purchase/specs/001-purchase-store/spec.md#L254-L264)

| Type | Kind | Role in the domain | Key fields |
| --- | --- | --- | --- |
| `CatalogProduct` | Immutable value object | A product the store offers | `id`, `title`, `description`, `priceMicros`, `currency`, `period` |
| `PurchaseIntent` | Command object | A purchase to launch | `productId`, `appAccountId`, `oldPurchaseId` |
| `PurchaseOutcome` | Immutable value object | The result of a purchase attempt | `transactionId`, `productId`, `status`, `purchasedAt`, `expiresAt`, `pendingFinish`, `receipt` |
| `PurchaseStatus` | Enum | The outcome taxonomy | `purchased`, `restored`, `pending`, `cancelled`, `failed` |

The diagram below shows how the four types relate to each other and to the `PurchasePort` contract that moves them around. Read it as a map of the domain: an **intent** goes in, an **outcome** comes out, and the outcome's `status` is one of the five `PurchaseStatus` values while its `productId` points back at a `CatalogProduct`.

```mermaid
classDiagram
    class PurchasePort {
        <<abstract>>
        +products(ids) List~CatalogProduct~
        +purchase(intent) PurchaseOutcome
        +restore() List~PurchaseOutcome~
        +finish(transactionId)
    }
    class CatalogProduct {
        +String id
        +String title
        +String description
        +int priceMicros
        +String currency
        +String period
    }
    class PurchaseIntent {
        +String productId
        +String appAccountId
        +String oldPurchaseId
    }
    class PurchaseOutcome {
        +String transactionId
        +String productId
        +PurchaseStatus status
        +int purchasedAt
        +int expiresAt
        +bool pendingFinish
        +String receipt
    }
    class PurchaseStatus {
        <<enumeration>>
        purchased
        restored
        pending
        cancelled
        failed
    }
    PurchasePort ..> CatalogProduct : returns
    PurchasePort ..> PurchaseIntent : accepts
    PurchasePort ..> PurchaseOutcome : returns
    PurchaseOutcome --> PurchaseStatus : has
```

Sources: [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L1-L37), [purchase_status.dart](packages/zuraffa_purchase/lib/src/purchase_status.dart#L1-L22)

## CatalogProduct — the Store's Offer

`CatalogProduct` is the domain's picture of something you can buy. Its `id` is the **store's product identifier** — the exact string you pass to the store when querying and purchasing — and its `title` and `description` are the store's display strings, ready to render in a paywall without any further formatting. The two fields that deserve a beginner's attention are `priceMicros` and `period`. The price is expressed in **micro-units** of the currency: nine dollars and ninety-nine cents is written `9900000`, not `9.99`, because integer micro-units avoid every floating-point rounding trap; the adapter normalises the store's raw price at the adapter boundary, and the locale-formatted price string is never parsed inside the domain. The `period` field is an **ISO-8601 duration** label — `P1M` for a monthly plan, `P3M` for quarterly, `P1Y` for yearly — and is `null` for one-off products.

One subtle but important design decision is the type's **name**. The sibling package `zuraffa_subscriptions` exports an entity called `Product`, and both packages land in the same import graph in a consuming app; reusing the name would force consumers into import aliases and ambiguity. The purchase package therefore speaks in `CatalogProduct`, `PurchaseOutcome`, `PurchaseStatus` and `PurchaseIntent` instead — a naming rule the spec states explicitly and the code follows to the letter.

Sources: [catalog_product.dart](packages/zuraffa_purchase/lib/src/catalog_product.dart#L1-L41), [spec.md](packages/zuraffa_purchase/specs/001-purchase-store/spec.md#L50-L56)

## PurchaseIntent — the Command

A `PurchaseIntent` is the request to launch a purchase, and it is intentionally tiny: three fields, all optional except the product. The `productId` names the `CatalogProduct.id` to buy. The `appAccountId` attributes the purchase to an app account for store-side fraud checks and receipt attribution, and is `null` for an anonymous purchase. The `oldPurchaseId` carries the transaction id of the purchase being **replaced** — set when the user upgrades or downgrades a subscription, `null` for a plain purchase. Keeping the intent this small is deliberate: everything the store needs to launch a purchase is data, and everything else (waiting for the sheet to close, mapping the result) lives behind the port, not in the command.

Sources: [purchase_intent.dart](packages/zuraffa_purchase/lib/src/purchase_intent.dart#L1-L20)

## PurchaseOutcome — the Result

Where the intent is the request, `PurchaseOutcome` is the store's answer, and it is the richest of the four types. The `transactionId` is the store's transaction identifier and is **never empty** — an adapter that cannot read the store's own id derives a stable per-transaction composite, so downstream code can always key on it. The `productId` names what was bought, and `status` is a `PurchaseStatus` value. The two timestamps are **epoch milliseconds**: `purchasedAt` is when the store says the purchase happened, and `expiresAt` is when it expires — `null` when the store reports no expiry, as with one-off products and pending purchases.

Two flags close out the type and both matter for correct integration. `pendingFinish` is `true` until the app acknowledges the transaction on the store side, which is the signal that the app still owes the store a `finish` call. `receipt` carries the receipt or server-verification payload when the store supplies one, and is `null` otherwise. Note that a `PurchaseOutcome` describes the transaction as the store reported it — it does not decide whether the app has processed the purchase; that is the job of the restore and finish flows built on top of it.

Sources: [purchase_outcome.dart](packages/zuraffa_purchase/lib/src/purchase_outcome.dart#L1-L37)

## PurchaseStatus — the Outcome Taxonomy

`PurchaseStatus` is a five-value enum, and the doc comment on it states the architectural rule plainly: the store reports its own vocabulary, the port maps it onto this one, and **the domain never speaks in platform terms**. The table below is the whole taxonomy — five outcomes, no more.

| Value | Meaning | Is it a failure? |
| --- | --- | --- |
| `purchased` | The store completed the purchase | No |
| `restored` | The store replayed a purchase the user already owned | No |
| `pending` | The store deferred the purchase — parental approval, or a payment retry | **No** — it may still complete later |
| `cancelled` | The user dismissed the purchase sheet | No (but the port raises a `cancelled` failure for it) |
| `failed` | The purchase failed | Yes |

The most important nuance for a beginner is `pending`: a deferred purchase is **not a failure** and must never be reported as a `purchased` purchase — it is a purchase that may still complete later, and the outcome carries it faithfully with `pendingFinish` and a `null` expiry. The `cancelled` row shows the one place where the enum and the port contract differ in emphasis: the status exists so a replayed or streamed transaction can be described, while the `PurchasePort.purchase` contract raises a typed `cancelled` failure when a freshly launched purchase is dismissed. Both behaviours are specified, and neither contradicts the other.

Sources: [purchase_status.dart](packages/zuraffa_purchase/lib/src/purchase_status.dart#L1-L22), [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L20-L26)

## Value Semantics — Equality, Hashing and Immutability

All four types are built to behave predictably in collections and comparisons, which is what makes them safe to pass around a large app. `CatalogProduct` and `PurchaseOutcome` are `immutable` by construction: every field is `final`, and both provide `const` constructors so identical values can be created at compile time. They implement `operator ==` field by field, a matching `hashCode` built with `Object.hash`, and a compact `toString` — `CatalogProduct(pro.monthly, 4990000 USD)` — that makes debugging logs readable. `PurchaseIntent` is a plain `const` command with no equality override, which is fine: an intent is consumed once, not compared.

The package's test suite pins this behaviour down explicitly, and the tests are worth reading as executable documentation. `value_objects_test.dart` asserts that two products with the same fields are equal and hash equal, that a product equals itself, that a product never equals an object of another type (it compares against the product's own `toString`), and that changing **any one field** — id, title, description, price, currency or period — breaks equality, with a `reason` naming which field is part of the identity. The same battery runs for `PurchaseOutcome`, and a final assertion checks the `toString` format. If you ever add a field to one of these types, this is the file that will tell you what you broke.

Sources: [catalog_product.dart](packages/zuraffa_purchase/lib/src/catalog_product.dart#L43-L58), [purchase_outcome.dart](packages/zuraffa_purchase/lib/src/purchase_outcome.dart#L39-L63), [value_objects_test.dart](packages/zuraffa_purchase/test/value_objects_test.dart#L15-L38), [value_objects_test.dart](packages/zuraffa_purchase/test/value_objects_test.dart#L161-L200)

## From Store Dialect to Domain — How the Types Are Produced

The domain types are never handed to you by a platform SDK directly; they are **mapped** from a store-facing dialect at a single seam. The platform-facing contract (`StoreApi`) speaks in `StoreProduct`, `StorePurchaseRequest` and `StoreTransaction` with a `StoreTransactionStatus` enum, and the `StoreApiPurchasePort` translates that dialect into the domain: each `StoreProduct` becomes a `CatalogProduct` field for field, each `StoreTransaction` becomes a `PurchaseOutcome` (with `needsFinish` renamed to `pendingFinish`), and each `StoreTransactionStatus` maps one-to-one onto a `PurchaseStatus`. The diagram below traces the two translation paths — the catalog path and the purchase path — through the port.

```mermaid
flowchart LR
    subgraph Store["Store dialect (platform seam)"]
        SP[StoreProduct]
        ST[StoreTransaction]
        STS[StoreTransactionStatus]
    end
    subgraph Domain["Purchase domain"]
        CP[CatalogProduct]
        PO[PurchaseOutcome]
        PS[PurchaseStatus]
    end
    SP -->|"StoreApiPurchasePort.products"| CP
    ST -->|"StoreApiPurchasePort._map"| PO
    STS -->|"StoreApiPurchasePort._mapStatus"| PS
    PO --> PS
```

Two details in the mapping are worth noticing. First, the `purchase` path queries the catalog **once** inside the port and hands the resolved product to the store, so the purchase flow never queries the same product twice. Second, the mapping is total and exhaustive: the `switch` expressions in `_mapStatus` cover all five store statuses with no default branch, so adding a sixth store status becomes a compile error rather than a silent gap — the type system enforces that the domain taxonomy and the store taxonomy stay in step.

Sources: [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L49-L98), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L36-L54), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L102-L118)

## Where the Types Live and How They Travel

All four types live in `packages/zuraffa_purchase/lib/src/` and are re-exported from the package's single public library file, so a consumer imports `package:zuraffa_purchase/zuraffa_purchase.dart` and gets the whole domain vocabulary at once — no per-type imports. They travel through two thin surfaces: the `PurchasePort` contract, which every adapter implements and which speaks only in these types, and the `PurchaseService` facade, which forwards `products`, `purchase`, `restore` and `finish` to the port without adding behaviour. That is the entire data flow of the domain: **catalog products come out, intents go in, outcomes come back, and statuses classify them** — everything else in the package is either a seam that produces these types or a consumer that maps them onward.

Sources: [zuraffa_purchase.dart](packages/zuraffa_purchase/lib/zuraffa_purchase.dart#L27-L39), [purchase_port.dart](packages/zuraffa_purchase/lib/src/purchase_port.dart#L10-L36), [purchase_service.dart](packages/zuraffa_purchase/lib/src/purchase_service.dart#L16-L35)

## What to Read Next

Now that the four types are familiar, the natural next step is to see what happens when a purchase **fails**: [Typed Failure Taxonomy and Error Translation](14-typed-failure-taxonomy-and-error-translation) covers `PurchaseException` and how store errors are restated in the domain's vocabulary. From there, [Subscription Entitlement Mapping and Billing Periods](15-subscription-entitlement-mapping-and-billing-periods) shows how `PurchaseSubscriptionStore` maps these purchase-domain types onto `zuraffa_subscriptions`' `Product` and `StorePurchase`, deriving expiry from the billing period. If you want to see the types in motion first, [Querying Products and Launching Purchases](5-querying-products-and-launching-purchases) is the task-oriented walkthrough, and [Hexagonal Architecture and Dual Port Seams](11-hexagonal-architecture-and-dual-port-seams) explains why the domain is sealed behind ports in the first place.