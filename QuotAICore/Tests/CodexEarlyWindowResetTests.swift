import XCTest
@testable import QuotAICore

final class CodexEarlyWindowResetTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_700_000_000)
    private let day: TimeInterval = 86_400
    private let meter = PaceHistoryMeterId.codex("codex.secondary")

    private func sample(start: Date, stamp: Date, used: Double, account: String = "example") -> PaceHistorySample {
        PaceHistorySample(meterId: meter, usedPct: used,
                          elapsedPct: stamp.timeIntervalSince(start) / (7 * day) * 100,
                          timestamp: stamp, periodStart: start,
                          periodEnd: start.addingTimeInterval(7 * day), accountID: account)
    }

    func testEarlyWindowWithObservedDropBelongsToOldPeriod() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("history.json")
        let store = PaceHistorySampleStore(fileURL: url)
        let nextStart = start.addingTimeInterval(day)
        let old = sample(start: start, stamp: nextStart.addingTimeInterval(-60), used: 40)
        let next = sample(start: nextStart, stamp: nextStart.addingTimeInterval(60), used: 3)
        try store.append(contentsOf: [old, next])

        let event = try XCTUnwrap(CodexEarlyWindowResetDetector.events(in: store.retainedResetPeriods()).first)
        XCTAssertEqual(event.evidence, .observed)
        XCTAssertEqual(event.periodStart, start)
        XCTAssertEqual(event.newStart, nextStart)
        XCTAssertEqual(event.scheduledEnd, start.addingTimeInterval(7 * day))
        XCTAssertEqual(event.beforeTimestamp, old.timestamp)
        XCTAssertEqual(event.afterTimestamp, next.timestamp)
        XCTAssertEqual(try XCTUnwrap(event.overlapElapsedSpan).lo, 100 / 7, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(event.overlapElapsedSpan).hi, 100, accuracy: 0.001)
    }

    func testBoundarySpanUsesOriginalReadingPairAndNewStartRule() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("history.json")
        let store = PaceHistorySampleStore(fileURL: url)
        let nextStart = start.addingTimeInterval(day)
        let old = sample(start: start, stamp: nextStart.addingTimeInterval(-60), used: 40)
        let next = sample(start: nextStart, stamp: nextStart.addingTimeInterval(60), used: 3)
        try store.append(contentsOf: [old, next])

        let event = try XCTUnwrap(CodexEarlyWindowResetDetector.events(in: store.retainedResetPeriods()).first)
        let boundary = try XCTUnwrap(event.boundaryElapsedSpan)
        XCTAssertEqual(boundary.lo, (day - 60) / (7 * day) * 100, accuracy: 0.001)
        XCTAssertEqual(boundary.hi, (day + 60) / (7 * day) * 100, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(event.newStartElapsed), 100 / 7, accuracy: 0.001)
        // The grey superseded remainder keeps the full overlap span.
        XCTAssertEqual(try XCTUnwrap(event.overlapElapsedSpan).hi, 100, accuracy: 0.001)
    }

    func testBoundarySpanCollapsesOntoNewStartWithoutReadings() throws {
        let nextStart = start.addingTimeInterval(day)
        let event = CodexEarlyWindowReset(
            id: "test", meterId: meter, accountID: "example", periodStart: start,
            scheduledEnd: start.addingTimeInterval(7 * day), newStart: nextStart,
            newEnd: nextStart.addingTimeInterval(7 * day), evidence: .possible,
            beforeUsedPct: nil, afterUsedPct: nil, beforeTimestamp: nil, afterTimestamp: nil
        )
        let boundary = try XCTUnwrap(event.boundaryElapsedSpan)
        XCTAssertEqual(boundary.lo, 100 / 7, accuracy: 0.001)
        XCTAssertEqual(boundary.hi, 100 / 7, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(event.newStartElapsed), 100 / 7, accuracy: 0.001)
    }

    func testBoundarySpanRunsFromNewStartToAfterReadingWhenBeforeMissing() throws {
        let nextStart = start.addingTimeInterval(day)
        let afterStamp = nextStart.addingTimeInterval(600)
        let event = CodexEarlyWindowReset(
            id: "test", meterId: meter, accountID: "example", periodStart: start,
            scheduledEnd: start.addingTimeInterval(7 * day), newStart: nextStart,
            newEnd: nextStart.addingTimeInterval(7 * day), evidence: .possible,
            beforeUsedPct: nil, afterUsedPct: 0, beforeTimestamp: nil, afterTimestamp: afterStamp
        )
        let boundary = try XCTUnwrap(event.boundaryElapsedSpan)
        XCTAssertEqual(boundary.lo, 100 / 7, accuracy: 0.001)
        XCTAssertEqual(boundary.hi, (day + 600) / (7 * day) * 100, accuracy: 0.001)
    }

    func testReadingGapSpanRunsLastOldReadingToFirstNewReading() throws {
        let event = CodexEarlyWindowReset(
            id: "test", meterId: meter, accountID: "example", periodStart: start,
            scheduledEnd: start.addingTimeInterval(7 * day), newStart: start.addingTimeInterval(day),
            newEnd: start.addingTimeInterval(8 * day), evidence: .possible,
            beforeUsedPct: nil, afterUsedPct: nil, beforeTimestamp: nil, afterTimestamp: nil
        )
        let gap = try XCTUnwrap(event.readingGapElapsedSpan(
            lastOldReading: start.addingTimeInterval(23 * 3600),
            firstNewReading: start.addingTimeInterval(25 * 3600)
        ))
        XCTAssertEqual(gap.lo, 23.0 / 168.0 * 100, accuracy: 0.001)
        XCTAssertEqual(gap.hi, 25.0 / 168.0 * 100, accuracy: 0.001)
    }

    func testReadingGapSpanClampsToOldScheduledWindow() throws {
        let event = CodexEarlyWindowReset(
            id: "test", meterId: meter, accountID: "example", periodStart: start,
            scheduledEnd: start.addingTimeInterval(7 * day), newStart: start.addingTimeInterval(day),
            newEnd: start.addingTimeInterval(8 * day), evidence: .possible,
            beforeUsedPct: nil, afterUsedPct: nil, beforeTimestamp: nil, afterTimestamp: nil
        )
        let gap = try XCTUnwrap(event.readingGapElapsedSpan(
            lastOldReading: start.addingTimeInterval(-3600),
            firstNewReading: start.addingTimeInterval(8 * day)
        ))
        XCTAssertEqual(gap.lo, 0, accuracy: 0.001)
        XCTAssertEqual(gap.hi, 100, accuracy: 0.001)
    }

    func testCompactedHistoryProducesPossibleEventWithoutInventingReadings() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("history.json")
        let store = PaceHistorySampleStore(fileURL: url)
        let nextStart = start.addingTimeInterval(day)
        try store.append(contentsOf: [
            sample(start: start, stamp: start.addingTimeInterval(3600), used: 40),
            sample(start: nextStart, stamp: nextStart.addingTimeInterval(300), used: 2)
        ], keepPreviousFullResolution: false)
        let reloaded = PaceHistorySampleStore(fileURL: url)
        let event = try XCTUnwrap(CodexEarlyWindowResetDetector.events(in: reloaded.retainedResetPeriods()).first)
        XCTAssertEqual(event.evidence, .possible)
        XCTAssertNil(event.beforeUsedPct)
        XCTAssertNil(event.beforeTimestamp)
        XCTAssertEqual(event.newStart, nextStart)
    }

    func testLiveTransitionCanBeObservedEvenWhenPreviousWillBeCompacted() throws {
        let nextStart = start.addingTimeInterval(day)
        let old = sample(start: start, stamp: nextStart.addingTimeInterval(-60), used: 40)
        let next = sample(start: nextStart, stamp: nextStart.addingTimeInterval(60), used: 1)
        let event = try XCTUnwrap(CodexEarlyWindowResetDetector.event(before: old, after: next))
        XCTAssertEqual(event.evidence, .observed)
        XCTAssertEqual(event.beforeTimestamp, old.timestamp)
        XCTAssertEqual(event.afterTimestamp, next.timestamp)
    }

    func testAdjacentWindowsAndDifferentAccountsDoNotProduceEvents() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PaceHistorySampleStore(fileURL: folder.appendingPathComponent("history.json"))
        let adjacent = start.addingTimeInterval(7 * day)
        try store.append(contentsOf: [
            sample(start: start, stamp: start.addingTimeInterval(day), used: 30),
            sample(start: adjacent, stamp: adjacent.addingTimeInterval(60), used: 1),
            sample(start: start.addingTimeInterval(day), stamp: start.addingTimeInterval(2 * day),
                   used: 2, account: "other")
        ])
        XCTAssertTrue(CodexEarlyWindowResetDetector.events(in: store.retainedResetPeriods()).isEmpty)
    }

    func testLateObservationIsPossibleEvenWithUsageDrop() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PaceHistorySampleStore(fileURL: folder.appendingPathComponent("history.json"))
        let nextStart = start.addingTimeInterval(day)
        try store.append(contentsOf: [
            sample(start: start, stamp: nextStart.addingTimeInterval(-60), used: 40),
            sample(start: nextStart, stamp: start.addingTimeInterval(7 * day + 60), used: 1)
        ])
        XCTAssertEqual(CodexEarlyWindowResetDetector.events(in: store.retainedResetPeriods()).first?.evidence, .possible)
    }

    func testBackwardScheduleCorrectionDoesNotReverseTheEvent() throws {
        let earlier = start
        let later = start.addingTimeInterval(day)
        let oldReading = sample(start: later, stamp: later.addingTimeInterval(3600), used: 40)
        let corrected = sample(start: earlier, stamp: later.addingTimeInterval(7200), used: 1)
        XCTAssertNil(CodexEarlyWindowResetDetector.event(before: oldReading, after: corrected))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PaceHistorySampleStore(fileURL: folder.appendingPathComponent("history.json"))
        try store.append(contentsOf: [oldReading, corrected])
        XCTAssertTrue(CodexEarlyWindowResetDetector.events(in: store.retainedResetPeriods()).isEmpty)
    }

    func testEventsPersistUpgradeWithoutDowngradeAndFollowCompactHistory() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PaceHistorySampleStore(fileURL: folder.appendingPathComponent("history.json"))
        let eventURL = folder.appendingPathComponent("resets.json")
        let events = MidWindowQuotaResetStore(fileURL: eventURL)
        let nextStart = start.addingTimeInterval(day)
        try store.append(contentsOf: [
            sample(start: start, stamp: nextStart.addingTimeInterval(-60), used: 40),
            sample(start: nextStart, stamp: nextStart.addingTimeInterval(60), used: 1)
        ])
        let observed = try XCTUnwrap(CodexEarlyWindowResetDetector.events(in: store.retainedResetPeriods()).first)
        let possible = CodexEarlyWindowReset(
            id: observed.id, meterId: observed.meterId, accountID: observed.accountID,
            periodStart: observed.periodStart, scheduledEnd: observed.scheduledEnd,
            newStart: observed.newStart, newEnd: observed.newEnd, evidence: .possible,
            beforeUsedPct: nil, afterUsedPct: nil, beforeTimestamp: nil, afterTimestamp: nil
        )
        XCTAssertEqual(try events.mergeWindowEvents([possible]), 1)
        XCTAssertEqual(try events.mergeWindowEvents([observed]), 1)
        XCTAssertEqual(try events.mergeWindowEvents([possible]), 0)
        let laterStart = nextStart.addingTimeInterval(7 * day)
        try store.append(sample(start: laterStart, stamp: laterStart.addingTimeInterval(60), used: 5))
        let retained = store.retainedResetPeriods()
        try events.retain(matchingPeriods: retained.map { ($0.meterId, $0.accountID, $0.start) })
        let reloaded = MidWindowQuotaResetStore(fileURL: eventURL)
        XCTAssertEqual(reloaded.allWindowEvents(), [observed])
        try reloaded.retain(matchingPeriods: [])
        XCTAssertTrue(MidWindowQuotaResetStore(fileURL: eventURL).allWindowEvents().isEmpty)
    }

    func testLegacyCompactEndNeedsCorroborationFromReportedObservation() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("history.json")
        let store = PaceHistorySampleStore(fileURL: url)
        let nextStart = start.addingTimeInterval(day)
        try store.append(contentsOf: [
            sample(start: start, stamp: start.addingTimeInterval(3600), used: 20),
            sample(start: nextStart, stamp: nextStart.addingTimeInterval(60), used: 1)
        ], keepPreviousFullResolution: false)
        let archive = folder.appendingPathComponent("history-archive.json")
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: archive)) as? [String: Any])
        var summaries = try XCTUnwrap(object["summaries"] as? [[String: Any]])
        for index in summaries.indices { summaries[index].removeValue(forKey: "endReported") }
        object["summaries"] = summaries
        try JSONSerialization.data(withJSONObject: object).write(to: archive)
        let reloaded = PaceHistorySampleStore(fileURL: url)
        XCTAssertTrue(CodexEarlyWindowResetDetector.events(in: reloaded.retainedResetPeriods()).isEmpty)
        let observation = CodexWindowObservationRecord(
            accountID: "example", windowID: "codex.secondary", bucketName: "Codex",
            durationSeconds: 7 * day, resetsAt: start.addingTimeInterval(7 * day),
            usedPercent: 20, observedAt: start.addingTimeInterval(3600),
            transition: .stableUpdate, coverage: .dated
        )
        let event = try XCTUnwrap(CodexEarlyWindowResetDetector.events(
            in: reloaded.retainedResetPeriods(observations: [observation])
        ).first)
        XCTAssertEqual(event.evidence, .possible)
        XCTAssertNil(event.beforeTimestamp)
    }

    func testLegacyWindowResetAdoptsAccountWithoutLosingEvidence() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let history = PaceHistorySampleStore(fileURL: folder.appendingPathComponent("history.json"))
        let nextStart = start.addingTimeInterval(day)
        var old = sample(start: start, stamp: nextStart.addingTimeInterval(-60), used: 40)
        var next = sample(start: nextStart, stamp: nextStart.addingTimeInterval(60), used: 1)
        old.accountID = nil
        next.accountID = nil
        try history.append(contentsOf: [old, next])
        let original = try XCTUnwrap(CodexEarlyWindowResetDetector.event(before: old, after: next))
        let events = MidWindowQuotaResetStore(fileURL: folder.appendingPathComponent("resets.json"))
        _ = try events.mergeWindowEvents([original])
        try history.adoptLegacyCodexHistory(accountID: "example")
        try events.adoptLegacyCodexEvents(accountID: "example", matchingPeriods: history.retainedResetPeriods())
        let adopted = try XCTUnwrap(events.allWindowEvents().first)
        XCTAssertEqual(adopted.accountID, "example")
        XCTAssertEqual(adopted.evidence, .observed)
        XCTAssertNotEqual(adopted.id, original.id)
        XCTAssertEqual(try events.mergeWindowEvents(CodexEarlyWindowResetDetector.events(in: history.retainedResetPeriods())), 0)
    }
}
