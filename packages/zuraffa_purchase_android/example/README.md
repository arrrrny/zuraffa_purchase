# zuraffa_purchase_android example

Offline verification example for `zuraffa_purchase_android` (`REQ-09`).

## Setup & Run

```bash
cd packages/zuraffa_purchase_android/example
flutter analyze --fatal-infos
flutter test --concurrency=2 test/example_verification_test.dart
```

(Resolved via the root workspace `pubspec.yaml`; run `flutter pub get` from the repository root first if needed.)

## Coverage Table

| Requirement | Public Surface | Assertions |
| ----------- | -------------- | ---------- |
| `REQ-09` | `AndroidPurchaseException`, `ZuraffaPurchaseAndroid`, `createAndroidPurchaseStore`, `playPeriod`, `playPurchaseParam`, `createAndroidPurchaseModule` | `playPeriod` recurring phase extraction (`P1W`, `P1M`, `P1Y`, non-Play `null`), `playPurchaseParam` plain & replacement params, `AndroidPurchaseException` recoverable taxonomy, `registerWith()`, offline `createAndroidPurchaseStore` & `createAndroidPurchaseModule` over fake `StoreClient` |
