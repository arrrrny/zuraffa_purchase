import Flutter
import StoreKit
import UIKit

#if canImport(StoreKitTest)
  import StoreKitTest
#endif

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let storeKitHarness = StoreKitHarness()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    storeKitHarness.register(messenger: engineBridge.applicationRegistrar.messenger())
    StoreKitHarness.diagnose("engine-init")
  }
}

/// Bridges Apple's StoreKit test session to the Dart verification.
///
/// `SKTestSession` only initializes inside an XCTest process, so the session
/// is owned by the RunnerTests host (RunnerTests.swift) and this harness is
/// the Dart side's handle on it: Dart announces the `.storekit` configuration
/// with `start`, the test creates the session, and the controls below drive
/// it. Without a test host `start` times out and answers false.
final class StoreKitHarness {
  /// The session the XCTest host created, shared with the channel handlers.
  static var sharedSession: Any?

  /// The phase the XCTest host was launched for (`first` / `relaunch`).
  static var phase: String?

  /// The `.storekit` JSON Dart asked to run against, consumed by the test.
  static var pendingConfiguration: String?

  /// The `CHECK` lines Dart reported, and whether the run finished.
  static let report = StoreKitReport()

  /// Appends one line to tmp/harness-diagnostics.log, readable from the host.
  static func diagnose(_ line: String) {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("harness-diagnostics.log")
    let stamp = "\(Date()) \(line)\n"
    if let handle = try? FileHandle(forWritingTo: url) {
      handle.seekToEndOfFile()
      handle.write(stamp.data(using: .utf8) ?? Data())
      try? handle.close()
    } else {
      try? stamp.write(to: url, atomically: true, encoding: .utf8)
    }
  }

  private var channel: FlutterMethodChannel?

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "dev.zuzu.zuraffa_purchase_example/storekit",
      binaryMessenger: messenger
    )
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any] ?? [:]
    let detail = call.method == "record" ? " \(arguments["line"] ?? "")" : ""
    StoreKitHarness.diagnose("channel \(call.method)\(detail)")
    switch call.method {
    case "start":
      StoreKitHarness.pendingConfiguration = arguments["storekit"] as? String
      let timeoutMs = arguments["timeoutMs"] as? Int ?? 0
      // Only an XCTest host can create the session; a plain run should not
      // wait for one that will never arrive.
      let isTestHost = NSClassFromString("XCTestCase") != nil
      waitForSession(
        remaining: isTestHost ? Double(timeoutMs) / 1000.0 : 0,
        result: result
      )
    case "phase":
      result(StoreKitHarness.phase)
    case "record":
      StoreKitHarness.report.append(arguments["line"] as? String ?? "")
      result(nil)
    case "allTransactions":
      #if canImport(StoreKitTest)
        if #available(iOS 14.0, *) {
          result(StoreKitHarness.allTransactions())
          return
        }
      #endif
      result([])
    default:
      do {
        try control(call.method, arguments: arguments)
        result(nil)
      } catch {
        result(FlutterError(code: "storekit", message: "\(error)", details: nil))
      }
    }
  }

  /// Waits (without blocking the main thread) for the XCTest host to create
  /// the session, then hands it to Dart.
  private func waitForSession(remaining: Double, result: @escaping FlutterResult) {
    #if canImport(StoreKitTest)
      if #available(iOS 14.0, *) {
        if let session = StoreKitHarness.sharedSession as? SKTestSession {
          session.disableDialogs = true
          result(true)
          return
        }
        if remaining <= 0 {
          result(false)
          return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
          self?.waitForSession(remaining: remaining - 0.25, result: result)
        }
        return
      }
    #endif
    result(false)
  }

  #if canImport(StoreKitTest)
    @available(iOS 14.0, *)
    private func session() throws -> SKTestSession {
      guard let session = StoreKitHarness.sharedSession as? SKTestSession else {
        throw NSError(
          domain: "StoreKitHarness", code: 1,
          userInfo: [NSLocalizedDescriptionKey: "no test session; the XCTest host must create it"])
      }
      return session
    }
  #endif

  private func control(_ method: String, arguments: [String: Any]) throws {
    #if canImport(StoreKitTest)
      if #available(iOS 14.0, *) {
        let session = try session()
        switch method {
        case "setAskToBuy":
          session.askToBuyEnabled = arguments["enabled"] as? Bool ?? false
        case "setInterruptedPurchases":
          session.interruptedPurchasesEnabled = arguments["enabled"] as? Bool ?? false
        case "setFailTransactions":
          session.failTransactionsEnabled = arguments["enabled"] as? Bool ?? false
          if let name = arguments["errorCode"] as? String, let code = Self.errorCode(name) {
            session.failureError = code
          }
        case "clearTransactions":
          session.clearTransactions()
        case "reset":
          session.resetToDefaultState()
        case "approve":
          try session.approveAskToBuyTransaction(identifier: Self.identifier(arguments))
        case "decline":
          try session.declineAskToBuyTransaction(identifier: Self.identifier(arguments))
        default:
          throw NSError(
            domain: "StoreKitHarness", code: 2,
            userInfo: [NSLocalizedDescriptionKey: "unknown method \(method)"])
        }
        return
      }
    #endif
    throw NSError(
      domain: "StoreKitHarness", code: 3,
      userInfo: [NSLocalizedDescriptionKey: "StoreKitTest unavailable"])
  }

  #if canImport(StoreKitTest)
    @available(iOS 14.0, *)
    static func allTransactions() -> [[String: Any]] {
      guard let session = sharedSession as? SKTestSession else { return [] }
      return session.allTransactions().map { transaction -> [String: Any] in
        [
          "identifier": transaction.identifier,
          "productId": transaction.productIdentifier,
          "state": stateName(transaction.state),
          "pendingAskToBuy": transaction.pendingAskToBuyConfirmation,
          "purchaseIssue": transaction.hasPurchaseIssue,
        ]
      }
    }

    private static func stateName(_ state: SKPaymentTransactionState) -> String {
      switch state {
      case .purchasing: return "purchasing"
      case .purchased: return "purchased"
      case .failed: return "failed"
      case .restored: return "restored"
      case .deferred: return "deferred"
      @unknown default: return "unknown"
      }
    }
  #endif

  private static func identifier(_ arguments: [String: Any]) -> UInt {
    (arguments["identifier"] as? NSNumber)?.uintValue ?? 0
  }

  private static func errorCode(_ name: String) -> SKError.Code? {
    switch name {
    case "paymentCancelled": return .paymentCancelled
    case "paymentNotAllowed": return .paymentNotAllowed
    case "storeProductNotAvailable": return .storeProductNotAvailable
    case "unknown": return .unknown
    default: return nil
    }
  }
}

/// Thread-safe ledger of the lines Dart reported, read by the XCTest host.
final class StoreKitReport {
  private let lock = NSLock()
  private var lines: [String] = []
  private var finished = false

  func append(_ line: String) {
    lock.lock()
    lines.append(line)
    if line.hasPrefix("VERIFY SUMMARY") { finished = true }
    lock.unlock()
  }

  func snapshot() -> (lines: [String], finished: Bool) {
    lock.lock()
    defer { lock.unlock() }
    return (lines, finished)
  }
}
