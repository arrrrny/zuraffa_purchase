/// The typed failure raised while no store is wired into the module.
///
/// It lives in its own library so the port can raise it without importing
/// the composition root — the composition root re-exports it, so the public
/// API of the package is unchanged.
class PurchaseNotWired implements Exception {
  const PurchaseNotWired();

  @override
  String toString() =>
      'PurchaseNotWired: no store was wired — build the module with a '
      'platform adapter (createAndroidPurchaseModule, '
      'createIosPurchaseModule, createMacosPurchaseModule) or hand a store '
      'to PurchaseModule before using the port.';
}
