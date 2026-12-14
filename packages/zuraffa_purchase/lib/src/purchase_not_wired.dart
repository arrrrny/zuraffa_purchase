/// The typed failure raised while no store is composed into the module.
///
/// It lives in its own library so the port can raise it without importing
/// the module that composes the port — that module re-exports it, so the
/// public API of the package is unchanged.
class PurchaseNotWired implements Exception {
  const PurchaseNotWired();

  @override
  String toString() =>
      'PurchaseNotWired: no store was registered — compose a PurchaseModule '
      'with a store before using the port.';
}
