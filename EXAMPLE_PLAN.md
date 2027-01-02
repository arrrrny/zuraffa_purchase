---
schema_version: 1
repo: arrrrny/zuraffa_purchase
layout: federated-plugin
primary_package: zuraffa_purchase@8.0.0-dev.66
generated_from_commit: b08c651
existing_example_status: partial
packages:
  - name: zuraffa_purchase
    path: packages/zuraffa_purchase
    kind: flutter
    example_dir: packages/zuraffa_purchase/example
    entrypoint: packages/zuraffa_purchase/example/lib/main.dart
  - name: zuraffa_purchase_platform_interface
    path: packages/zuraffa_purchase_platform_interface
    kind: dart
    example_dir: packages/zuraffa_purchase_platform_interface/example
    entrypoint: packages/zuraffa_purchase_platform_interface/example/bin/zuraffa_purchase_platform_interface_example.dart
  - name: zuraffa_purchase_android
    path: packages/zuraffa_purchase_android
    kind: flutter
    example_dir: packages/zuraffa_purchase_android/example
    entrypoint: packages/zuraffa_purchase_android/example/test/example_verification_test.dart
  - name: zuraffa_purchase_ios
    path: packages/zuraffa_purchase_ios
    kind: flutter
    example_dir: packages/zuraffa_purchase_ios/example
    entrypoint: packages/zuraffa_purchase_ios/example/test/example_verification_test.dart
  - name: zuraffa_purchase_macos
    path: packages/zuraffa_purchase_macos
    kind: flutter
    example_dir: packages/zuraffa_purchase_macos/example
    entrypoint: packages/zuraffa_purchase_macos/example/test/example_verification_test.dart
total_requirements: 10
---

# Example Plan — zuraffa_purchase

## 1. Package Mission, Ecosystem Role & Repo Rules

- **Mission**: Typed in-app purchases for the Zuraffa ecosystem providing a pure-Dart `PurchasePort` and `PurchaseService`, entitlement document projection & journal persistence, PII-safe UI/telemetry views, and federated StoreKit / Play Billing adapters built over `package:in_app_purchase`.
- **Ecosystem role**: Federated Flutter plugin workspace (`zuraffa_purchase_workspace`, version `8.0.0-dev.66`, Dart SDK `^3.13.0`). Dependency DAG: `zuraffa_purchase` (depends on `zuraffa_subscriptions`, `zuraffa_purchase_platform_interface`, `zuraffa_core`, `zorphy`, `zorphy_annotation`) ← `zuraffa_purchase_platform_interface` ← `zuraffa_purchase_android`, `zuraffa_purchase_ios`, `zuraffa_purchase_macos`.
- **Package & barrel inventory**:
  - `zuraffa_purchase` (`packages/zuraffa_purchase`) — barrel: `lib/zuraffa_purchase.dart` (54 primary symbols + 28 Zorphy companions across 7 parents; re-exports 6 symbols from `zuraffa_purchase_platform_interface.dart`).
  - `zuraffa_purchase_platform_interface` (`packages/zuraffa_purchase_platform_interface`) — barrel: `lib/zuraffa_purchase_platform_interface.dart` (8 primary symbols).
  - `zuraffa_purchase_android` (`packages/zuraffa_purchase_android`) — barrel: `lib/zuraffa_purchase_android.dart` (6 primary symbols).
  - `zuraffa_purchase_ios` (`packages/zuraffa_purchase_ios`) — barrel: `lib/zuraffa_purchase_ios.dart` (7 primary symbols).
  - `zuraffa_purchase_macos` (`packages/zuraffa_purchase_macos`) — barrel: `lib/zuraffa_purchase_macos.dart` (7 primary symbols).
  - CLI executables: none (`executables: []`, `bin_files: []` across all 5 packages).
- **Mandatory repo rules** (from `AGENTS.md` and `~/.agents/AGENTS.md`):
  - Zorphy/zfa CLI generation rule: `EntitlementDocument`, `EntitlementEntry`, `LegacyPurchaseResult`, `PurchaseJournalSnapshot`, `PurchaseTelemetryEvent`, `PurchaseUiEntitlementLeaf`, and `PurchaseUiScreenDocument` are Zorphy v3 archetypes with `*.zorphy.dart` parts — never hand-write `$Entity` or edit `*.zorphy.dart`.
  - No committed `dependency_overrides` in example pubspecs; workspace resolution (`resolution: workspace`) connects local sibling packages.
  - Telemetry & UI safety rule: `PurchaseTelemetryProjection` and `PurchaseUiScreenSafety` must never leak sensitive fields (`assertNoSensitiveFields`).
  - Test concurrency cap: `flutter test --concurrency=2` and `dart test -j 2`.
  - Spelling rule: GitHub owner is `arrrrny` (exactly four `r`s).

## 2. Current Example Audit & Pub.dev Compliance Gap

`packages/zuraffa_purchase/example/` already contains a 5-file, 1,067-line Flutter app and StoreKit XCTest harness (`lib/main.dart`, `lib/src/purchase_flow.dart`, `lib/src/storekit_harness.dart`, `lib/src/verification.dart`, `test/purchase_flow_test.dart`) with `publish_to: none` and `resolution: workspace`.
- **Already covered** (8 / 54 primary symbols in `zuraffa_purchase.dart`): `CatalogProduct`, `PurchaseException`, `PurchaseIntent`, `PurchaseModule`, `PurchaseOutcome`, `PurchasePort`, `PurchaseService`, `PurchaseStatus`.
- **Missing** (46 / 54 primary symbols in `zuraffa_purchase.dart`, plus **0%** across `zuraffa_purchase_platform_interface` and all 3 OS adapters): entitlement documents/patches/projections, legacy migration, mock/scripted/unwired doubles, journal/ledger/storage, UI/telemetry safety projections, store adapter/client/period/param/event-queue helpers, platform interface contract/registry, and Android/iOS/macOS composition roots.
- **Note**: Root `example/` holds only a stub `README.md`. `packages/zuraffa_purchase/example/pubspec.yaml` declares `zuraffa_core: ^8.0.0-dev.51` (drift behind `8.0.0-dev.66`) and `environment.sdk: ^3.14.0` while packages declare `^3.13.0`. Also note the example README snippet `PurchaseModule(store: RecordingStoreApi())` uses `PurchaseModule` cleanly, while the `xcodebuild test` StoreKit harness requires macOS/Xcode and stays outside the offline headless gate.

| Check | Current State | Required Target | Gap? |
| ----- | ------------- | --------------- | ---- |
| Example directory location | Present at `packages/zuraffa_purchase/example/` (5 Dart files); **0 Dart files** in all 4 sibling packages' `example/` | Pub.dev-discoverable runnable `example/` inside each publishable package | **Yes (Siblings)** |
| `example/pubspec.yaml` | App-facing has `publish_to: none` + `resolution: workspace` (`pubspec_uses_local_path: false` in scanner), `zuraffa_core: ^8.0.0-dev.51`; missing in 4 siblings | `publish_to: none` + local/workspace path deps in all 5 packages | **Yes** |
| `example/README.md` | App-facing documents buy/restore + `SKTestSession` XCTest harness (no full API assertion table); 4 siblings have 11-line stubs | Full feature × surface × assertion table + offline run commands | **Yes** |
| Entrypoint (`lib/main.dart` / `bin/*_example.dart`) | App-facing `lib/main.dart` present; missing in 4 siblings | Self-verifying demos/tests across all 5 packages | **Yes (Siblings)** |
| Headless verification test (Flutter/plugins) | App-facing has `test/purchase_flow_test.dart`; missing in 4 siblings | `example/test/example_verification_test.dart` passing under `flutter test --concurrency=2` | **Yes** |
| Primary API coverage | `zuraffa_purchase.dart`: **8 / 54**; `platform_interface`: **0 / 8**; `_android`: **0 / 6**; `_ios`: **0 / 7**; `_macos`: **0 / 7** | 100% of primary and Zorphy companion symbols | **Yes** |

### Federated Package Audit Table

| Publishable Package | Path | Example Dir | Current Dart Files | Barrels | How Exercised in Plan |
| ------------------- | ---- | ----------- | ------------------ | ------- | --------------------- |
| `zuraffa_purchase` | `packages/zuraffa_purchase` | `packages/zuraffa_purchase/example` | 5 (1,067 lines) | `zuraffa_purchase.dart` | Existing app/test + extended `example_verification_test.dart` (`REQ-01..REQ-07`) |
| `zuraffa_purchase_platform_interface` | `packages/zuraffa_purchase_platform_interface` | `packages/zuraffa_purchase_platform_interface/example` | 0 | `zuraffa_purchase_platform_interface.dart` | Pure-Dart runnable script with fake `StoreClient` / `StoreApi` (`REQ-08`) |
| `zuraffa_purchase_android` | `packages/zuraffa_purchase_android` | `packages/zuraffa_purchase_android/example` | 0 | `zuraffa_purchase_android.dart` | Headless `flutter test` with fake `StoreClient` / `StoreApi` (`REQ-09`) |
| `zuraffa_purchase_ios` | `packages/zuraffa_purchase_ios` | `packages/zuraffa_purchase_ios/example` | 0 | `zuraffa_purchase_ios.dart` | Headless `flutter test` with fake `StoreClient` / `StoreApi` (`REQ-10`) |
| `zuraffa_purchase_macos` | `packages/zuraffa_purchase_macos` | `packages/zuraffa_purchase_macos/example` | 0 | `zuraffa_purchase_macos.dart` | Headless `flutter test` with fake `StoreClient` / `StoreApi` (`REQ-10`) |

## 3. Execution & Verification Harness

Exact commands `package-example-build` must run to bootstrap, analyze, format, and verify every package example offline and deterministically:

```bash
# App-facing primary pub.dev example (workspace-resolved)
cd packages/zuraffa_purchase/example
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --concurrency=2 test/purchase_flow_test.dart test/example_verification_test.dart

# Platform interface pure-Dart example
cd ../../zuraffa_purchase_platform_interface/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run bin/zuraffa_purchase_platform_interface_example.dart

# Endorsed OS adapters (Android / iOS / macOS — fake StoreClient / MethodChannel offline)
for pkg in zuraffa_purchase_android zuraffa_purchase_ios zuraffa_purchase_macos; do
  cd "../../$pkg/example"
  flutter pub get
  dart format --output=none --set-exit-if-changed .
  flutter analyze --fatal-infos
  flutter test --concurrency=2 test/example_verification_test.dart
done
```

- **Exit-code & output contract**: Prints `[PASS] REQ-XX: <title>` for each requirement, `[WORKAROUND arrrrny/<repo>#N]` or `[BLOCKED arrrrny/<repo>#N]` if an issue was filed, and ends with `ALL CHECKS PASSED` (exit 0). Any unexpected assertion failure exits non-zero.
- **Offline determinism strategy**:
  - Store interactions run over `RecordingStoreApi`, `MockPurchaseStore`, `ScriptedPurchasePort`, and fake `StoreClient` implementations — zero live StoreKit/Play Billing accounts or network calls.
  - Journal persistence tests use `InMemoryPurchaseJournalStorage` and `FilePurchaseJournalStorage` in a `Directory.systemTemp.createTempSync(...)` directory removed on teardown.
  - `InAppPurchaseStoreClient` / `InAppPurchaseStoreApi` are exercised via injected fakes / `TestDefaultBinaryMessengerBinding` mocks; hardware `SKTestSession` XCTest verification remains optional for macOS/iOS device runs.

## 4. Exhaustive Requirements Matrix

| ID | Package / Barrel | Feature Area | Public Surface | Core Assertions | Status |
| -- | ---------------- | ------------ | -------------- | --------------- | ------ |
| REQ-01 | `zuraffa_purchase` / `zuraffa_purchase.dart` | Existing purchase flow & `PurchaseModule` | `CatalogProduct`, `PurchaseException`, `PurchaseIntent`, `PurchaseModule`, `PurchaseOutcome`, `PurchasePort`, `PurchaseService`, `PurchaseStatus` | Catalog → purchase → finish → restore + `PurchaseException` handling | PASS |
| REQ-02 | `zuraffa_purchase` / `zuraffa_purchase.dart` | Entitlement document, patches & projection | `EntitlementField`, `EntitlementLeaf`, `EntitlementPatch`, `GrantEntitlement`, `RevokeEntitlement`, `ExpireEntitlement`, `RestoreEntitlements`, `EntitlementEntry`, `EntitlementDocument`, `EntitlementDocumentDomain`, `emptyEntitlementDocument`, `EntitlementLeafHandle`, `EntitlementProjection` | Grant → expire → restore → revoke transitions; domain invariants & Zorphy companions | PASS |
| REQ-03 | `zuraffa_purchase` / `zuraffa_purchase.dart` | Legacy purchase migration | `LegacyPurchaseResult`, `LegacyPurchaseResultDomain` | Legacy record converts to typed domain model with wire round-trip | PASS |
| REQ-04 | `zuraffa_purchase` / `zuraffa_purchase.dart` | Mock, scripted & unwired test doubles | `MockPurchaseScenario`, `MockPurchaseStore`, `UnwiredPurchasePort`, `PurchaseNotWired`, `RecordingStoreApi`, `ScriptedPurchasePort` | Every scenario fires expected outcome; unwired throws/returns typed `PurchaseNotWired` | PASS |
| REQ-05 | `zuraffa_purchase` / `zuraffa_purchase.dart` | Purchase journal, ledger & storage seams | `PurchaseJournalStorage`, `InMemoryPurchaseJournalStorage`, `FilePurchaseJournalStorage`, `PurchaseJournal`, `PurchaseLedger`, `PurchaseJournalSnapshot` | Append, replay, snapshot reload across fresh `FilePurchaseJournalStorage` | PASS |
| REQ-06 | `zuraffa_purchase` / `zuraffa_purchase.dart` | UI projection, telemetry & PII safety | `PurchaseUiEntitlementLeaf`, `PurchaseUiScreenDocument`, `PurchaseTelemetryEvent`, `PurchaseTelemetryProjection`, `PurchaseTelemetrySafety`, `PurchaseUiScreenSafety`, `assertNoSensitiveFields` | Safe projections pass; injected sensitive keys fail `assertNoSensitiveFields` | PASS |
| REQ-07 | `zuraffa_purchase` / `zuraffa_purchase.dart` | Store adapter, subscription bridge, IAP client, helpers & event queue | `PurchaseStoreAdapter`, `PurchaseSubscriptionStore`, `StoreApiPurchasePort`, `InAppPurchaseStoreClient`, `InAppPurchaseStoreApi`, `StorePeriodResolver`, `StorePurchaseParamBuilder`, `StoreErrorFactory`, `storePeriodDuration`, `StoreEvent`, `PendingStoreEvent`, `StoreEventQueue` | Period resolution, param building, error factory, queue enqueue/drain/ack, subscription bridge | WORKAROUND(#72) |
| REQ-08 | `zuraffa_purchase_platform_interface` / `zuraffa_purchase_platform_interface.dart` | Platform interface store contract & registry | `StoreApi`, `StoreProduct`, `StoreTransactionStatus`, `StorePurchaseRequest`, `StoreTransaction`, `StoreClient`, `ZuraffaPurchasePlatform`, `zuraffaPurchasePlatformRegistry` | Register/lookup/reset platform; fake `StoreClient`/`StoreApi` transaction lifecycle | PASS |
| REQ-09 | `zuraffa_purchase_android` / `zuraffa_purchase_android.dart` | Android Play Billing adapter offline | `AndroidPurchaseException`, `ZuraffaPurchaseAndroid`, `createAndroidPurchaseStore`, `playPeriod`, `playPurchaseParam`, `createAndroidPurchaseModule` | `playPeriod` & `playPurchaseParam` mapping; module composition; `AndroidPurchaseException` | PASS |
| REQ-10 | `zuraffa_purchase_ios`, `zuraffa_purchase_macos` | iOS & macOS StoreKit adapters offline | `IosPurchaseException`, `ZuraffaPurchaseIos`, `createIosPurchaseStore`, `createIosPurchaseModule`, `storekitPeriod`, `storekitPurchaseParam`, `storekitRequiresPurchaseId`, `MacosPurchaseException`, `ZuraffaPurchaseMacos`, `createMacosPurchaseStore`, `createMacosPurchaseModule` (and macOS `storekitPeriod`, `storekitPurchaseParam`, `storekitRequiresPurchaseId`) | StoreKit period/param/requiresPurchaseId parity across iOS & macOS; module creation & exceptions | PASS |

### REQ-01: Existing Purchase Flow & `PurchaseModule` Composition

- **Package & Barrel(s)**: `zuraffa_purchase` — `package:zuraffa_purchase/zuraffa_purchase.dart`
- **Target Example File(s)**: `packages/zuraffa_purchase/example/lib/main.dart`, `packages/zuraffa_purchase/example/test/purchase_flow_test.dart`
- **Public Surface Covered**: `CatalogProduct`, `PurchaseException`, `PurchaseIntent`, `PurchaseModule`, `PurchaseOutcome`, `PurchasePort`, `PurchaseService`, `PurchaseStatus`
- **Scenario to Implement**: Run the existing `purchase_flow_test.dart` and verify `PurchaseModule(store: ...)` and `PurchaseModule(port: ...)` driving product catalog load, `PurchaseIntent` purchase, finish, restore, and `PurchaseException` reporting across every `PurchaseStatus`.
- **Assertions Required**:
  - `purchase_flow_test.dart` passes under `flutter test --concurrency=2`.
  - `PurchaseModule` accepts both `store:` and `port:` constructors cleanly, with optional `now:` and `billingPeriods:`.
  - `PurchaseOutcome` reflects the exact `PurchaseStatus` transition.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Check `packages/zuraffa_purchase/example/pubspec.yaml` drift: `zuraffa_core: ^8.0.0-dev.51` vs `8.0.0-dev.66` and `sdk: ^3.14.0` vs `^3.13.0`.
  - Passing neither `store` nor `port` to `PurchaseModule` must produce deterministic `PurchaseNotWired` behavior rather than a null dereference.

### REQ-02: Entitlement Document, Patches, Projection & Companions

- **Package & Barrel(s)**: `zuraffa_purchase` — `package:zuraffa_purchase/zuraffa_purchase.dart`
- **Target Example File(s)**: `packages/zuraffa_purchase/example/test/example_verification_test.dart`
- **Public Surface Covered**: `EntitlementField`, `EntitlementLeaf`, `EntitlementPatch`, `GrantEntitlement`, `RevokeEntitlement`, `ExpireEntitlement`, `RestoreEntitlements`, `EntitlementEntry`, `EntitlementDocument`, `EntitlementDocumentDomain`, `emptyEntitlementDocument`, `EntitlementLeafHandle`, `EntitlementProjection` (plus Zorphy companions for `EntitlementDocument`, `EntitlementEntry`)
- **Scenario to Implement**: Start from `emptyEntitlementDocument`, apply `GrantEntitlement`, `ExpireEntitlement`, `RestoreEntitlements`, and `RevokeEntitlement` patches (exercising `EntitlementField`, `EntitlementLeaf`, `EntitlementLeafHandle`, `EntitlementEntry`, and `EntitlementDocumentDomain`), project through `EntitlementProjection`, and round-trip Zorphy `EntitlementDocument` / `EntitlementEntry` through JSON/wire.
- **Assertions Required**:
  - Every sealed `EntitlementPatch` variant updates only its targeted entitlement leaf and preserves monotonicity/timestamps.
  - `EntitlementProjection` matches the active entitlements in `EntitlementDocument`.
  - Wire round-trip preserves exact equality and companion `Patch`/`copyWith` behavior.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Applying `ExpireEntitlement` or `RevokeEntitlement` to an unknown product ID must be a safe no-op or typed rejection, never throwing.
  - Clearing nullable expiration timestamps via `copyWith`/patch must not leave stale dates behind.

### REQ-03: Legacy Purchase Migration & Zorphy Companion

- **Package & Barrel(s)**: `zuraffa_purchase` — `package:zuraffa_purchase/zuraffa_purchase.dart`
- **Target Example File(s)**: `packages/zuraffa_purchase/example/test/example_verification_test.dart`
- **Public Surface Covered**: `LegacyPurchaseResult`, `LegacyPurchaseResultDomain` (plus Zorphy companions for `LegacyPurchaseResult`)
- **Scenario to Implement**: Construct `LegacyPurchaseResult` instances covering active, expired, cancelled, and missing-receipt edge cases; exercise `LegacyPurchaseResultDomain` conversion/validation helpers and JSON/wire round-trip.
- **Assertions Required**:
  - Every legacy result converts deterministically without losing product or transaction identifiers.
  - Wire round-trip preserves nullable receipt/metadata fields accurately.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Malformed or incomplete legacy JSON payloads must surface typed validation failures instead of raw cast errors.

### REQ-04: Mock, Scripted & Unwired Purchase Doubles

- **Package & Barrel(s)**: `zuraffa_purchase` — `package:zuraffa_purchase/zuraffa_purchase.dart`
- **Target Example File(s)**: `packages/zuraffa_purchase/example/test/example_verification_test.dart`
- **Public Surface Covered**: `MockPurchaseScenario`, `MockPurchaseStore`, `UnwiredPurchasePort`, `PurchaseNotWired`, `RecordingStoreApi`, `ScriptedPurchasePort`
- **Scenario to Implement**: Drive `MockPurchaseStore` through every `MockPurchaseScenario` enum value; assert recorded calls on `RecordingStoreApi`; script mixed success/pending/error responses with `ScriptedPurchasePort`; invoke every operation on `UnwiredPurchasePort` and assert `PurchaseNotWired`.
- **Assertions Required**:
  - Every `MockPurchaseScenario` produces its documented status/exception deterministically.
  - `RecordingStoreApi` records product queries, purchases, finishes, and restores in exact call order.
  - `UnwiredPurchasePort` fails loudly with `PurchaseNotWired` on every method.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Exhausting `ScriptedPurchasePort`'s queue must fail loudly with a clear error rather than hanging.

### REQ-05: Purchase Journal, Ledger, Storage Seams & Snapshot

- **Package & Barrel(s)**: `zuraffa_purchase` — `package:zuraffa_purchase/zuraffa_purchase.dart`
- **Target Example File(s)**: `packages/zuraffa_purchase/example/test/example_verification_test.dart`
- **Public Surface Covered**: `PurchaseJournalStorage`, `InMemoryPurchaseJournalStorage`, `FilePurchaseJournalStorage`, `PurchaseJournal`, `PurchaseLedger`, `PurchaseJournalSnapshot` (plus Zorphy companions for `PurchaseJournalSnapshot`)
- **Scenario to Implement**: Append purchase/entitlement events into `PurchaseJournal` and `PurchaseLedger` backed by both `InMemoryPurchaseJournalStorage` and `FilePurchaseJournalStorage` (in a temp dir); take a `PurchaseJournalSnapshot`, round-trip it through JSON/wire, and instantiate a fresh `FilePurchaseJournalStorage` on the same path to confirm durable replay matches the original state.
- **Assertions Required**:
  - Replaying journal events produces the exact `EntitlementDocument` / `PurchaseJournalSnapshot` state.
  - Fresh `FilePurchaseJournalStorage` instance loads previously persisted snapshot cleanly after restart.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Corrupted JSON snapshot on disk must not crash silently or lose existing data without surfacing a typed failure.
  - Duplicate event IDs replayed into `PurchaseLedger` must be idempotent.

### REQ-06: UI Screen Projection, Telemetry & PII Safety Assertions

- **Package & Barrel(s)**: `zuraffa_purchase` — `package:zuraffa_purchase/zuraffa_purchase.dart`
- **Target Example File(s)**: `packages/zuraffa_purchase/example/test/example_verification_test.dart`
- **Public Surface Covered**: `PurchaseUiEntitlementLeaf`, `PurchaseUiScreenDocument`, `PurchaseTelemetryEvent`, `PurchaseTelemetryProjection`, `PurchaseTelemetrySafety`, `PurchaseUiScreenSafety`, `assertNoSensitiveFields` (plus Zorphy companions for `PurchaseUiEntitlementLeaf`, `PurchaseUiScreenDocument`, `PurchaseTelemetryEvent`)
- **Scenario to Implement**: Project an `EntitlementDocument` into `PurchaseUiScreenDocument` (containing `PurchaseUiEntitlementLeaf` items) and into `PurchaseTelemetryEvent` via `PurchaseTelemetryProjection`. Run `PurchaseTelemetrySafety`, `PurchaseUiScreenSafety`, and `assertNoSensitiveFields` on both safe projections (must pass) and synthetic maps containing forbidden receipt/token/email keys (must throw/reject).
- **Assertions Required**:
  - Valid UI and telemetry projections pass safety checks and round-trip through JSON/wire cleanly.
  - `assertNoSensitiveFields` rejects forbidden PII/receipt field names loudly.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Nested maps inside telemetry payloads containing sensitive keys (e.g. `receipt`, `token`, `email`) must also be caught by `assertNoSensitiveFields`.

### REQ-07: Store Adapter, Subscription Bridge, IAP Client, Helpers & Event Queue

- **Package & Barrel(s)**: `zuraffa_purchase` — `package:zuraffa_purchase/zuraffa_purchase.dart`
- **Target Example File(s)**: `packages/zuraffa_purchase/example/test/example_verification_test.dart`
- **Public Surface Covered**: `PurchaseStoreAdapter`, `PurchaseSubscriptionStore`, `StoreApiPurchasePort`, `InAppPurchaseStoreClient`, `InAppPurchaseStoreApi`, `StorePeriodResolver`, `StorePurchaseParamBuilder`, `StoreErrorFactory`, `storePeriodDuration`, `StoreEvent`, `PendingStoreEvent`, `StoreEventQueue`
- **Scenario to Implement**: Compose `PurchaseStoreAdapter` and `PurchaseSubscriptionStore` (bridging to `zuraffa_subscriptions`'s `SubscriptionStorePort` with injected `now` clock); drive `StoreApiPurchasePort` over a fake `StoreApi`; instantiate `InAppPurchaseStoreClient` / `InAppPurchaseStoreApi` with fake hooks; exercise `StorePeriodResolver`, `storePeriodDuration`, `StorePurchaseParamBuilder`, and `StoreErrorFactory`; enqueue, drain, retry, and acknowledge `StoreEvent` / `PendingStoreEvent` entries inside `StoreEventQueue`.
- **Assertions Required**:
  - `PurchaseSubscriptionStore` maps store transactions into valid `SubscriptionStorePort` purchases and entitlements using the injectable clock when purchase date is absent.
  - `storePeriodDuration` and `StorePeriodResolver` return expected `Duration` values for monthly/yearly/weekly/unknown periods.
  - `StoreEventQueue` preserves FIFO ordering, avoids dropping unacknowledged `PendingStoreEvent` items, and deduplicates processed events.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify `StoreErrorFactory` maps unknown store errors into typed `PurchaseException` with original message/code preserved.
  - Check `InAppPurchaseStoreClient` can be constructed in headless tests without triggering missing-platform plugin crashes.

### REQ-08: Platform Interface Store Contract & Registry

- **Package & Barrel(s)**: `zuraffa_purchase_platform_interface` — `package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart`
- **Target Example File(s)**: `packages/zuraffa_purchase_platform_interface/example/bin/zuraffa_purchase_platform_interface_example.dart`
- **Public Surface Covered**: `StoreApi`, `StoreProduct`, `StoreTransactionStatus`, `StorePurchaseRequest`, `StoreTransaction`, `StoreClient`, `ZuraffaPurchasePlatform`, `zuraffaPurchasePlatformRegistry`
- **Scenario to Implement**: Implement an offline fake `StoreClient` and `StoreApi` using `StoreProduct`, `StorePurchaseRequest`, `StoreTransaction`, and every `StoreTransactionStatus` value; register and reset a fake `ZuraffaPurchasePlatform` in `zuraffaPurchasePlatformRegistry`.
- **Assertions Required**:
  - Every `StoreTransactionStatus` case is exercised through the fake `StoreApi`/`StoreClient`.
  - `zuraffaPurchasePlatformRegistry` resolves the registered platform and restores cleanly on reset.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Confirm `zuraffa_purchase_platform_interface` has zero `package:flutter` imports and compiles cleanly in pure Dart.

### REQ-09: Android Play Billing Adapter Offline Verification

- **Package & Barrel(s)**: `zuraffa_purchase_android` — `package:zuraffa_purchase_android/zuraffa_purchase_android.dart`
- **Target Example File(s)**: `packages/zuraffa_purchase_android/example/test/example_verification_test.dart`
- **Public Surface Covered**: `AndroidPurchaseException`, `ZuraffaPurchaseAndroid`, `createAndroidPurchaseStore`, `playPeriod`, `playPurchaseParam`, `createAndroidPurchaseModule`
- **Scenario to Implement**: Exercise `playPeriod` across ISO-8601 Play Billing period strings (and unknown strings), build purchase params via `playPurchaseParam`, construct `AndroidPurchaseException`, call `ZuraffaPurchaseAndroid.registerWith()` on a headless test binding, and instantiate `createAndroidPurchaseStore` / `createAndroidPurchaseModule` over a fake client/api.
- **Assertions Required**:
  - `playPeriod` resolves valid Play durations (`P1W`, `P1M`, `P1Y`, etc.) and handles unknown strings deterministically.
  - `playPurchaseParam` populates product ID and offer/account fields correctly.
  - `createAndroidPurchaseModule` returns a usable `PurchaseModule` without hitting real Play Billing.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify `playPeriod` on malformed/empty period strings does not throw an uncaught `FormatException`.
  - Confirm `example/pubspec.yaml` declares `publish_to: none` and `path: ../`.

### REQ-10: iOS & macOS StoreKit Adapters Offline Verification

- **Package & Barrel(s)**: `zuraffa_purchase_ios` — `package:zuraffa_purchase_ios/zuraffa_purchase_ios.dart`; `zuraffa_purchase_macos` — `package:zuraffa_purchase_macos/zuraffa_purchase_macos.dart`
- **Target Example File(s)**: `packages/zuraffa_purchase_ios/example/test/example_verification_test.dart`, `packages/zuraffa_purchase_macos/example/test/example_verification_test.dart`
- **Public Surface Covered**: `IosPurchaseException`, `ZuraffaPurchaseIos`, `createIosPurchaseStore`, `createIosPurchaseModule`, `storekitPeriod`, `storekitPurchaseParam`, `storekitRequiresPurchaseId`, `MacosPurchaseException`, `ZuraffaPurchaseMacos`, `createMacosPurchaseStore`, `createMacosPurchaseModule`, `storekitPeriod` (macOS), `storekitPurchaseParam` (macOS), `storekitRequiresPurchaseId` (macOS)
- **Scenario to Implement**: In each adapter's `example/` test, exercise `storekitPeriod`, `storekitPurchaseParam`, `storekitRequiresPurchaseId`, typed `*PurchaseException`, `registerWith()`, and `create*PurchaseStore` / `create*PurchaseModule` over fake clients/APIs. Cross-check parity between iOS and macOS helpers.
- **Assertions Required**:
  - `storekitPeriod`, `storekitPurchaseParam`, and `storekitRequiresPurchaseId` produce consistent values for identical StoreKit inputs on both iOS and macOS.
  - Both `createIosPurchaseModule` and `createMacosPurchaseModule` compose cleanly offline without requiring `SKTestSession`.
  - Both sibling `example/pubspec.yaml` files declare `publish_to: none` and `path: ../`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Watch for drift between duplicated `storekit*` helpers in `_ios` and `_macos` (both should stay byte-for-byte consistent in behavior).
  - Verify `storekitRequiresPurchaseId` handles empty/missing IDs safely.

## 5. Public API Coverage Accounting

| Package | Barrel | Total Symbols | Primary Symbols | Zorphy Companions (Parents) | Covered by REQs | Unaccounted |
| ------- | ------ | ------------- | --------------- | --------------------------- | --------------- | ----------- |
| `zuraffa_purchase` | `zuraffa_purchase.dart` | `82` | `54` | `28` (`7`: `EntitlementDocument`, `EntitlementEntry`, `LegacyPurchaseResult`, `PurchaseJournalSnapshot`, `PurchaseTelemetryEvent`, `PurchaseUiEntitlementLeaf`, `PurchaseUiScreenDocument`) | `REQ-01..REQ-07` | `0` |
| `zuraffa_purchase_platform_interface` | `zuraffa_purchase_platform_interface.dart` | `8` | `8` | `0` (`0`) | `REQ-08` | `0` |
| `zuraffa_purchase_android` | `zuraffa_purchase_android.dart` | `6` | `6` | `0` (`0`) | `REQ-09` | `0` |
| `zuraffa_purchase_ios` | `zuraffa_purchase_ios.dart` | `7` | `7` | `0` (`0`) | `REQ-10` | `0` |
| `zuraffa_purchase_macos` | `zuraffa_purchase_macos.dart` | `7` | `7` | `0` (`0`) | `REQ-10` | `0` |

## 6. Gap & Workaround Log

Appended in real time by `package-example-build` whenever a real package or ecosystem misfire is discovered and filed via `/oracle-create-issue`.

| Req ID | Owning Repo | Misfire Summary | Issue (`/oracle-create-issue`) | Workaround / Status |
| ------ | ----------- | --------------- | ------------------------------ | ------------------- |
| REQ-07 | `arrrrny/zuraffa_purchase` | `PurchaseStoreAdapter.now` and `PurchaseSubscriptionStore.now` are accepted & documented as fallback clock but never read | https://github.com/arrrrny/zuraffa_purchase/issues/72 | `WORKAROUND(unused-now-clock)` in `packages/zuraffa_purchase/example/test/example_verification_test.dart`; `.workarounds/unused-now-clock/workaround.md` |
| Workspace | `arrrrny/zuraffa_purchase` | Pre-existing `unnecessary_import` in `packages/zuraffa_purchase/test/v8/purchase_journal_test.dart:4:8` against `zuraffa_core 8.0.0-dev.68` breaks root `dart analyze --fatal-infos` | https://github.com/arrrrny/zuraffa_purchase/issues/73 | Unchanged (`test/` out of scope for example build) |
