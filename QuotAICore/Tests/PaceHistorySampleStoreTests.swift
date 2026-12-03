import XCTest
@testable import QuotAICore

final class PaceHistorySampleStoreTests: XCTestCase {
    private var tempDir: URL!
    private var fileURL: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PaceHistorySampleStoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        fileURL = tempDir.appendingPathComponent("pace-history.json")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
        tempDir = nil
        fileURL = nil
    }

    func testFloatingZeroCodexWeeklyPollsKeepThePreviousWeekUntilARealAnchor() throws {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let week: TimeInterval = 7 * 86_400
        let meter = PaceHistoryMeterId.codex("codex.secondary")
        let store = PaceHistorySampleStore(fileURL: fileURL)
        let observations = CodexWindowObservationStore(fileURL: tempDir.appendingPathComponent("observations.json"))
        func window(used: Double, end: Date) -> CodexQuotaWindow {
            CodexQuotaWindow(id: "codex.secondary", bucketName: "Codex", slot: "secondary",
                             usedPercent: used, duration: week, resetsAt: end)
        }
        let old = window(used: 60, end: start.addingTimeInterval(week))
        let oldStamp = start.addingTimeInterval(week - 3600)
        let oldSample = try XCTUnwrap(old.paceHistorySample(at: oldStamp))
        try store.append(oldSample)
        _ = try observations.observe(windows: [old], accountID: nil, at: oldStamp)

        let newStart = start.addingTimeInterval(week - 1800)
        for offset in [0.0, 600.0, 1200.0] {
            let currentPoll = newStart.addingTimeInterval(offset)
            let moving = window(used: 0, end: currentPoll.addingTimeInterval(week))
            XCTAssertNil(moving.paceHistorySample(at: currentPoll))
            XCTAssertTrue(try observations.observe(windows: [moving], accountID: nil, at: currentPoll).isEmpty)
            XCTAssertEqual(store.series(for: meter), [oldSample])
        }

        let fixed = window(used: 0, end: newStart.addingTimeInterval(week))
        let anchorConfirmed = newStart.addingTimeInterval(1300)
        let fixedSample = try XCTUnwrap(fixed.paceHistorySample(at: anchorConfirmed))
        try store.append(fixedSample)
        _ = try observations.observe(windows: [fixed], accountID: nil, at: anchorConfirmed)
        XCTAssertEqual(store.series(for: meter), [fixedSample])
        XCTAssertEqual(store.archivedSeries(for: meter, startingAt: start), [oldSample])
        XCTAssertEqual(observations.allRecords().count, 2)
    }

    func testBrowserKeepsProviderWindowsAndCodexAccountsSeparate() throws {
        let store = PaceHistorySampleStore(fileURL: fileURL)
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let week: TimeInterval = 7 * 86_400
        let codex = PaceHistoryMeterId.codex("codex.secondary")
        func reading(_ meter: PaceHistoryMeterId, weekOffset: Int, account: String? = nil) -> PaceHistorySample {
            let periodStart = start.addingTimeInterval(Double(weekOffset) * week)
            return PaceHistorySample(meterId: meter, usedPct: 30, elapsedPct: 50,
                                     timestamp: periodStart.addingTimeInterval(week / 2), periodStart: periodStart,
                                     periodEnd: periodStart.addingTimeInterval(week), accountID: account)
        }

        let grok = reading(.grok, weekOffset: 0)
        let oldCodex = reading(codex, weekOffset: 0, account: "first")
        let currentCodex = reading(codex, weekOffset: 1, account: "first")
        let otherAccount = reading(codex, weekOffset: 1, account: "second")
        try store.append(contentsOf: [grok, oldCodex, currentCodex, otherAccount])

        XCTAssertEqual(store.activeSeries(accountID: "first"), [.grok: [grok], codex: [currentCodex]])
        XCTAssertEqual(store.activeSeries(accountID: "second"), [.grok: [grok], codex: [otherAccount]])
        XCTAssertEqual(store.activeSeries(accountID: nil), [.grok: [grok]])
        let previous = try XCTUnwrap(store.archivedPeriods(for: codex, accountID: "first").first)
        XCTAssertEqual(previous.start, oldCodex.periodStart)
        XCTAssertEqual(previous.end, oldCodex.periodEnd)
        XCTAssertTrue(previous.fullResolution)
        XCTAssertTrue(store.archivedPeriods(for: codex, accountID: "second").isEmpty)
    }

    func testAppendAndQueryByMeterId() throws {
        let store = PaceHistorySampleStore(fileURL: fileURL)
        let period = Date(timeIntervalSince1970: 1_700_000_000)
        let stamp = Date(timeIntervalSince1970: 1_700_086_400)

        try store.append(
            PaceHistorySample(
                meterId: .cursor,
                usedPct: 42,
                elapsedPct: 50,
                timestamp: stamp,
                periodStart: period
            )
        )
        try store.append(
            PaceHistorySample(
                meterId: .grok,
                usedPct: 10,
                elapsedPct: 20,
                timestamp: stamp,
                periodStart: period
            )
        )

        let cursor = store.series(for: .cursor)
        XCTAssertEqual(cursor.count, 1)
        XCTAssertEqual(cursor[0].usedPct, 42)
        XCTAssertEqual(cursor[0].elapsedPct, 50)
        XCTAssertEqual(cursor[0].timestamp, stamp)
        XCTAssertEqual(cursor[0].periodStart, period)

        XCTAssertEqual(store.series(for: .grok).count, 1)
        XCTAssertTrue(store.series(for: .other).isEmpty)
    }

    func testRollsSeriesWhenPeriodStartChanges() throws {
        let store = PaceHistorySampleStore(fileURL: fileURL)
        let periodA = Date(timeIntervalSince1970: 1_700_000_000)
        let periodB = Date(timeIntervalSince1970: 1_702_592_000)

        try store.append(
            PaceHistorySample(
                meterId: .cursor,
                usedPct: 80,
                elapsedPct: 90,
                timestamp: periodA.addingTimeInterval(100),
                periodStart: periodA
            )
        )
        try store.append(
            PaceHistorySample(
                meterId: .cursor,
                usedPct: 5,
                elapsedPct: 2,
                timestamp: periodB.addingTimeInterval(60),
                periodStart: periodB
            )
        )

        let series = store.series(for: .cursor)
        XCTAssertEqual(series.count, 1)
        XCTAssertEqual(series[0].usedPct, 5)
        XCTAssertEqual(series[0].periodStart, periodB)
    }

    func testRollIsPerMeter() throws {
        let store = PaceHistorySampleStore(fileURL: fileURL)
        let periodA = Date(timeIntervalSince1970: 1_700_000_000)
        let periodB = Date(timeIntervalSince1970: 1_702_592_000)

        try store.append(
            PaceHistorySample(
                meterId: .cursor,
                usedPct: 40,
                elapsedPct: 50,
                timestamp: periodA.addingTimeInterval(1),
                periodStart: periodA
            )
        )
        try store.append(
            PaceHistorySample(
                meterId: .other,
                usedPct: 30,
                elapsedPct: 50,
                timestamp: periodA.addingTimeInterval(1),
                periodStart: periodA
            )
        )
        try store.append(
            PaceHistorySample(
                meterId: .cursor,
                usedPct: 1,
                elapsedPct: 1,
                timestamp: periodB.addingTimeInterval(1),
                periodStart: periodB
            )
        )

        XCTAssertEqual(store.series(for: .cursor).map(\.usedPct), [1])
        XCTAssertEqual(store.series(for: .other).map(\.usedPct), [30])
    }

    func testGrokKeepsReadingsDuringInCycleResetAndArchivesTheCompletedWeek() throws {
        let store = PaceHistorySampleStore(fileURL: fileURL)
        // These rounded timestamps reproduce the one-millisecond difference from the report.
        let weekStart = Date(timeIntervalSinceReferenceDate: 817_376_527.379)
        let adjustedStart = Date(timeIntervalSinceReferenceDate: 817_376_527.380)
        let newWeek = weekStart.addingTimeInterval(7 * 86_400)
        func point(used: Double, start: Date, timestamp: Date) -> PaceHistorySample {
            PaceHistorySample(meterId: .grok, usedPct: used, elapsedPct: 40,
                              timestamp: timestamp, periodStart: start)
        }
        let accrued = point(used: 47.9, start: weekStart, timestamp: weekStart.addingTimeInterval(100))
        let inCycleReset = point(used: 0, start: adjustedStart, timestamp: weekStart.addingTimeInterval(200))
        try store.append(contentsOf: [accrued, inCycleReset])
        XCTAssertEqual(store.series(for: .grok).map(\.usedPct), [47.9, 0])
        XCTAssertEqual(store.series(for: .grok).map(\.periodStart), [weekStart, weekStart])
        XCTAssertTrue(store.archivedGrokPeriodStarts().isEmpty)

        let firstNewWeek = point(used: 3, start: newWeek, timestamp: newWeek.addingTimeInterval(200))
        try store.append(firstNewWeek)
        let reloaded = PaceHistorySampleStore(fileURL: fileURL)
        XCTAssertEqual(reloaded.series(for: .grok), [firstNewWeek])
        XCTAssertEqual(reloaded.archivedGrokPeriodStarts(), [weekStart])
        XCTAssertEqual(reloaded.archivedGrokSeries(startingAt: weekStart).map(\.usedPct), [47.9, 0])
        try reloaded.removeCodexHistory()
        XCTAssertEqual(reloaded.archivedGrokPeriodStarts(), [weekStart])
    }

    func testRetentionKeepsOnlyPreviousRawAndRetainsOlderGridAfterRelaunch() throws {
        let store = PaceHistorySampleStore(fileURL: fileURL)
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        func point(_ week: Int, _ elapsed: Double, _ used: Double) -> PaceHistorySample {
            let anchor = start.addingTimeInterval(Double(week) * 3600)
            return PaceHistorySample(meterId: .cursor, usedPct: used, elapsedPct: elapsed,
                timestamp: anchor.addingTimeInterval(elapsed * 36), periodStart: anchor,
                periodEnd: anchor.addingTimeInterval(3600))
        }
        let old = [point(0, 0.1, 0), point(0, 50.1, 45.333), point(0, 50.2, 61.333), point(0, 100, 100)]
        let previous = [point(1, 15.125, 19.333), point(1, 95.12, 41.333)]
        let current = point(2, 22.25, 24.75)
        try store.append(contentsOf: old + previous + [current])

        let reloaded = PaceHistorySampleStore(fileURL: fileURL)
        let options = reloaded.archivedPeriods(for: .cursor)
        XCTAssertEqual(options.map(\.fullResolution), [true, false])
        XCTAssertEqual(reloaded.archivedSeries(for: .cursor, startingAt: previous[0].periodStart), previous)
        let grid = reloaded.archivedSeries(for: .cursor, startingAt: start)
        XCTAssertEqual(grid.count, 3)
        XCTAssertEqual(grid[1].usedPct, 61, accuracy: 0.001)
        XCTAssertEqual(grid.last?.usedPct, 100)
        XCTAssertEqual(reloaded.series(for: .cursor), [current])
        XCTAssertGreaterThan(reloaded.storedBytes, 0)
        try reloaded.deleteHistory()
        let cleared = PaceHistorySampleStore(fileURL: fileURL)
        XCTAssertTrue(cleared.archivedPeriods(for: .cursor).isEmpty)
        XCTAssertTrue(cleared.series(for: .cursor).isEmpty)
    }

    func testCompactOnlyRolloverKeepsSummariesAndCanRestoreRawRetention() throws {
        let store = PaceHistorySampleStore(fileURL: fileURL)
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let duration: TimeInterval = 18_000
        let meter = PaceHistoryMeterId.codex("codex.primary")
        func point(window: Int, used: Double) -> PaceHistorySample {
            let anchor = start.addingTimeInterval(Double(window) * duration)
            return PaceHistorySample(meterId: meter, usedPct: used, elapsedPct: 50,
                timestamp: anchor.addingTimeInterval(duration / 2), periodStart: anchor,
                periodEnd: anchor.addingTimeInterval(duration), accountID: "acct")
        }
        let first = point(window: 0, used: 13.345)
        let second = point(window: 1, used: 41.333)
        let third = point(window: 2, used: 57.177)
        let fourth = point(window: 3, used: 61.333)
        try store.append(contentsOf: [first, second])
        XCTAssertEqual(store.archivedSeries(for: meter, startingAt: first.periodStart, accountID: "acct"), [first])

        try store.append(contentsOf: [third], keepPreviousFullResolution: false)
        let reloaded = PaceHistorySampleStore(fileURL: fileURL)
        XCTAssertEqual(reloaded.archivedPeriods(for: meter, accountID: "acct").map(\.fullResolution), [false, false])
        XCTAssertEqual(reloaded.series(for: meter), [third])
        for sample in [first, second] {
            let compact = reloaded.archivedSeries(for: meter, startingAt: sample.periodStart, accountID: "acct")
            XCTAssertEqual(compact.count, 1)
            XCTAssertEqual(compact.first?.usedPct ?? -1, sample.usedPct, accuracy: 0.51)
            XCTAssertNotEqual(compact, [sample])
        }

        try reloaded.append(contentsOf: [fourth], keepPreviousFullResolution: true)
        XCTAssertEqual(reloaded.archivedPeriods(for: meter, accountID: "acct").map(\.fullResolution), [true, false, false])
        XCTAssertEqual(reloaded.archivedSeries(for: meter, startingAt: third.periodStart, accountID: "acct"), [third])
    }

    func testCodableRoundTripViaFile() throws {
        let store = PaceHistorySampleStore(fileURL: fileURL)
        let period = Date(timeIntervalSince1970: 1_700_000_000)
        let stamp = Date(timeIntervalSince1970: 1_700_010_000)

        try store.append(
            PaceHistorySample(
                meterId: .other,
                usedPct: 12.5,
                elapsedPct: 33.3,
                timestamp: stamp,
                periodStart: period
            )
        )

        let reloaded = PaceHistorySampleStore(fileURL: fileURL)
        let series = reloaded.series(for: .other)
        XCTAssertEqual(series.count, 1)
        XCTAssertEqual(series[0].meterId, .other)
        XCTAssertEqual(series[0].usedPct, 12.5, accuracy: 0.0001)
        XCTAssertEqual(series[0].elapsedPct, 33.3, accuracy: 0.0001)
        XCTAssertEqual(series[0].timestamp, stamp)
        XCTAssertEqual(series[0].periodStart, period)
    }

    func testAppendMultiplePreservesOrder() throws {
        let store = PaceHistorySampleStore(fileURL: fileURL)
        let period = Date(timeIntervalSince1970: 1_700_000_000)

        try store.append(
            PaceHistorySample(
                meterId: .grok,
                usedPct: 10,
                elapsedPct: 10,
                timestamp: period.addingTimeInterval(100),
                periodStart: period
            )
        )
        try store.append(
            PaceHistorySample(
                meterId: .grok,
                usedPct: 20,
                elapsedPct: 25,
                timestamp: period.addingTimeInterval(200),
                periodStart: period
            )
        )

        XCTAssertEqual(store.series(for: .grok).map(\.usedPct), [10, 20])
    }
}
