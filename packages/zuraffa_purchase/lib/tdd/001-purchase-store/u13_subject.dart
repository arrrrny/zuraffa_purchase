// GENERATED STUB — `zfa tdd gen U13` (spec 044-test-tdd-generation
// + issue #1259 contract derivation).
//
// behavior_id: U13
// source_criterion: FR-013, CompositionRoot.purchaseModule
// description: The composition root `purchaseModule` MUST expose the family's
//
// v8 MIGRATION (issue #11): the composition root is the `PurchaseModule`
// (`ZfaModule`), not a GetIt service locator.
//
// The subject name is derived from the behavior id and is deliberately
// snake_cased — the generator KNOWS the name it emits, so the lint its
// shape provably trips is suppressed here rather than renaming the
// contract surface (issue #1035).
// ignore_for_file: non_constant_identifier_names
library;

import 'package:zuraffa_purchase/zuraffa_purchase.dart';

/// Subject for behavior U13 — the composition root exposes the family.
PurchaseModule subject_u13({PurchasePort? port, StoreApi? store}) =>
    PurchaseModule(port: port, store: store);
