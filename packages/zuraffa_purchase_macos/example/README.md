# zuraffa_purchase_macos example

Offline verification example for `zuraffa_purchase_macos` (`REQ-10`, macOS).

## Setup & Run

```bash
cd packages/zuraffa_purchase_macos/example
flutter analyze --fatal-infos
flutter test --concurrency=2 test/example_verification_test.dart
```

(Resolved via the root workspace `pubspec.yaml`; run `flutter pub get` from the repository root first if needed.)

## Coverage Table

| Requirement | Public Surface | Assertions |
| ----------- | -------------- | ---------- |
| `REQ-10` (macOS) | `MacosPurchaseException`, `ZuraffaPurchaseMacos`, `createMacosPurchaseStore`, `createMacosPurchaseModule`, `storekitPeriod`, `storekitPurchaseParam`, `storekitRequiresPurchaseId` | `storekitPeriod` (`P1M`, `P1Y`, one-off `null`), `storekitPurchaseParam` plain & replacement refusal (`plan_change_unsupported`), `storekitRequiresPurchaseId`, `MacosPurchaseException` recoverable taxonomy, `registerWith()`, offline `createMacosPurchaseStore` & `createMacosPurchaseModule` over fake `StoreClient` |
