import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart' as iap;
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_wrappers.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase/zuraffa_purchase.dart' show PurchaseException;
import 'package:zuraffa_purchase_macos/zuraffa_purchase_macos.dart';
import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

final class _FakeStoreClient extends StoreClient {
  final StreamController<List<StoreTransaction>> _controller =
      StreamController<List<StoreTransaction>>.broadcast();

  @override
  Stream<List<StoreTransaction>> get transactionStream => _controller.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<StoreProduct>> queryProducts(Set<String> productIds) async => [
    for (final id in productIds)
      StoreProduct(
        id: id,
        title: 'macOS $id',
        description: 'StoreKit offline product',
        priceMicros: 4990000,
        currency: 'USD',
        period: 'P1M',
      ),
  ];

  @override
  Future<void> startPurchase(StorePurchaseRequest request) async {}

  @override
  Future<void> restore({String? applicationUserName}) async {}

  @override
  Future<void> complete(String transactionId) async {}

  Future<void> close() => _controller.close();
}

AppStoreProductDetails _storekitSub(
  SKProductSubscriptionPeriodWrapper? period,
) => AppStoreProductDetails(
  id: 'pro.monthly',
  title: 'Pro Monthly',
  description: 'StoreKit plan',
  price: r'$4.99',
  rawPrice: 4.99,
  currencyCode: 'USD',
  currencySymbol: r'$',
  skProduct: SKProductWrapper(
    productIdentifier: 'pro.monthly',
    localizedTitle: 'Pro Monthly',
    localizedDescription: 'StoreKit plan',
    priceLocale: SKPriceLocaleWrapper(
      currencySymbol: r'$',
      currencyCode: 'USD',
      countryCode: 'US',
    ),
    price: '4.99',
    subscriptionPeriod: period,
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(zuraffaPurchasePlatformRegistry.resetForTesting);

  test('REQ-10 (macOS): StoreKit adapter offline verification', () async {
    expect(
      storekitPeriod(
        _storekitSub(
          SKProductSubscriptionPeriodWrapper(
            numberOfUnits: 1,
            unit: SKSubscriptionPeriodUnit.month,
          ),
        ),
      ),
      'P1M',
    );
    expect(
      storekitPeriod(
        _storekitSub(
          SKProductSubscriptionPeriodWrapper(
            numberOfUnits: 1,
            unit: SKSubscriptionPeriodUnit.year,
          ),
        ),
      ),
      'P1Y',
    );
    expect(storekitPeriod(_storekitSub(null)), isNull);

    final product = _storekitSub(null);
    final param = storekitPurchaseParam(
      request: const StorePurchaseRequest(
        productId: 'pro.monthly',
        appAccountId: 'user-1',
      ),
      product: product,
      oldPurchase: null,
    );
    expect(param.applicationUserName, 'user-1');

    final details = iap.PurchaseDetails(
      purchaseID: 'macos-tx-1',
      productID: 'pro.monthly',
      verificationData: iap.PurchaseVerificationData(
        localVerificationData: 'local',
        serverVerificationData: 'server',
        source: 'storekit',
      ),
      transactionDate: '1700000000000',
      status: iap.PurchaseStatus.purchased,
    );
    expect(
      () => storekitPurchaseParam(
        request: const StorePurchaseRequest(
          productId: 'pro.monthly',
          oldPurchaseId: 'macos-tx-1',
        ),
        product: product,
        oldPurchase: details,
      ),
      throwsA(
        isA<PurchaseException>().having(
          (e) => e.code,
          'code',
          'plan_change_unsupported',
        ),
      ),
    );
    // Assert the passthrough value, not just its type.
    expect(
      storekitRequiresPurchaseId(details),
      InAppPurchaseStoreKitPlatform.isStoreKit2Enabled,
    );

    // MacosPurchaseException taxonomy.
    final recoverable = MacosPurchaseException.fromError(
      iap.IAPError(
        source: 'storekit',
        code: 'storekit_no_response',
        message: 'retry me',
      ),
    );
    expect(recoverable, isA<MacosPurchaseException>());
    expect(recoverable.recoverable, isTrue);
    expect(
      MacosPurchaseException.fromNative('fatal', 'no retry').recoverable,
      isFalse,
    );

    ZuraffaPurchaseMacos.registerWith();
    expect(zuraffaPurchasePlatformRegistry.port, isA<ZuraffaPurchaseMacos>());

    final fakeClient = _FakeStoreClient();
    addTearDown(fakeClient.close);
    final store = createMacosPurchaseStore(client: fakeClient);
    final module = createMacosPurchaseModule(store: store);
    final products = await module.service.products([
      'pro.monthly',
    ], ZfaContext.root());
    expect(products.getOrElse(() => const []).single.id, 'pro.monthly');
    await module.stop();

    stdout.writeln('[PASS] REQ-10 (macOS): StoreKit adapter offline');
    stdout.writeln('ALL CHECKS PASSED');
  });
}
