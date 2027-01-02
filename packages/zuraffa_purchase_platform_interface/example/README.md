# zuraffa_purchase_platform_interface example

Offline pure-Dart runnable example verifying the `zuraffa_purchase_platform_interface` store contract and platform registry (`REQ-08`).

## Setup & Run

```bash
cd packages/zuraffa_purchase_platform_interface/example
dart analyze --fatal-infos
dart run bin/zuraffa_purchase_platform_interface_example.dart
```

(Resolved via the root workspace `pubspec.yaml`; run `flutter pub get` from the repository root first if needed.)

## Coverage Table

| Requirement | Public Surface | Assertions |
| ----------- | -------------- | ---------- |
| `REQ-08` | `StoreApi`, `StoreProduct`, `StoreTransactionStatus`, `StorePurchaseRequest`, `StoreTransaction`, `StoreClient`, `ZuraffaPurchasePlatform`, `zuraffaPurchasePlatformRegistry` | Pure-Dart check (no `package:flutter` imports in `lib/`), unregistered default throws `UnsupportedError`, `verifyToken` rejects foreign objects, register/lookup/reset lifecycle, fake `StoreClient` / `StoreApi` covering every `StoreTransactionStatus` |
