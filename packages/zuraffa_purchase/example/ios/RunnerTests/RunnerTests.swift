import XCTest

@testable import Runner

#if canImport(StoreKitTest)
  import StoreKitTest
#endif
import StoreKit

/// The XCTest host of the StoreKit verification.
///
/// `SKTestSession` only initializes inside an XCTest process, so this test
/// owns the session while the app's Dart code drives the real composition
/// root. Coordination goes through `StoreKitHarness`:
///
/// 1. Dart announces its `.storekit` configuration (`start`);
/// 2. the test creates the session and hands it back;
/// 3. Dart runs the verification and reports every `CHECK` line (`record`);
/// 4. the test waits for the `VERIFY SUMMARY` and fails on any `FAIL`.
///
/// Phase `first` runs the full flow and leaves one unfinished transaction;
/// phase `relaunch` (a second `xcodebuild test` run) verifies its replay.
final class StoreKitVerificationTests: XCTestCase {
  func testStoreKitVerification() throws {
    #if canImport(StoreKitTest)
      if #available(iOS 14.0, *) {
        StoreKitHarness.phase = ProcessInfo.processInfo.environment["PHASE"] ?? "first"

        let configDeadline = Date().addingTimeInterval(180)
        while StoreKitHarness.pendingConfiguration == nil && Date() < configDeadline {
          RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        let json = try XCTUnwrap(
          StoreKitHarness.pendingConfiguration,
          "the Dart side never announced a StoreKit configuration")

        let url = FileManager.default.temporaryDirectory
          .appendingPathComponent("XCTest-Products.storekit")
        try json.write(to: url, atomically: true, encoding: .utf8)
        let session = try SKTestSession(contentsOf: url)
        session.disableDialogs = true
        StoreKitHarness.sharedSession = session

        // Probe: does the session serve the configured product to StoreKit 2
        // in this process at all? Logged, not asserted.
        if #available(iOS 15.0, *) {
          Task {
            do {
              let products = try await Product.products(for: [
                "dev.zuzu.purchase.example.pro.monthly"
              ])
              StoreKitHarness.diagnose("probe sk2 products -> \(products.map(\.id))")
            } catch {
              StoreKitHarness.diagnose("probe sk2 products error \(error)")
            }
          }
        }

        let reportDeadline = Date().addingTimeInterval(600)
        while !StoreKitHarness.report.snapshot().finished && Date() < reportDeadline {
          RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        let snapshot = StoreKitHarness.report.snapshot()
        XCTAssertTrue(
          snapshot.finished,
          "the Dart verification did not finish:\n" + snapshot.lines.joined(separator: "\n"))
        let failures = snapshot.lines.filter { $0.contains(": FAIL") }
        XCTAssertTrue(
          failures.isEmpty,
          "verification failures:\n" + failures.joined(separator: "\n")
            + "\n--- full report ---\n" + snapshot.lines.joined(separator: "\n"))
        return
      }
    #endif
    throw XCTSkip("StoreKitTest is unavailable in this SDK")
  }
}
