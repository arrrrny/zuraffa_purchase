// GENERATED STUB — `zfa tdd gen contract:A18` (issue #1007).
//
// behavior_id: contract:A18
// source_criterion: CompositionRoot.registerPurchaseDependencies
// kind: contract
// target: subject_contract_A18
// description: CompositionRoot.purchaseModule(StoreApi) -> ZfaModule (usecase contract)
//
// CONTRACT SEAM (issue #1007): this file is where the declared contract
// `purchaseModule(StoreApi) -> ZfaModule`
// (usecase contract) gets its implementation. Implement the seam
// below — or wire it to the production method. The paired contract test
// enumerates the contract's cases and stays BLOCKED (never RED) until
// every case is satisfied.
//
// v8 MIGRATION (issue #11): the composition root is no longer a GetIt
// service locator. The kernel's unit is `ZfaModule`, composed by constructor
// injection, so this contract is re-declared against `PurchaseModule`.
//
// zfa:tdd: contract:A18:hand — hand step completed before first red certification (issue #1411)
library;

import 'package:zuraffa_purchase/zuraffa_purchase.dart' as api;

/// The declared contract, wired to the real implementation.
api.PurchaseModule purchaseModule({
  api.StoreApi? store,
  api.PurchasePort? port,
}) => api.PurchaseModule(store: store, port: port);
