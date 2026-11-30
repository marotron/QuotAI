import XCTest
@testable import QuotAICore

final class ProviderCardPresentationTests: XCTestCase {
    func testDisplayedLeftSumsToOneHundred() {
        XCTAssertEqual(ProviderCardPresentation.displayedUsed(15.5), 16)
        XCTAssertEqual(ProviderCardPresentation.displayedLeft(usedDisplay: 16), 84)
        XCTAssertEqual(ProviderCardPresentation.displayedLeft(usedDisplay: 100), 0)
        XCTAssertEqual(ProviderCardPresentation.displayedLeft(usedDisplay: 104), 0)
    }

    func testUsageFillClampsAboveOneHundred() {
        XCTAssertEqual(ProviderCardPresentation.usageFillFraction(0), 0)
        XCTAssertEqual(ProviderCardPresentation.usageFillFraction(50), 0.5)
        XCTAssertEqual(ProviderCardPresentation.usageFillFraction(100), 1)
        XCTAssertEqual(ProviderCardPresentation.usageFillFraction(140), 1)
    }

    func testUsageTrackWashMixPerStatus() {
        XCTAssertEqual(ProviderCardPresentation.usageTrackWashMix(for: .under), 0.20)
        XCTAssertEqual(ProviderCardPresentation.usageTrackWashMix(for: .on), 0.25)
        XCTAssertEqual(ProviderCardPresentation.usageTrackWashMix(for: .over), 0.29)
        XCTAssertEqual(ProviderCardPresentation.usageTrackWashMix(for: .exhausted), 0.26)
        XCTAssertNil(ProviderCardPresentation.usageTrackWashMix(for: .unknown))
    }

    func testStatusExhaustionWins() {
        XCTAssertEqual(
            ProviderCardPresentation.status(percentUsed: 100, alertKind: .under, hasValidTiming: true),
            .exhausted
        )
        XCTAssertEqual(
            ProviderCardPresentation.status(percentUsed: 80, alertKind: .exhausted, hasValidTiming: true),
            .exhausted
        )
    }

    func testStatusRequiresTimingForPaceColors() {
        XCTAssertEqual(
            ProviderCardPresentation.status(percentUsed: 40, alertKind: .under, hasValidTiming: false),
            .unknown
        )
        XCTAssertEqual(
            ProviderCardPresentation.status(percentUsed: 40, alertKind: .under, hasValidTiming: true),
            .under
        )
        XCTAssertEqual(
            ProviderCardPresentation.status(percentUsed: 40, alertKind: .quiet, hasValidTiming: true),
            .on
        )
        XCTAssertEqual(
            ProviderCardPresentation.status(percentUsed: nil, alertKind: .quiet, hasValidTiming: true),
            .unknown
        )
    }

    func testSegmentFillFormula() {
        XCTAssertEqual(
            ProviderCardPresentation.segmentFill(elapsedFraction: 0.5, segmentIndex: 0, segmentCount: 5),
            1,
            accuracy: 1e-9
        )
        XCTAssertEqual(
            ProviderCardPresentation.segmentFill(elapsedFraction: 0.5, segmentIndex: 2, segmentCount: 5),
            0.5,
            accuracy: 1e-9
        )
        XCTAssertEqual(
            ProviderCardPresentation.segmentFill(elapsedFraction: 0.5, segmentIndex: 3, segmentCount: 5),
            0,
            accuracy: 1e-9
        )
    }

    func testResetPending() {
        let now = Date(timeIntervalSince1970: 1_000)
        XCTAssertFalse(ProviderCardPresentation.isResetPending(resetsAt: now.addingTimeInterval(1), now: now))
        XCTAssertTrue(ProviderCardPresentation.isResetPending(resetsAt: now, now: now))
        XCTAssertTrue(ProviderCardPresentation.isResetPending(resetsAt: now.addingTimeInterval(-1), now: now))
        XCTAssertFalse(ProviderCardPresentation.isResetPending(resetsAt: nil, now: now))
    }
}
