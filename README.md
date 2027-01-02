<!-- ZURAFFA-LAUNCH-PROMO (valid until Dec 1, 2026) -->
## 🦒 [Zuraffa Browser](https://zuraffa.com) — now live

<div align="center">
  <a href="https://zuraffa.com"><img src="https://zuraffa.com/img/zuraffa-browser-home.jpg" alt="Zuraffa Browser — 10 Browsers. One window." width="800"></a>
</div>

**[Zuraffa Browser](https://zuraffa.com)** — the multi-tasking browser for AI agents & humans — is live on the [Mac App Store](https://apps.apple.com/app/id6811352058).

🎁 **Launch offer: 6 months free with code `ZURAFFA`** — no credit card, no subscription, no payment. Redeem in-app until **Dec 1, 2026**.

---

# zuraffa_purchase — monorepo

Typed in-app purchases for the Zuraffa ecosystem: a pure-Dart purchase port
behind a service, with federated adapters that talk to StoreKit and Play
Billing through `package:in_app_purchase`.

Built on the [Zuraffa](https://pub.dev/packages/zuraffa) framework as part
of the zuraffa-native package family (EPIC #214).

## Packages

| Package | Description |
| --- | --- |
| [`packages/zuraffa_purchase`](packages/zuraffa_purchase/) | App-facing package: `PurchasePort`, `PurchaseService`, `PurchaseSubscriptionStore`, typed failures + DI registration |
| [`packages/zuraffa_purchase_platform_interface`](packages/zuraffa_purchase_platform_interface/) | The kernel-only platform contract (`StoreApi`, `StoreClient`, `ZuraffaPurchasePlatform` registry) |
| [`packages/zuraffa_purchase_macos`](packages/zuraffa_purchase_macos/) | macOS adapter (StoreKit, through `in_app_purchase_storekit`) |
| [`packages/zuraffa_purchase_ios`](packages/zuraffa_purchase_ios/) | iOS adapter (StoreKit, through `in_app_purchase_storekit`) |
| [`packages/zuraffa_purchase_android`](packages/zuraffa_purchase_android/) | Android adapter (Play Billing, through `in_app_purchase_android`) |

The dependency graph is a DAG: `zuraffa_purchase` → `zuraffa_purchase_platform_interface`,
and the three adapters → both `zuraffa_purchase` and
`zuraffa_purchase_platform_interface` (the adapters also depend on
`zuraffa_purchase`). `zuraffa_purchase` also depends on
`zuraffa_subscriptions` for the `SubscriptionStorePort` seam;
`zuraffa_subscriptions` depends on no purchase package, so the graph stays
acyclic.

Publish from each package directory (`packages/<name>`); the federated
siblings depend on each other via hosted dependencies — see
[`PUBLISH.md`](PUBLISH.md) and `scripts/` for the publish pipeline.

See [`packages/zuraffa_purchase/specs/`](packages/zuraffa_purchase/specs/) for
the spec-driven development records.

Repository: https://github.com/arrrrny/zuraffa_purchase
