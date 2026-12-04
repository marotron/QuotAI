import XCTest
@testable import QuotAICore

final class LiveQuotaPanelNoticesTests: XCTestCase {
    func testDiscrepancyNoticeRequiresLiveCursorPeriod() {
        let periodStart = Date(timeIntervalSince1970: 1_700_000_000)
        let periodEnd = periodStart.addingTimeInterval(30 * 86_400)
        let live = CursorDiscrepancyEvent(
            kind: .unattributedQuotaChange,
            meter: .cursorModels,
            timestamp: periodStart.addingTimeInterval(2 * 86_400)
        )
        let prior = CursorDiscrepancyEvent(
            kind: .unbilledActivity,
            meter: .otherModels,
            timestamp: periodStart.addingTimeInterval(-86_400)
        )

        XCTAssertNil(
            LiveQuotaPanelNotices.latestDiscrepancy(
                events: [prior, live],
                cursorPeriod: nil
            )
        )
        XCTAssertEqual(
            LiveQuotaPanelNotices.latestDiscrepancy(
                events: [prior, live],
                cursorPeriod: periodStart...periodEnd
            )?.timestamp,
            live.timestamp
        )
        XCTAssertNil(
            LiveQuotaPanelNotices.latestDiscrepancy(
                events: [prior],
                cursorPeriod: periodStart...periodEnd
            )
        )
    }

    func testMidWindowResetNoticeRequiresMatchingLivePeriodStart() {
        let liveStart = Date(timeIntervalSince1970: 1_700_100_000)
        let priorStart = liveStart.addingTimeInterval(-7 * 86_400)
        let prior = MidWindowQuotaResetEvent(
            id: "prior",
            meterId: .grok,
            accountID: nil,
            periodStart: priorStart,
            beforeUsedPct: 47.9,
            afterUsedPct: 0,
            beforeElapsedPct: 58,
            afterElapsedPct: 71,
            beforeTimestamp: priorStart.addingTimeInterval(100),
            afterTimestamp: priorStart.addingTimeInterval(200)
        )
        let live = MidWindowQuotaResetEvent(
            id: "live",
            meterId: .grok,
            accountID: nil,
            periodStart: liveStart,
            beforeUsedPct: 40,
            afterUsedPct: 10,
            beforeElapsedPct: 20,
            afterElapsedPct: 21,
            beforeTimestamp: liveStart.addingTimeInterval(100),
            afterTimestamp: liveStart.addingTimeInterval(200)
        )

        // Prior-week Grok cliff alone must not surface while a new week is live.
        XCTAssertNil(
            LiveQuotaPanelNotices.latestMidWindowReset(
                events: [prior],
                livePeriods: [(meterId: .grok, periodStart: liveStart)]
            )
        )
        XCTAssertEqual(
            LiveQuotaPanelNotices.latestMidWindowReset(
                events: [prior, live],
                livePeriods: [(meterId: .grok, periodStart: liveStart)]
            )?.id,
            "live"
        )
        // Unrelated meter live windows do not revive a prior cliff.
        XCTAssertNil(
            LiveQuotaPanelNotices.latestMidWindowReset(
                events: [prior],
                livePeriods: [(meterId: .cursor, periodStart: liveStart)]
            )
        )
    }
}
