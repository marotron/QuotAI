import XCTest
@testable import QuotAICore

final class MidWindowQuotaResetTests: XCTestCase {
    private var fileURL: URL!
    private var historyURL: URL!

    override func setUp() {
        super.setUp()
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MidWindowQuotaResetTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("mid-window-quota-resets.json")
        historyURL = dir.appendingPathComponent("pace-history.json")
    }

    override func tearDown() {
        if let dir = fileURL?.deletingLastPathComponent() {
            try? FileManager.default.removeItem(at: dir)
        }
        super.tearDown()
    }

    func testThresholdEdgeRejects4p9AndAccepts5p0() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let below = series(
            used: [40, 35.1],
            elapsed: [20, 21],
            start: start,
            base: start
        )
        XCTAssertTrue(MidWindowQuotaResetDetector.events(in: below).isEmpty)

        let edge = series(
            used: [40, 35],
            elapsed: [20, 21],
            start: start,
            base: start
        )
        let events = MidWindowQuotaResetDetector.events(in: edge)
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].dropMagnitude, 5, accuracy: 1e-9)
        XCTAssertEqual(events[0].beforeUsedPct, 40)
        XCTAssertEqual(events[0].afterUsedPct, 35)
    }

    func testPeriodStartMismatchIsIgnored() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let samples = [
            sample(used: 50, elapsed: 40, at: start.addingTimeInterval(100), periodStart: start),
            sample(
                used: 10,
                elapsed: 41,
                at: start.addingTimeInterval(200),
                periodStart: start.addingTimeInterval(86_400)
            ),
        ]
        XCTAssertTrue(MidWindowQuotaResetDetector.events(in: samples).isEmpty)
    }

    func testCodexAnchorJitterKeepsSamePeriod() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let samples = [
            PaceHistorySample(
                meterId: .codex("codex.weekly"),
                usedPct: 60,
                elapsedPct: 30,
                timestamp: start.addingTimeInterval(100),
                periodStart: start,
                accountID: "acct"
            ),
            PaceHistorySample(
                meterId: .codex("codex.weekly"),
                usedPct: 20,
                elapsedPct: 31,
                timestamp: start.addingTimeInterval(200),
                periodStart: start.addingTimeInterval(45),
                accountID: "acct"
            ),
        ]
        let events = MidWindowQuotaResetDetector.events(in: samples)
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].periodStart, start)
    }

    func testGrokOneSecondJitterKeepsSamePeriod() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let samples = [
            sample(used: 80, elapsed: 50, at: start.addingTimeInterval(100), periodStart: start, meter: .grok),
            sample(
                used: 12,
                elapsed: 51,
                at: start.addingTimeInterval(200),
                periodStart: start.addingTimeInterval(0.5),
                meter: .grok
            ),
        ]
        XCTAssertEqual(MidWindowQuotaResetDetector.events(in: samples).count, 1)
    }

    func testUncertaintyElapsedSpanIsBeforeToAfterGap() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let events = MidWindowQuotaResetDetector.events(
            in: series(used: [47.87, 0], elapsed: [58.2, 71.5], start: start, base: start, meter: .grok)
        )
        XCTAssertEqual(events.count, 1)
        let span = events[0].uncertaintyElapsedSpan
        XCTAssertEqual(span.lo, 58.2, accuracy: 1e-9)
        XCTAssertEqual(span.hi, 71.5, accuracy: 1e-9)

        let swapped = MidWindowQuotaResetEvent(
            id: "swap",
            meterId: .grok,
            accountID: nil,
            periodStart: start,
            beforeUsedPct: 47.87,
            afterUsedPct: 0,
            beforeElapsedPct: 71.5,
            afterElapsedPct: 58.2,
            beforeTimestamp: start.addingTimeInterval(100),
            afterTimestamp: start.addingTimeInterval(200)
        )
        XCTAssertEqual(swapped.uncertaintyElapsedSpan.lo, 58.2, accuracy: 1e-9)
        XCTAssertEqual(swapped.uncertaintyElapsedSpan.hi, 71.5, accuracy: 1e-9)
    }

    func testDedupMergeNeverDuplicatesSameCliff() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let cliff = series(used: [70, 10], elapsed: [40, 41], start: start, base: start, meter: .grok)
        let events = MidWindowQuotaResetDetector.events(in: cliff)
        XCTAssertEqual(events.count, 1)

        let store = MidWindowQuotaResetStore(fileURL: fileURL)
        XCTAssertEqual(try store.merge(events), 1)
        XCTAssertEqual(try store.merge(events), 0)
        XCTAssertEqual(store.allEvents().count, 1)

        let reloaded = MidWindowQuotaResetStore(fileURL: fileURL)
        XCTAssertEqual(reloaded.allEvents().count, 1)
        XCTAssertEqual(reloaded.allEvents()[0].id, events[0].id)
    }

    func testBackfillFindsSyntheticCliffInRetainedHistory() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let history = PaceHistorySampleStore(fileURL: historyURL)
        try history.append(contentsOf: series(
            used: [55, 60, 8],
            elapsed: [30, 40, 41],
            start: start,
            base: start,
            meter: .grok
        ))

        let store = MidWindowQuotaResetStore(fileURL: fileURL)
        XCTAssertEqual(try store.backfillIfNeeded(from: history), 1)
        XCTAssertEqual(store.allEvents().count, 1)
        XCTAssertEqual(store.allEvents()[0].meterId, .grok)
        XCTAssertEqual(store.allEvents()[0].beforeUsedPct, 60)
        XCTAssertEqual(store.allEvents()[0].afterUsedPct, 8)

        // One-shot: second call is a no-op even if history still has the cliff.
        XCTAssertEqual(try store.backfillIfNeeded(from: history), 0)
    }

    func testRetainDropsEventsOutsideActiveAndPreviousPeriods() throws {
        let activeStart = Date(timeIntervalSince1970: 1_700_000_000)
        let oldStart = activeStart.addingTimeInterval(-7 * 86_400)
        let store = MidWindowQuotaResetStore(fileURL: fileURL)
        let keep = MidWindowQuotaResetEvent(
            id: "keep",
            meterId: .grok,
            accountID: nil,
            periodStart: activeStart,
            beforeUsedPct: 50,
            afterUsedPct: 10,
            beforeElapsedPct: 40,
            afterElapsedPct: 41,
            beforeTimestamp: activeStart.addingTimeInterval(100),
            afterTimestamp: activeStart.addingTimeInterval(200)
        )
        let drop = MidWindowQuotaResetEvent(
            id: "drop",
            meterId: .grok,
            accountID: nil,
            periodStart: oldStart,
            beforeUsedPct: 50,
            afterUsedPct: 10,
            beforeElapsedPct: 40,
            afterElapsedPct: 41,
            beforeTimestamp: oldStart.addingTimeInterval(100),
            afterTimestamp: oldStart.addingTimeInterval(200)
        )
        XCTAssertEqual(try store.merge([keep, drop]), 2)
        try store.retain(matchingPeriods: [
            (meterId: .grok, accountID: nil, periodStart: activeStart),
        ])
        XCTAssertEqual(store.allEvents().map(\.id), ["keep"])
    }

    func testResetSurvivesCompactionAndIsRemovedWhenHistoryIsDeleted() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let history = PaceHistorySampleStore(fileURL: historyURL)
        let first = series(used: [50, 10], elapsed: [40, 41], start: start, base: start, meter: .grok)
        let event = try XCTUnwrap(MidWindowQuotaResetDetector.events(in: first).first)
        let store = MidWindowQuotaResetStore(fileURL: fileURL)
        try history.append(contentsOf: first)
        _ = try store.merge([event])
        for offset in [1.0, 2.0] {
            let nextStart = start.addingTimeInterval(offset * 7 * 86_400)
            try history.append(sample(used: 10, elapsed: 2, at: nextStart.addingTimeInterval(60),
                                      periodStart: nextStart, meter: .grok))
        }
        XCTAssertFalse(history.retainedFullResolutionPeriods().contains { $0.periodStart == start })
        let periods = history.retainedResetPeriods()
        try store.retain(matchingPeriods: periods.map { ($0.meterId, $0.accountID, $0.start) })
        XCTAssertEqual(MidWindowQuotaResetStore(fileURL: fileURL).allEvents().map(\.id), [event.id])

        try history.deleteHistory()
        try store.retain(matchingPeriods: [])
        XCTAssertTrue(MidWindowQuotaResetStore(fileURL: fileURL).allEvents().isEmpty)
    }

    func testRecoveryUsesOriginalReadingsEvenAfterEarlierBackfill() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let history = PaceHistorySampleStore(fileURL: historyURL)
        try history.append(contentsOf: series(
            used: [47.9, 0], elapsed: [50, 60], start: start, base: start, meter: .grok
        ))
        let store = MidWindowQuotaResetStore(fileURL: fileURL)
        try store.removeAll()
        XCTAssertEqual(try store.recoverRetainedHistory(from: history), 1)
        XCTAssertEqual(try store.recoverRetainedHistory(from: history), 0)
        XCTAssertEqual(store.allEvents().first?.meterId, .grok)
    }

    func testLegacyCodexResetAdoptsOnlyMatchingOwnedHistory() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let meter = PaceHistoryMeterId.codex("codex.secondary")
        let history = PaceHistorySampleStore(fileURL: historyURL)
        let samples = [
            PaceHistorySample(meterId: meter, usedPct: 60, elapsedPct: 30,
                              timestamp: start.addingTimeInterval(100), periodStart: start),
            PaceHistorySample(meterId: meter, usedPct: 10, elapsedPct: 31,
                              timestamp: start.addingTimeInterval(200), periodStart: start)
        ]
        try history.append(contentsOf: samples)
        let event = try XCTUnwrap(MidWindowQuotaResetDetector.events(in: samples).first)
        let store = MidWindowQuotaResetStore(fileURL: fileURL)
        _ = try store.merge([event])
        try store.adoptLegacyCodexEvents(accountID: "example", matchingPeriods: history.retainedResetPeriods())
        XCTAssertNil(store.allEvents().first?.accountID)

        try history.adoptLegacyCodexHistory(accountID: "example")
        try store.adoptLegacyCodexEvents(accountID: "example", matchingPeriods: history.retainedResetPeriods())
        let adopted = try XCTUnwrap(MidWindowQuotaResetStore(fileURL: fileURL).allEvents().first)
        XCTAssertEqual(adopted.accountID, "example")
        XCTAssertEqual(adopted.id, MidWindowQuotaResetEvent.stableId(
            meterId: meter, accountID: "example", periodStart: start, afterTimestamp: event.afterTimestamp
        ))
    }

    // MARK: - Helpers

    private func series(
        used: [Double],
        elapsed: [Double],
        start: Date,
        base: Date,
        meter: PaceHistoryMeterId = .cursor
    ) -> [PaceHistorySample] {
        zip(used, elapsed).enumerated().map { index, pair in
            sample(
                used: pair.0,
                elapsed: pair.1,
                at: base.addingTimeInterval(TimeInterval((index + 1) * 60)),
                periodStart: start,
                meter: meter
            )
        }
    }

    private func sample(
        used: Double,
        elapsed: Double,
        at: Date,
        periodStart: Date,
        meter: PaceHistoryMeterId = .cursor
    ) -> PaceHistorySample {
        PaceHistorySample(
            meterId: meter,
            usedPct: used,
            elapsedPct: elapsed,
            timestamp: at,
            periodStart: periodStart
        )
    }
}
