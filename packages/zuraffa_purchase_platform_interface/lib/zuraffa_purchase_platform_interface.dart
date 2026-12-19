/// The platform contract for `zuraffa_purchase`'s OS adapters.
///
/// This package is the kernel-facing base of the federated family: it
/// depends on `zuraffa_core` only, holds the [StoreApi] contract the
/// implementations speak, the [StoreClient] transport seam, and the
/// [ZuraffaPurchasePlatform] port every OS implementation registers through.
library;

export 'src/store_api.dart';
export 'src/store_client.dart';
export 'src/zuraffa_purchase_platform.dart';
