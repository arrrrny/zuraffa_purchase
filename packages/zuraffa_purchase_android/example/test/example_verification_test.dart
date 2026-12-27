import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart' as iap;
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase_android/zuraffa_purchase_android.dart';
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
        title: 'Android $id',
        description: 'Play Billing offline product',
        priceMicros: 4990000,
        currency: 'USD',
        period: 'P1M',
      ),
  ];

  @override
  Future<void> startPurchase(StorePurchaseRequest request) async {
    _controller.add([
      StoreTransaction(
        transactionId: 'android-tx-1',
        productId: request.productId,
        status: StoreTransactionStatus.purchased,
        purchasedAt: 1700000000000,
        needsFinish: true,
      ),
    ]);
  }

  @override
  Future<void> restore({String? applicationUserName}) async {}

  @override
  Future<void> complete(String transactionId) async {}

  Future<void> close() => _controller.close();
}

GooglePlayProductDetails _playSub(String billingPeriod) =>
    GooglePlayProductDetails.fromProductDetails(
      ProductDetailsWrapper(
        description: 'Android plan',
        name: 'Pro',
        productId: 'pro.monthly',
        productType: ProductType.subs,
        title: 'Pro Monthly',
        subscriptionOfferDetails: [
          SubscriptionOfferDetailsWrapper(
            basePlanId: 'base',
            offerTags: const [],
            offerIdToken: 'offer-token',
            pricingPhases: [
              const PricingPhaseWrapper(
                billingCycleCount: 1,
                billingPeriod: 'P7D',
                formattedPrice: '0',
                priceAmountMicros: 0,
                priceCurrencyCode: 'USD',
                recurrenceMode: RecurrenceMode.nonRecurring,
              ),
              PricingPhaseWrapper(
                billingCycleCount: 1,
                billingPeriod: billingPeriod,
                formattedPrice: r'$4.99',
                priceAmountMicros: 4990000,
                priceCurrencyCode: 'USD',
                recurrenceMode: RecurrenceMode.infiniteRecurring,
              ),
            ],
          ),
        ],
      ),
    ).single;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(zuraffaPurchasePlatformRegistry.resetForTesting);

  test('REQ-09: Android Play Billing adapter offline verification', () async {
    // playPeriod extracts the recurring phase and handles non-Play/empty safely.
    expect(playPeriod(_playSub('P1W')), 'P1W');
    expect(playPeriod(_playSub('P1M')), 'P1M');
    expect(playPeriod(_playSub('P1Y')), 'P1Y');
    expect(
      playPeriod(
        iap.ProductDetails(
          id: 'plain',
          title: 'Plain',
          description: 'desc',
          price: r'$1',
          rawPrice: 1,
          currencyCode: 'USD',
        ),
      ),
      isNull,
    );

    // playPurchaseParam builds plain and replacement params.
    final product = _playSub('P1M');
    final plainParam = playPurchaseParam(
      request: const StorePurchaseRequest(
        productId: 'pro.monthly',
        appAccountId: 'user-1',
      ),
      product: product,
      oldPurchase: null,
    );
    expect(plainParam.applicationUserName, 'user-1');

    final oldPurchase = GooglePlayPurchaseDetails(
      purchaseID: 'old-tx',
      productID: 'pro.monthly',
      verificationData: iap.PurchaseVerificationData(
        localVerificationData: 'local',
        serverVerificationData: 'server',
        source: 'play',
      ),
      transactionDate: '1700000000000',
      status: iap.PurchaseStatus.purchased,
      billingClientPurchase: const PurchaseWrapper(
        orderId: 'old-tx',
        packageName: 'dev.zuzu.example',
        purchaseTime: 1700000000000,
        purchaseToken: 'token',
        signature: 'sig',
        products: ['pro.monthly'],
        isAutoRenewing: true,
        originalJson: '{}',
        isAcknowledged: false,
        purchaseState: PurchaseStateWrapper.purchased,
      ),
    );
    final changeParam = playPurchaseParam(
      request: const StorePurchaseRequest(
        productId: 'pro.monthly',
        oldPurchaseId: 'old-tx',
      ),
      product: product,
      oldPurchase: oldPurchase,
    );
    expect(changeParam, isA<GooglePlayPurchaseParam>());

    // AndroidPurchaseException taxonomy.
    final recoverable = AndroidPurchaseException.fromError(
      iap.IAPError(source: 'play', code: 'channel-error', message: 'retry me'),
    );
    expect(recoverable, isA<AndroidPurchaseException>());
    expect(recoverable.recoverable, isTrue);
    expect(
      AndroidPurchaseException.fromNative('fatal', 'no retry').recoverable,
      isFalse,
    );

    // Register platform & compose offline store + module.
    ZuraffaPurchaseAndroid.registerWith();
    expect(zuraffaPurchasePlatformRegistry.port, isA<ZuraffaPurchaseAndroid>());

    final fakeClient = _FakeStoreClient();
    addTearDown(fakeClient.close);
    final store = createAndroidPurchaseStore(client: fakeClient);
    final module = createAndroidPurchaseModule(store: store);
    final products = await module.service.products([
      'pro.monthly',
    ], ZfaContext.root());
    expect(products.getOrElse(() => const []).single.id, 'pro.monthly');
    await module.stop();

    stdout.writeln('[PASS] REQ-09: Android Play Billing adapter offline');
    stdout.writeln('ALL CHECKS PASSED');
  });
}
