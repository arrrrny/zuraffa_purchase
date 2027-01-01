import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_purchase_platform_interface/zuraffa_purchase_platform_interface.dart';

/// The module whose teardown the conformance suite drives: the interface owns
/// no production module, so the test supplies the smallest one that can start
/// and stop in isolation.
final class _TestModule extends ZfaModule {
  int stops = 0;

  @override
  String get id => 'zuraffa_purchase_platform_interface_test';

  @override
  Future<void> stop() async {
    stops++;
  }
}

final class _FakePlatform implements ZuraffaPurchasePlatform {
  @override
  StoreApi createStore({
    Duration purchaseTimeout = const Duration(minutes: 2),
    Duration restoreQuietPeriod = const Duration(seconds: 2),
    Duration restoreTimeout = const Duration(minutes: 1),
    String? restoreAccountId,
  }) => throw UnimplementedError('the fake is never asked for a store');

  @override
  Future<void> dispose() async {}
}

/// The interface's own wiring for [ZfaPlatformConformanceSuite]: how to reach
/// a platform port and how this contract classifies its errors.
final class _Subject implements ZfaPlatformConformanceSubject {
  final _TestModule _module = _TestModule();
  final _FakePlatform _platform = _FakePlatform();

  @override
  String get name => 'zuraffa_purchase_platform_interface';

  @override
  ZfaModule get module => _module;

  @override
  ZfaContext liveContext() => ZfaContext.root();

  @override
  ZfaContext cancelledContext() {
    final token = CancellationToken()..cancel('the caller cancelled');
    return ZfaContext.root(cancellation: token);
  }

  @override
  Future<Result<Object?, AppFailure>> invoke(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Err(abort);
    return Ok<Object?, AppFailure>(
      ZuraffaPurchasePlatform.verifyToken(_platform),
    );
  }

  @override
  Map<Object, String> get platformErrors {
    // The error shapes this pure-Dart interface itself produces, each mapped
    // to the code the mapper assigns: verifyToken rejects a non-platform
    // candidate with ArgumentError, and the default port throws
    // UnsupportedError when no implementation is registered. The mapper's
    // unrecognized-error fallback classifies both as platform_native_error.
    return <Object, String>{
      ArgumentError.value(
        null,
        'candidate',
        'does not implement ZuraffaPurchasePlatform',
      ): 'platform_native_error',
      UnsupportedError('no ZuraffaPurchasePlatform is registered'):
          'platform_native_error',
    };
  }

  @override
  ZfaPlatformPort? registerWith() {
    zuraffaPurchasePlatformRegistry.register(_platform);
    return zuraffaPurchasePlatformRegistry.port;
  }

  @override
  int get liveResourceCount => 0;
}

void main() {
  const harness = ZfaConformanceHarness(
    group: group,
    test: test,
    expectEqual: expect,
    fail: fail,
    addTearDown: addTearDown,
  );

  ZfaPlatformConformanceSuite(harness: harness, subject: _Subject()).run();
}
