import 'package:test/test.dart';
import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

final class _FakePurchasePlatform implements ZuraffaPurchasePlatform {
  int disposed = 0;

  @override
  StoreApi createStore({
    Duration purchaseTimeout = const Duration(minutes: 2),
    Duration restoreQuietPeriod = const Duration(seconds: 2),
    Duration restoreTimeout = const Duration(minutes: 1),
    String? restoreAccountId,
  }) => throw UnimplementedError('the fake is never asked for a store');

  @override
  Future<void> dispose() async {
    disposed++;
  }
}

void main() {
  tearDown(() => zuraffaPurchasePlatformRegistry.resetForTesting());

  test('the registry binds a registered platform and resets', () async {
    final fake = _FakePurchasePlatform();
    zuraffaPurchasePlatformRegistry.register(fake);

    expect(zuraffaPurchasePlatformRegistry.port, same(fake));

    await zuraffaPurchasePlatformRegistry.resetForTesting();

    expect(fake.disposed, 1, reason: 'reset releases the registered platform');
    expect(
      () => zuraffaPurchasePlatformRegistry.port.createStore(),
      throwsA(
        isA<UnsupportedError>().having(
          (error) => error.message,
          'message',
          contains('No zuraffa_purchase platform is registered'),
        ),
      ),
    );
  });

  test('verifyToken accepts an implementation of the contract', () {
    final fake = _FakePurchasePlatform();

    expect(ZuraffaPurchasePlatform.verifyToken(fake), same(fake));
  });

  test('verifyToken rejects a port of another family', () {
    expect(
      () => ZuraffaPurchasePlatform.verifyToken(Object()),
      throwsA(
        isA<ArgumentError>().having(
          (error) => error.message,
          'message',
          contains('does not implement ZuraffaPurchasePlatform'),
        ),
      ),
    );
  });
}
