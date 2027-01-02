# zuraffa_purchase_ios example

Offline verification example for `zuraffa_purchase_ios` (`REQ-10`, iOS).

## Setup & Run

```bash
cd packages/zuraffa_purchase_ios/example
flutter analyze --fatal-infos
flutter test --concurrency=2 test/example_verification_test.dart
```

(Resolved via the root workspace `pubspec.yaml`; run `flutter pub get` from the repository root first if needed.)

## Coverage Table

| Requirement | Public Surface | Assertions |
| ----------- | -------------- | ---------- |
| `REQ-10` (iOS) | `IosPurchaseException`, `ZuraffaPurchaseIos`, `createIosPurchaseStore`, `createIosPurchaseModule`, `storekitPeriod`, `storekitPurchaseParam`, `storekitRequiresPurchaseId` | `storekitPeriod` (`P1M`, `P1Y`, one-off `null`), `storekitPurchaseParam` plain & replacement refusal (`plan_change_unsupported`), `storekitRequiresPurchaseId`, `IosPurchaseException` recoverable taxonomy, `registerWith()`, offline `createIosPurchaseStore` & `createIosPurchaseModule` over fake `StoreClient` |
