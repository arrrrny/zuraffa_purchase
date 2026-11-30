A subscription is only useful to a consuming app if two questions have unambiguous answers: *what plan is this?* and *when does it stop being valid?* This page traces how the purchase package answers both. It follows a single **ISO-8601 duration label** — `P1M`, `P3M`, `P1Y` — from the native store, through the platform dialect and the shared core, into the subscription domain, and shows how that label is turned into a concrete **entitlement expiry**. The scope is deliberately narrow: how periods are represented, resolved, and converted into an expiry timestamp, plus the fallback rules that keep a store which does not date its own purchases honest.

## The Two-Layer Period Model
The design rests on one architectural decision: the billing period travels as a **string label**, not as a `Duration`. A `Duration` cannot express "a month" without committing to a day count, and the same product must read identically on StoreKit and Play Billing. An ISO-8601 duration is the smallest common vocabulary both stores already speak, so the label is the *lingua franca* that crosses every layer boundary unchanged. The `CatalogProduct` in the app-facing domain carries it as a nullable field — null for one-off products, `P1M` for a monthly plan — and the store-facing `StoreProduct` and subscription-facing `Product` carry the same shape.

```mermaid
flowchart LR
    subgraph Native["Native Store"]
        SK["StoreKit<br/>subscriptionPeriod"]
        PB["Play Billing<br/>pricingPhases"]
    end
    subgraph Dialect["Platform Dialect"]
        SKP["storekitPeriod"]
        PP["playPeriod"]
    end
    subgraph Core["Shared Core"]
        SP["StoreProduct.period"]
        CP["CatalogProduct.period"]
        PR["Product.period"]
    end
    SK --> SKP --> SP
    PB --> PP --> SP
    SP --> CP --> PR
```

The label is produced once, at the dialect edge, and then merely *carried* inward. `StoreApiPurchasePort.products` copies `product.period` verbatim from the store type onto the catalog type, and `PurchaseSubscriptionStore.fetchProducts` copies it again onto the subscription `Product`. No layer reinterprets the string; the only place a label is *parsed* back into a duration is the expiry calculation. Sources: [catalog_product.dart](packages/zuraffa_purchase/lib/src/catalog_product.dart#L27-L32), [store_api.dart](packages/zuraffa_purchase/lib/src/store_api.dart#L66-L70), [store_api_purchase_port.dart](packages/zuraffa_purchase/lib/src/store_api_purchase_port.dart#L36-L54)

## Where the Period Is Born: Platform Dialects
The shared core does not depend on `package:in_app_purchase` or its federated siblings, so it cannot read a store's period field itself. Instead it declares a **resolver seam** — `StorePeriodResolver`, a function from `ProductDetails` to a nullable label — and each platform adapter supplies the reader that knows where its store keeps the period. StoreKit reports the period on the product's `subscriptionPeriod` unit, which `storekitPeriod` formats as `P{count}{suffix}`; Play Billing buries it inside the offer's pricing phases, so `playPeriod` first selects the phase that actually recurs — the first phase is frequently a non-recurring free trial — and returns that phase's own `billingPeriod` string.

| Platform | Resolver | Source field | Non-subscription result |
| --- | --- | --- | --- |
| iOS / macOS | `storekitPeriod` | `skProduct.subscriptionPeriod` | `null` |
| Android | `playPeriod` | recurring `pricingPhases` entry | `null` |

The recurrence filter is the subtle part on Android: a `PricingPhaseWrapper` whose `recurrenceMode` is `nonRecurring` is skipped, and only a phase that repeats yields a period. This is why a free-trial-then-`P1M` offer correctly resolves to `P1M` rather than to the trial's `P7D`. Sources: [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L4-L14), [storekit_dialect.dart](packages/zuraffa_purchase_ios/lib/src/storekit_dialect.dart#L6-L25), [play_dialect.dart](packages/zuraffa_purchase_android/lib/src/play_dialect.dart#L6-L28)

## Parsing the Label: `storePeriodDuration`
When a transaction arrives, the label must become a `Duration` so an expiry can be computed. `storePeriodDuration` is the single parser, and it is deliberately strict: a regular expression `^P(\d+)([DWMY])$` accepts only a positive integer count followed by one of four unit letters. Anything else — a null, an empty string, a locale word like `monthly`, or a zero count — returns null. The unit-to-days table fixes the conventions the whole package shares, and those same lengths (31-day month, 365-day year) are reused by the domain's own fallback labeler, so the two sides can never disagree about how long a month is.

| Suffix | Unit | Resolved length |
| --- | --- | --- |
| `D` | day | `count` days |
| `W` | week | `7 × count` days |
| `M` | month | `31 × count` days |
| `Y` | year | `365 × count` days |

Note the asymmetry the tests pin down: the parser *reads* weeks (`P1W` → 7 days), but the domain's labeler never *produces* one — a seven-day fallback is written `P7D`. Weeks therefore only ever arrive as a store-declared label, never as a derived one. Sources: [store_dialect.dart](packages/zuraffa_purchase_platform/lib/src/store_dialect.dart#L40-L58), [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L559-L574)

## Deriving Entitlement Expiry
Expiry is computed in two places, and understanding which one runs is the key to the whole model. The **platform client** derives it first: when `InAppPurchaseStoreClient` maps a `PurchaseDetails` into a `StoreTransaction`, `_expiresAt` adds one parsed period to the purchase date — but only for a `purchased` or `restored` transaction, and only when the client actually saw the product's period. Because the store reports the period *with the product* rather than with the transaction, the client keeps a per-product `_periods` map, populated by `_rememberProduct` at query time, and reads from it at transaction time.

```mermaid
flowchart TD
    A["StoreTransaction / PurchaseOutcome"] --> B{"status pending?"}
    B -->|yes| C["expiresAt = null"]
    B -->|no| D{"store reports expiresAt?"}
    D -->|yes| E["use the store's expiry"]
    D -->|no| F{"period label known?"}
    F -->|no| G["expiresAt = null"]
    F -->|yes| H["purchasedAt + period"]
```

The **subscription adapter** derives it second, as a fallback. `PurchaseSubscriptionStore._map` uses the outcome's `expiresAt` when present, and otherwise computes `purchasedAt + _periodOf(productId)`. A pending purchase is special-cased to a null expiry in both layers — a purchase that has not happened yet cannot have an expiry. The result is a layered resolution order in which the store's own answer always wins, and the billing-period fallback only fills the gap. Sources: [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L52-L57), [in_app_purchase_client.dart](packages/zuraffa_purchase_platform/lib/src/in_app_purchase_client.dart#L224-L268), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L131-L147)

## The Entitlement Mapping: `PurchaseSubscriptionStore`
`PurchaseSubscriptionStore` is the seam that lets `zuraffa_subscriptions` consume a real store without knowing about StoreKit or Play Billing. It maps the purchase domain onto the subscription domain in three moves: `fetchProducts` turns `CatalogProduct` into subscription `Product` (filling the period label if the store omitted it), `purchase` turns a `PurchaseOutcome` into a `StorePurchase` with an expiry, and `restore` maps a whole batch the same way. The period fallback lives in `_periodOf`, which resolves a product id against an optional per-product map and then a global default.

| Priority | Period source in `fetchProducts` | Notes |
| --- | --- | --- |
| 1 | `product.period` (store-declared) | Wins over anything derived |
| 2 | `_label(_periodOf(id))` | Derived only when the store declared none |

`_periodOf` itself resolves `billingPeriods[id] ?? billingPeriod`, and `billingPeriod` defaults to **31 days**. This default is the crux of the fallback design: one global period cannot be right for more than one plan, so a store that does not date its purchases must name each non-monthly plan in `billingPeriods` — a yearly plan left on the default would otherwise expire after a month. The platform adapters never need this map, because they *do* report an expiry from the store's own period; the map exists purely for a store that does not. Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L10-L52), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L54-L69), [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L119-L121)

## Labeling a Derived Period: `_label`
When the store supplies no label, `_label` synthesizes one from a `Duration`, and its rules are tested exhaustively. A duration whose day count is a positive multiple of 365 becomes `P{n}Y`; otherwise a positive multiple of 31 becomes `P{n}M`; otherwise it stays in days as `P{n}D`. The ordering matters — a 365-day span is a year, not twelve months — and a degenerate zero duration is emitted honestly as `P0D` rather than being silently promoted to a month.

| `period.inDays` | Emitted label | Example |
| --- | --- | --- |
| positive multiple of 365 | `P{n}Y` | 730 → `P2Y` |
| positive multiple of 31 | `P{n}M` | 62 → `P2M` |
| otherwise | `P{n}D` | 7 → `P7D` |
| zero | `P0D` | 0 → `P0D` |

A store-declared label always short-circuits this derivation — a product declaring `P3W` keeps `P3W` even when the fallback would have said `P1M` — which is exactly why the parser reads weeks the labeler never writes. Sources: [purchase_subscription_store.dart](packages/zuraffa_purchase/lib/src/purchase_subscription_store.dart#L123-L129), [billing_period_label_test.dart](packages/zuraffa_purchase/test/billing_period_label_test.dart#L25-L96)

## Invariants and Edge Cases
Three invariants hold across the whole pipeline and are worth internalizing before relying on the expiry. First, **the period is part of a product's identity**: two `CatalogProduct` values differing only in `period` are not equal, so a monthly and yearly plan are never conflated. Second, **a one-off product carries a null period and therefore a null expiry** — there is no recurring entitlement to expire. Third, **an unparseable or absent label yields a null expiry rather than a guessed one**; the system prefers "no expiry known" over a fabricated date, which keeps a consuming subscription service from granting or revoking access on a bad assumption. Sources: [value_objects_test.dart](packages/zuraffa_purchase/test/value_objects_test.dart#L143-L159), [in_app_purchase_client_test.dart](packages/zuraffa_purchase_platform/test/in_app_purchase_client_test.dart#L313-L328), [purchase_outcome.dart](packages/zuraffa_purchase/lib/src/purchase_outcome.dart#L18-L20)

## Where to Go Next
The period label is only half of the entitlement story; the *plan change* that replaces one subscription with another is handled separately, with proration on Android and a refusal on the App Store — see [Subscription Plan Changes and Proration Handling](22-subscription-plan-changes-and-proration-handling). For the full mechanics of the resolver seam and the ISO-8601 parser in their architectural context, read [Platform Dialect Seams and ISO-8601 Period Resolution](19-platform-dialect-seams-and-iso-8601-period-resolution), and for the concrete native field access behind `storekitPeriod` and `playPeriod`, see [StoreKit Integration on iOS and macOS](20-storekit-integration-on-ios-and-macos) and [Play Billing Integration on Android](21-play-billing-integration-on-android). To understand the entities that carry these fields, return to [Purchase Domain Entities and Value Objects](13-purchase-domain-entities-and-value-objects), and to see how a consuming app wires the adapter into a subscription service, follow [Integrating with Zuraffa Subscriptions](3-integrating-with-zuraffa-subscriptions).