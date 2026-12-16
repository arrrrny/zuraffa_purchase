import 'dart:io';

import 'package:flutter/services.dart';

/// Appends one line to dart-diagnostics.log next to the native harness log.
void diagnose(String line) {
  try {
    File('${Directory.systemTemp.path}/dart-diagnostics.log')
        .writeAsStringSync('${DateTime.now()} $line\n', mode: FileMode.append);
  } on FileSystemException {
    // Diagnostics only.
  }
}

/// One transaction as the StoreKit test session reports it.
class StoreKitTransaction {
  final int identifier;
  final String productId;
  final String state;

  /// The store is holding this transaction for Ask to Buy approval.
  final bool pendingAskToBuy;

  /// The transaction has a purchase issue to resolve (interrupted purchase,
  /// billing retry).
  final bool purchaseIssue;

  const StoreKitTransaction({
    required this.identifier,
    required this.productId,
    required this.state,
    this.pendingAskToBuy = false,
    this.purchaseIssue = false,
  });

  factory StoreKitTransaction.fromMap(Map<Object?, Object?> map) =>
      StoreKitTransaction(
        identifier: (map['identifier'] as num).toInt(),
        productId: map['productId'] as String? ?? '',
        state: map['state'] as String? ?? '',
        pendingAskToBuy: map['pendingAskToBuy'] == true,
        purchaseIssue: map['purchaseIssue'] == true,
      );

  @override
  String toString() =>
      '#$identifier $productId $state'
      '${pendingAskToBuy ? ' ask-to-buy' : ''}'
      '${purchaseIssue ? ' issue' : ''}';
}

/// The native StoreKit test-session controls the verification relies on.
///
/// The native half (ios/Runner/AppDelegate.swift and
/// macos/Runner/MainFlutterWindow.swift, owned by RunnerTests.swift)
/// wraps Apple's `SKTestSession`, which
/// turns the app's store into a local, account-free StoreKit sandbox:
/// Ask to Buy makes a purchase pend, approving it completes the purchase,
/// and the transaction list is the store's own ledger.
///
/// On a platform with no harness (Android, a host without the framework
/// linked) every call is a no-op and [start] answers false, so the
/// verification records the flow as unavailable instead of hanging.
class StoreKitHarness {
  static const String channelName = 'dev.zuzu.purchase_example/storekit';
  static const MethodChannel _channel = MethodChannel(channelName);

  bool _available = false;

  bool get available => _available;

  /// Hands [storekitJson] to the native test host and waits for it to create
  /// the StoreKit session. Answers false when no XCTest host is running (a
  /// plain app launch) or the host does not answer within [timeout].
  Future<bool> start(
    String storekitJson, {
    Duration timeout = const Duration(minutes: 2),
  }) async {
    try {
      _available =
          await _channel.invokeMethod<bool>('start', {
            'storekit': storekitJson,
            'timeoutMs': timeout.inMilliseconds,
          }) ??
          false;
    } on MissingPluginException {
      _available = false;
    } on PlatformException {
      _available = false;
    }
    return _available;
  }

  /// The phase the XCTest host was launched for (`first` / `relaunch`), or
  /// null outside a test host.
  Future<String?> phase() async {
    try {
      return await _channel.invokeMethod<String>('phase');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Reports one verification line to the XCTest host, which asserts on the
  /// summary.
  Future<void> record(String line) async {
    diagnose('record $line');
    try {
      await _channel.invokeMethod<void>('record', {'line': line});
    } on MissingPluginException {
      // No host to report to.
    } on PlatformException {
      // The line is already on the console; a lost record is not fatal.
    }
  }

  Future<void> setAskToBuy(bool enabled) =>
      _invoke('setAskToBuy', {'enabled': enabled});

  Future<void> setInterruptedPurchases(bool enabled) =>
      _invoke('setInterruptedPurchases', {'enabled': enabled});

  Future<void> setFailTransactions(bool enabled, {String? errorCode}) =>
      _invoke('setFailTransactions', {
        'enabled': enabled,
        'errorCode': errorCode,
      });

  Future<void> clearTransactions() => _invoke('clearTransactions', {});

  Future<void> reset() => _invoke('reset', {});

  Future<void> approve(int identifier) =>
      _invoke('approve', {'identifier': identifier});

  Future<void> decline(int identifier) =>
      _invoke('decline', {'identifier': identifier});

  Future<List<StoreKitTransaction>> allTransactions() async {
    if (!_available) return const [];
    try {
      final rows = await _channel.invokeListMethod<Object?>('allTransactions');
      return [
        for (final row in rows ?? const <Object?>[])
          if (row is Map)
            StoreKitTransaction.fromMap(Map<Object?, Object?>.from(row)),
      ];
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<void> _invoke(String method, Map<String, Object?> arguments) async {
    if (!_available) {
      diagnose('invoke $method skipped (unavailable)');
      return;
    }
    diagnose('invoke $method $arguments');
    try {
      await _channel.invokeMethod<void>(method, arguments);
      diagnose('invoke $method returned');
    } on MissingPluginException {
      diagnose('invoke $method missing plugin');
      // The harness went away with its engine: nothing to control anymore.
    } on PlatformException catch (error) {
      diagnose('invoke $method platform error $error');
      // A control the session refused is reported by the flow's own
      // outcome; the harness never turns it into a crash.
    }
  }
}
