import XCTest
@testable import QuotAICore

final class CodexWindowObservationStoreTests: XCTestCase {
    private var fileURL: URL!

    override func setUp() {
        super.setUp()
        fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("codex-obs-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: fileURL)
        super.tearDown()
    }

    func testStableUpdateMutatesSameRecord() throws {
        let store = CodexWindowObservationStore(fileURL: fileURL)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let resets = t0.addingTimeInterval(5 * 3600)
        let first = CodexQuotaWindow(
            id: "codex.primary",
            bucketName: "Codex",
            slot: "primary",
            usedPercent: 10,
            duration: 5 * 3600,
            resetsAt: resets
        )
        try store.observe(windows: [first], accountID: "acct", at: t0)
        XCTAssertEqual(store.allRecords().count, 1)

        var second = first
        second.usedPercent = 40
        try store.observe(windows: [second], accountID: "acct", at: t0.addingTimeInterval(60))
        let records = store.allRecords()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].usedPercent, 40)
        XCTAssertEqual(records[0].transition, .stableUpdate)
        XCTAssertEqual(records[0].coverage, .dated)
    }

    func testWeeklySlicesIncludeLiveWindowAndExcludeIdleAndUnrelatedWindows() throws {
        let week = Date(timeIntervalSince1970: 1_700_000_000)
        let weekEnd = week.addingTimeInterval(7 * 86_400)
        func record(id: String = "codex.primary", hours: Double, used: Double) -> CodexWindowObservationRecord {
            let end = week.addingTimeInterval(hours * 3_600)
            return CodexWindowObservationRecord(accountID: "acct", windowID: id, bucketName: "Codex",
                durationSeconds: 5 * 3_600, resetsAt: end, usedPercent: used, observedAt: end,
                transition: .stableUpdate, coverage: .dated)
        }
        let first = record(hours: 2, used: 15)
        let storedLive = record(hours: 6, used: 20)
        let liveEnd = try XCTUnwrap(storedLive.resetsAt).addingTimeInterval(20)
        let live = CodexQuotaWindow(id: "codex.primary", bucketName: "Codex", slot: "primary",
            usedPercent: 32, duration: 5 * 3_600, resetsAt: liveEnd)
        let windows = CodexWeeklyShortWindow.overlapping(weeklyStart: week, weeklyEnd: weekEnd,
            records: [record(hours: -1, used: 5), record(hours: 25, used: 0),
                      record(id: "research.primary", hours: 30, used: 10), first, storedLive], live: live)
        XCTAssertEqual(windows.count, 2)
        XCTAssertEqual(windows.last?.end, liveEnd)
        XCTAssertEqual(windows.last?.usedPercent, 32)
        let earliest = try XCTUnwrap(windows.first)
        let span = try XCTUnwrap(CodexFiveHourWeeklyRatioChartSpan.elapsedPercentSpan(
            start: earliest.start, end: earliest.end, periodStart: week, periodEnd: weekEnd))
        XCTAssertEqual(span.lo, 0)
        XCTAssertEqual(span.hi, 2.0 / 168 * 100, accuracy: 1e-9)
    }

    func testAdvancedHistoryCombinesByResetAndAccountAndKeepsStandaloneRecordsInOrder() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let reset = start.addingTimeInterval(10 * 3600)
        let observation = CodexWindowObservationRecord(accountID: "acct", windowID: "codex.primary",
            bucketName: "Codex", durationSeconds: 5 * 3600, resetsAt: reset, usedPercent: 24,
            observedAt: reset, transition: .stableUpdate, coverage: .dated)
        let windows = CodexWeeklyShortWindow.overlapping(
            weeklyStart: start, weeklyEnd: start.addingTimeInterval(7 * 86_400), records: [observation], live: nil
        )
        let matching = ratio(end: reset.addingTimeInterval(40), closedAt: reset.addingTimeInterval(900), accountID: "acct")
        let otherAccount = ratio(end: reset, closedAt: reset.addingTimeInterval(200), accountID: "other")
        let outside = ratio(end: start.addingTimeInterval(-1), closedAt: start.addingTimeInterval(7200), accountID: "acct")
        let legacy = ratio(end: nil, closedAt: reset.addingTimeInterval(3600), accountID: "acct")

        let rows = CodexAdvancedWindow.rows(windows: windows, ratios: [legacy, otherAccount, matching, outside])
        XCTAssertEqual(rows.map(\.id), [.ratio(outside.id), .observed(reset), .ratio(otherAccount.id), .ratio(legacy.id)])
        XCTAssertEqual(rows[1].ratio?.id, matching.id)
        XCTAssertEqual(rows[1].observed?.usedPercent, 24)
        XCTAssertNil(rows[2].observed)

        let observationsOnly = CodexAdvancedWindow.rows(windows: windows, ratios: [])
        XCTAssertEqual(observationsOnly.map(\.id), [.observed(reset)])
        XCTAssertNil(observationsOnly[0].ratio)
    }

    func testAdvancedHistoryCollapsesCloseAnchorsAndDiscardsPrematureCloses() {
        let end = Date(timeIntervalSince1970: 1_700_000_000)
        let window = CodexWeeklyShortWindow(start: end.addingTimeInterval(-18_000), end: end,
            usedPercent: 25, accountID: "acct")
        let nearest = ratio(end: end.addingTimeInterval(5), closedAt: end.addingTimeInterval(5_000), accountID: "acct")
        let laterRead = ratio(end: end.addingTimeInterval(30), closedAt: end.addingTimeInterval(6_000), accountID: "acct")
        var premature = ratio(end: end, closedAt: end.addingTimeInterval(-3_600), accountID: "acct")
        premature.peak5h = 100
        let rows = CodexAdvancedWindow.rows(windows: [window], ratios: [laterRead, nearest, premature])
        XCTAssertEqual(rows.map(\.id), [.observed(end)])
        XCTAssertEqual(rows.first?.ratio?.id, nearest.id)
        XCTAssertEqual(CodexAdvancedWindow.rows(windows: [], ratios: [laterRead, nearest, premature]).count, 1)
    }

    func testIntersectingKeepsOnlyCurrentWeekFiveHourRows() {
        let weekStart = Date(timeIntervalSince1970: 1_700_000_000)
        let weekEnd = weekStart.addingTimeInterval(7 * 86_400)
        let insideEnd = weekStart.addingTimeInterval(20 * 3600)
        let outsideEnd = weekStart.addingTimeInterval(-2 * 3600)
        let inside = CodexWeeklyShortWindow(
            start: insideEnd.addingTimeInterval(-18_000), end: insideEnd, usedPercent: 40, accountID: "acct"
        )
        let outside = CodexWeeklyShortWindow(
            start: outsideEnd.addingTimeInterval(-18_000), end: outsideEnd, usedPercent: 10, accountID: "acct"
        )
        let rows = CodexAdvancedWindow.rows(windows: [outside, inside], ratios: [])
        let filtered = CodexAdvancedWindow.intersecting(weekStart: weekStart, weekEnd: weekEnd, rows: rows)
        XCTAssertEqual(filtered.map(\.id), [.observed(insideEnd)])
        XCTAssertTrue(
            CodexAdvancedWindow.intersecting(weekStart: weekEnd, weekEnd: weekStart, rows: rows).isEmpty
        )
    }

    func testSplitKeepsTheWholeWindowAndSeparatesWeeklyReadings() throws {
        let reset = Date(timeIntervalSince1970: 1_700_000_000)
        let duration = CodexFiveHourWeeklyRatioWindows.longTarget
        let prior = try XCTUnwrap(CodexWeeklyHistoryPeriod(
            windowID: "codex.secondary", duration: duration, resetsAt: reset
        ))
        let current = try XCTUnwrap(CodexWeeklyHistoryPeriod(
            windowID: "codex.secondary", duration: duration, resetsAt: reset.addingTimeInterval(duration + 34)
        ))
        let interval = DateInterval(start: reset.addingTimeInterval(-7_200), end: reset.addingTimeInterval(10_800))
        let split = try XCTUnwrap(CodexWeeklyWindowSplit.resolve(short: interval, weeks: [prior, current]))
        XCTAssertEqual(split.before.interval.duration, 7_200)
        XCTAssertEqual(split.after.interval.duration, 10_800)
        XCTAssertEqual(split.before.week, prior)
        XCTAssertEqual(split.after.week, current)
        XCTAssertEqual(current.previous(in: [prior, current]), prior)
        func reading(_ percent: Double, at offset: TimeInterval, week: CodexWeeklyHistoryPeriod) -> PaceHistorySample {
            PaceHistorySample(meterId: .codex(week.windowID), usedPct: percent, elapsedPct: 0,
                timestamp: reset.addingTimeInterval(offset), periodStart: week.start)
        }
        let samples = [reading(60, at: -7_500, week: prior), reading(70, at: -120, week: prior),
                       reading(4, at: 9_000, week: current), reading(8, at: 11_000, week: current)]
        XCTAssertEqual(split.before.weeklyChange(in: samples, asOf: interval.end, startsAtReset: false), 10)
        XCTAssertEqual(split.after.weeklyChange(in: samples, asOf: interval.end, startsAtReset: true), 4)
        XCTAssertNil(split.before.weeklyChange(in: Array(samples.dropFirst()), asOf: interval.end, startsAtReset: false))
        XCTAssertNil(split.after.weeklyChange(in: samples, asOf: reset, startsAtReset: true))
        let onlyCurrent = try XCTUnwrap(CodexWeeklyWindowSplit.resolve(short: interval, weeks: [current]))
        XCTAssertNil(onlyCurrent.before.week)
        XCTAssertEqual(onlyCurrent.after.interval.start, current.start)
    }

    private func ratio(end: Date?, closedAt: Date, accountID: String) -> CodexFiveHourWeeklyRatioRecord {
        CodexFiveHourWeeklyRatioRecord(closedAt: closedAt, accountID: accountID, peak5h: 24,
            weeklyStart: 39, weeklyEnd: 45, weeklyDelta: 6, impliedWeeklyPctForFull5h: 25,
            shortResetsAt: end, longResetsAt: nil, sampleComplete: true, incompleteReason: nil)
    }

    func testIdleUnstartedShortWindowDriftDoesNotRecord() throws {
        let store = CodexWindowObservationStore(fileURL: fileURL)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        // Codex reports ~5h left with 0% until first use; resetsAt drifts each poll.
        for offset in stride(from: 0, through: 3_600, by: 600) {
            let stamp = t0.addingTimeInterval(TimeInterval(offset))
            let idle = CodexQuotaWindow(
                id: "codex.primary",
                bucketName: "Codex",
                slot: "primary",
                usedPercent: 0,
                duration: 5 * 3600,
                resetsAt: stamp.addingTimeInterval(5 * 3600)
            )
            try store.observe(windows: [idle], accountID: "acct", at: stamp)
        }
        XCTAssertTrue(
            store.allRecords().isEmpty,
            "idle floating 5h resetsAt must not create observation history"
        )

        let weekly = CodexQuotaWindow(
            id: "codex.secondary",
            bucketName: "Codex",
            slot: "secondary",
            usedPercent: 12,
            duration: 7 * 24 * 3600,
            resetsAt: t0.addingTimeInterval(7 * 24 * 3600)
        )
        try store.observe(windows: [weekly], accountID: "acct", at: t0)
        XCTAssertEqual(store.allRecords().map(\.windowID), ["codex.secondary"])
    }

    func testObservedRolloverAppendsNewRecord() throws {
        let store = CodexWindowObservationStore(fileURL: fileURL)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let firstReset = t0.addingTimeInterval(100)
        let first = CodexQuotaWindow(
            id: "codex.primary",
            bucketName: "Codex",
            slot: "primary",
            usedPercent: 90,
            duration: 5 * 3600,
            resetsAt: firstReset
        )
        try store.observe(windows: [first], accountID: "acct", at: t0)

        let after = firstReset.addingTimeInterval(10)
        let next = CodexQuotaWindow(
            id: "codex.primary",
            bucketName: "Codex",
            slot: "primary",
            usedPercent: 5,
            duration: 5 * 3600,
            resetsAt: after.addingTimeInterval(5 * 3600)
        )
        try store.observe(windows: [next], accountID: "acct", at: after)
        let records = store.allRecords()
        XCTAssertEqual(records.count, 2)
        XCTAssertEqual(records[1].transition, .observedRollover)
    }

    func testScheduleChangeBeforeEnd() throws {
        let previous = Date(timeIntervalSince1970: 2_000)
        let next = Date(timeIntervalSince1970: 1_500)
        let observed = Date(timeIntervalSince1970: 1_000)
        let kind = CodexWindowObservationClassifier.transition(
            previousResetsAt: previous,
            previousDuration: 3600,
            nextResetsAt: next,
            nextDuration: 3600,
            observedAt: observed
        )
        XCTAssertEqual(kind, .scheduleChange)
    }

    func testOneSecondAnchorJitterIsStableUpdate() {
        let previous = Date(timeIntervalSince1970: 2_000)
        let next = previous.addingTimeInterval(1)
        let kind = CodexWindowObservationClassifier.transition(
            previousResetsAt: previous,
            previousDuration: 7 * 24 * 3600,
            nextResetsAt: next,
            nextDuration: 7 * 24 * 3600,
            observedAt: previous.addingTimeInterval(-2 * 24 * 3600)
        )
        XCTAssertEqual(kind, .stableUpdate)
    }

    func testOneSecondResetsAtJitterUpdatesInPlace() throws {
        let store = CodexWindowObservationStore(fileURL: fileURL)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let resets = t0.addingTimeInterval(7 * 24 * 3600)
        let first = CodexQuotaWindow(
            id: "codex.secondary",
            bucketName: "Codex",
            slot: "secondary",
            usedPercent: 30,
            duration: 7 * 24 * 3600,
            resetsAt: resets
        )
        try store.observe(windows: [first], accountID: "acct", at: t0)
        var second = first
        second.resetsAt = resets.addingTimeInterval(1)
        second.usedPercent = 32
        try store.observe(windows: [second], accountID: "acct", at: t0.addingTimeInterval(60))
        let records = store.allRecords()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].usedPercent, 32)
        XCTAssertEqual(records[0].resetsAt, resets.addingTimeInterval(1))
    }

    func testLoadPurgesIdleUnstartedShortRecords() throws {
        let t0 = Date()
        let idle = CodexWindowObservationRecord(
            accountID: "acct",
            windowID: "codex.primary",
            bucketName: "Codex",
            durationSeconds: 5 * 3600,
            resetsAt: t0.addingTimeInterval(5 * 3600),
            usedPercent: 0,
            observedAt: t0,
            transition: .scheduleChange,
            coverage: .dated
        )
        let real = CodexWindowObservationRecord(
            accountID: "acct",
            windowID: "codex.primary",
            bucketName: "Codex",
            durationSeconds: 5 * 3600,
            resetsAt: t0.addingTimeInterval(-1_000),
            usedPercent: 42,
            observedAt: t0.addingTimeInterval(-1_000),
            transition: .observedRollover,
            coverage: .dated
        )
        struct Payload: Codable { var records: [CodexWindowObservationRecord] }
        try JSONEncoder().encode(Payload(records: [idle, real])).write(to: fileURL)
        let store = CodexWindowObservationStore(fileURL: fileURL)
        let records = store.allRecords()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].usedPercent, 42)

        let reloaded = CodexWindowObservationStore(fileURL: fileURL)
        XCTAssertEqual(reloaded.allRecords().count, 1)
    }

    func testPruneCollapsesNearDuplicateAnchorsOnDisk() throws {
        let t0 = Date()
        let resets = t0.addingTimeInterval(7 * 24 * 3600)
        let older = CodexWindowObservationRecord(
            accountID: "acct",
            windowID: "codex.secondary",
            bucketName: "Codex",
            durationSeconds: 7 * 24 * 3600,
            resetsAt: resets,
            usedPercent: 30,
            observedAt: t0.addingTimeInterval(-120),
            transition: .stableUpdate,
            coverage: .dated
        )
        let newer = CodexWindowObservationRecord(
            accountID: "acct",
            windowID: "codex.secondary",
            bucketName: "Codex",
            durationSeconds: 7 * 24 * 3600,
            resetsAt: resets.addingTimeInterval(1),
            usedPercent: 32,
            observedAt: t0,
            transition: .scheduleChange,
            coverage: .dated
        )
        struct Payload: Codable { var records: [CodexWindowObservationRecord] }
        let data = try JSONEncoder().encode(Payload(records: [older, newer]))
        try data.write(to: fileURL)
        let store = CodexWindowObservationStore(fileURL: fileURL)
        let records = store.allRecords()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].usedPercent, 32)
    }

    func testCoverageRejectsNonOrdinaryBuckets() {
        XCTAssertEqual(
            CodexWindowObservationClassifier.coverage(
                durationSeconds: 3600,
                resetsAt: Date(),
                usedPercent: 10,
                windowID: "another.primary"
            ),
            .rejectedAmbiguous
        )
        XCTAssertEqual(
            CodexWindowObservationClassifier.coverage(
                durationSeconds: nil,
                resetsAt: nil,
                usedPercent: 10,
                windowID: "codex.primary"
            ),
            .undated
        )
    }

    func testObservationsKeepOlderRecordsUntilManualTrim() throws {
        let store = CodexWindowObservationStore(fileURL: fileURL)
        let now = Date()
        let old = now.addingTimeInterval(-(91 * 24 * 60 * 60))
        let stale = CodexQuotaWindow(
            id: "codex.primary",
            bucketName: "Codex",
            slot: "primary",
            usedPercent: 1,
            duration: 5 * 3600,
            resetsAt: old.addingTimeInterval(5 * 3600)
        )
        try store.observe(windows: [stale], accountID: "acct", at: old)
        XCTAssertEqual(store.allRecords().count, 1)

        let fresh = CodexQuotaWindow(
            id: "codex.secondary",
            bucketName: "Codex",
            slot: "secondary",
            usedPercent: 2,
            duration: 7 * 86400,
            resetsAt: now.addingTimeInterval(7 * 86400)
        )
        try store.observe(windows: [fresh], accountID: "acct", at: now)
        XCTAssertEqual(CodexWindowObservationStore(fileURL: fileURL).allRecords().count, 2)
        try store.trim(before: now, accountID: "other")
        XCTAssertEqual(store.allRecords().count, 2)
        try store.trim(before: now, accountID: "acct")
        let ids = Set(CodexWindowObservationStore(fileURL: fileURL).allRecords().map(\.windowID))
        XCTAssertEqual(ids, ["codex.secondary"])
    }

    func testRemoveAllPurgesDisk() throws {
        let store = CodexWindowObservationStore(fileURL: fileURL)
        let now = Date()
        let window = CodexQuotaWindow(
            id: "codex.primary",
            bucketName: "Codex",
            slot: "primary",
            usedPercent: 12,
            duration: 5 * 3600,
            resetsAt: now.addingTimeInterval(1000)
        )
        try store.observe(windows: [window], accountID: "a", at: now)
        try store.removeAll()
        XCTAssertTrue(store.allRecords().isEmpty)

        let reloaded = CodexWindowObservationStore(fileURL: fileURL)
        XCTAssertTrue(reloaded.allRecords().isEmpty)
    }

    func testBillingCycleDatesUnavailableWithoutRenewal() {
        XCTAssertEqual(CodexBillingCycleDates.resolve(renewalDate: nil), .unavailable)
        XCTAssertFalse(CodexBillingCycleDates.resolve(renewalDate: nil).isAvailable)
    }

    func testBillingCycleDatesUsesMonthlyAnniversaryContainingNow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        // Entered renewal Dec 14; "now" Nov 25 → cycle Nov 14 – Dec 14.
        let renewal = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14))!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 16))!
        let dates = CodexBillingCycleDates.resolve(renewalDate: renewal, now: now, calendar: calendar)
        guard case .known(let start, let end) = dates else {
            return XCTFail("expected known cycle")
        }
        XCTAssertEqual(calendar.startOfDay(for: start), calendar.date(from: DateComponents(year: 2026, month: 11, day: 14)))
        XCTAssertEqual(calendar.startOfDay(for: end), calendar.date(from: DateComponents(year: 2026, month: 12, day: 14)))
    }

    func testBillingCycleDatesRollsForwardAfterRenewalDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let renewal = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14))!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 9))!
        let dates = CodexBillingCycleDates.resolve(renewalDate: renewal, now: now, calendar: calendar)
        guard case .known(let start, let end) = dates else {
            return XCTFail("expected known cycle")
        }
        XCTAssertEqual(calendar.startOfDay(for: start), calendar.date(from: DateComponents(year: 2026, month: 12, day: 14)))
        XCTAssertEqual(calendar.startOfDay(for: end), calendar.date(from: DateComponents(year: 2027, month: 1, day: 14)))
    }

    func testBillingCycleDatesPullsBackFarFutureRenewal() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let renewal = calendar.date(from: DateComponents(year: 2027, month: 3, day: 14))!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 12))!
        let dates = CodexBillingCycleDates.resolve(renewalDate: renewal, now: now, calendar: calendar)
        guard case .known(let start, let end) = dates else {
            return XCTFail("expected known cycle")
        }
        XCTAssertEqual(calendar.startOfDay(for: start), calendar.date(from: DateComponents(year: 2026, month: 11, day: 14)))
        XCTAssertEqual(calendar.startOfDay(for: end), calendar.date(from: DateComponents(year: 2026, month: 12, day: 14)))
    }
}
