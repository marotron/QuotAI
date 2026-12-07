import Foundation
import XCTest
@testable import QuotAICore

final class CodexFiveHourWeeklyRatioTests: XCTestCase {
    private let shortDuration: TimeInterval = 5 * 3600
    private let longDuration: TimeInterval = 7 * 86400
    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    private func window(
        id: String,
        slot: String,
        used: Double?,
        duration: TimeInterval?,
        resetsAt: Date?
    ) -> CodexQuotaWindow {
        CodexQuotaWindow(
            id: id,
            bucketName: "Codex",
            slot: slot,
            usedPercent: used,
            duration: duration,
            resetsAt: resetsAt
        )
    }

    private func weeklySample(_ used: Double, at stamp: Date, periodStart: Date? = nil) -> PaceHistorySample {
        PaceHistorySample(meterId: .codex("codex.secondary"), usedPct: used,
            elapsedPct: 0, timestamp: stamp, periodStart: periodStart ?? t0.addingTimeInterval(-86_400))
    }

    // MARK: - Window pair by duration

    func testSelectsShortAndLongWindowsByDurationNotSlot() {
        let short = window(
            id: "codex.secondary",
            slot: "secondary",
            used: 10,
            duration: shortDuration,
            resetsAt: t0.addingTimeInterval(shortDuration)
        )
        let long = window(
            id: "codex.primary",
            slot: "primary",
            used: 20,
            duration: longDuration,
            resetsAt: t0.addingTimeInterval(longDuration)
        )
        let pair = CodexFiveHourWeeklyRatioWindows.selectPair(from: [long, short])
        XCTAssertEqual(pair?.short.id, "codex.secondary")
        XCTAssertEqual(pair?.long.id, "codex.primary")
    }

    func testSelectPairReturnsNilWithoutMatchingDurations() {
        let onlyShort = window(
            id: "codex.primary",
            slot: "primary",
            used: 10,
            duration: shortDuration,
            resetsAt: t0.addingTimeInterval(1_000)
        )
        XCTAssertNil(CodexFiveHourWeeklyRatioWindows.selectPair(from: [onlyShort]))
        XCTAssertNil(CodexFiveHourWeeklyRatioWindows.selectPair(from: []))
    }

    func testRatioPairDoesNotUseWeeklyWindowFromAnotherBucket() {
        let short = window(id: "codex.primary", slot: "primary", used: 10, duration: shortDuration, resetsAt: t0)
        let additional = window(id: "research.secondary", slot: "secondary", used: 5, duration: longDuration, resetsAt: t0)
        let weekly = window(id: "codex.secondary", slot: "secondary", used: 20, duration: longDuration, resetsAt: t0)
        XCTAssertNil(CodexFiveHourWeeklyRatioWindows.selectPair(from: [short, additional]))
        XCTAssertEqual(CodexFiveHourWeeklyRatioWindows.selectPair(from: [additional, short, weekly])?.long.id, weekly.id)
        XCTAssertEqual(CodexFiveHourWeeklyRatioWindows.weeklyWindow(from: [additional, weekly])?.id, weekly.id)
    }

    func testEarlierWeeklyResetStaysDueUntilWeeklyReadingChanges() {
        let short = window(id: "codex.primary", slot: "primary", used: 68,
            duration: shortDuration, resetsAt: t0.addingTimeInterval(12_600))
        let weekEnd = t0.addingTimeInterval(180)
        var weekly = window(id: "codex.secondary", slot: "secondary", used: 70,
            duration: longDuration, resetsAt: weekEnd)

        XCTAssertEqual(CodexFiveHourWeeklyRatioWindows.earlierWeeklyReset(
            for: short.id, in: [short, weekly], at: t0), weekEnd)
        XCTAssertEqual(CodexFiveHourWeeklyRatioWindows.earlierWeeklyReset(
            for: short.id, in: [short, weekly], at: weekEnd.addingTimeInterval(60)), weekEnd)
        XCTAssertNil(CodexFiveHourWeeklyRatioWindows.earlierWeeklyReset(
            for: weekly.id, in: [short, weekly], at: t0))
        weekly.resetsAt = weekEnd.addingTimeInterval(longDuration)
        XCTAssertNil(CodexFiveHourWeeklyRatioWindows.earlierWeeklyReset(
            for: short.id, in: [short, weekly], at: weekEnd.addingTimeInterval(60)))
    }

    func testEarlierWeeklyResetIgnoresIdleAndUnrelatedWindows() {
        var short = window(id: "codex.secondary", slot: "secondary", used: 0,
            duration: shortDuration, resetsAt: t0.addingTimeInterval(shortDuration))
        var weekly = window(id: "codex.primary", slot: "primary", used: 70,
            duration: longDuration, resetsAt: t0.addingTimeInterval(180))
        XCTAssertNil(CodexFiveHourWeeklyRatioWindows.earlierWeeklyReset(
            for: short.id, in: [short, weekly], at: t0))
        short.usedPercent = 68
        short.resetsAt = t0.addingTimeInterval(12_600)
        XCTAssertEqual(CodexFiveHourWeeklyRatioWindows.earlierWeeklyReset(
            for: short.id, in: [short, weekly], at: t0), weekly.resetsAt)
        weekly.id = "research.primary"
        XCTAssertNil(CodexFiveHourWeeklyRatioWindows.earlierWeeklyReset(
            for: short.id, in: [short, weekly], at: t0))
        weekly.id = "codex.primary"
        weekly.resetsAt = t0.addingTimeInterval(-7_200)
        XCTAssertNil(CodexFiveHourWeeklyRatioWindows.earlierWeeklyReset(
            for: short.id, in: [short, weekly], at: t0))
        weekly.resetsAt = short.resetsAt
        XCTAssertNil(CodexFiveHourWeeklyRatioWindows.earlierWeeklyReset(
            for: short.id, in: [short, weekly], at: t0))
    }

    // MARK: - Hide unstarted short window

    func testMenuBarSplitUsesOnlyVisibleOrdinaryWindows() {
        let short = window(id: "codex.secondary", slot: "secondary", used: 0, duration: shortDuration, resetsAt: nil)
        let weekly = window(id: "codex.primary", slot: "primary", used: 28, duration: longDuration, resetsAt: nil)
        let extraShort = window(id: "research.primary", slot: "primary", used: 10, duration: shortDuration, resetsAt: nil)
        let windows = [extraShort, weekly, short]

        let pair = CodexFiveHourWeeklyRatioWindows.menuBarSplitPair(from: windows)
        XCTAssertEqual(pair?.short.id, short.id)
        XCTAssertEqual(pair?.long.id, weekly.id)
        XCTAssertNil(CodexFiveHourWeeklyRatioWindows.menuBarSplitPair(from: [extraShort, weekly]))
        let visible = CodexFiveHourWeeklyRatioWindows.displayWindows(
            windows, hideUnstartedShort: true, at: t0
        )
        XCTAssertNil(CodexFiveHourWeeklyRatioWindows.menuBarSplitPair(from: visible))
    }

    func testIdleMenuBarLayoutCanExpandOrKeepEitherSplitPresentation() {
        let idle = window(
            id: "codex.primary", slot: "primary", used: 0, duration: shortDuration,
            resetsAt: t0.addingTimeInterval(shortDuration)
        )
        var unavailable = idle
        unavailable.usedPercent = nil
        var started = idle
        started.usedPercent = 0.1

        for hide in [false, true] {
            XCTAssertEqual(CodexFiveHourWeeklyRatioWindows.menuBarSplitLayout(
                short: idle, hideUnstartedShort: hide, expandIdle: true, at: t0), .fullWeekly)
            XCTAssertEqual(CodexFiveHourWeeklyRatioWindows.menuBarSplitLayout(
                short: unavailable, hideUnstartedShort: hide, expandIdle: true, at: t0), .fullWeekly)
            XCTAssertEqual(CodexFiveHourWeeklyRatioWindows.menuBarSplitLayout(
                short: idle, hideUnstartedShort: hide, expandIdle: false, at: t0), .split(showShort: !hide))
            for expand in [false, true] {
                XCTAssertEqual(CodexFiveHourWeeklyRatioWindows.menuBarSplitLayout(
                    short: started, hideUnstartedShort: hide, expandIdle: expand, at: t0), .split(showShort: true))
            }
        }
    }

    func testDisplayWindowsHidesIdleShortWhenEnabled() {
        let short = window(
            id: "codex.primary",
            slot: "primary",
            used: 0,
            duration: shortDuration,
            resetsAt: t0.addingTimeInterval(shortDuration)
        )
        let long = window(
            id: "codex.secondary",
            slot: "secondary",
            used: 28,
            duration: longDuration,
            resetsAt: t0.addingTimeInterval(longDuration)
        )
        let raw = [short, long]
        XCTAssertEqual(
            CodexFiveHourWeeklyRatioWindows.displayWindows(raw, hideUnstartedShort: false, at: t0).map(\.id),
            ["codex.primary", "codex.secondary"]
        )
        XCTAssertEqual(
            CodexFiveHourWeeklyRatioWindows.displayWindows(raw, hideUnstartedShort: true, at: t0).map(\.id),
            ["codex.secondary"]
        )
    }

    func testDisplayWindowsKeepsShortOnceUsageStarts() {
        let short = window(
            id: "codex.primary",
            slot: "primary",
            used: 0.1,
            duration: shortDuration,
            resetsAt: t0.addingTimeInterval(shortDuration)
        )
        let long = window(
            id: "codex.secondary",
            slot: "secondary",
            used: 28,
            duration: longDuration,
            resetsAt: t0.addingTimeInterval(longDuration)
        )
        XCTAssertEqual(
            CodexFiveHourWeeklyRatioWindows.displayWindows(
                [short, long], hideUnstartedShort: true, at: t0
            ).map(\.id),
            ["codex.primary", "codex.secondary"]
        )
    }

    func testDisplayWindowsKeepsShortWhenCountdownUnderFullDuration() {
        // 4h 55m remaining with 0% used → Codex already anchored the short window.
        let short = window(
            id: "codex.primary",
            slot: "primary",
            used: 0,
            duration: shortDuration,
            resetsAt: t0.addingTimeInterval(shortDuration - 5 * 60)
        )
        let long = window(
            id: "codex.secondary",
            slot: "secondary",
            used: 28,
            duration: longDuration,
            resetsAt: t0.addingTimeInterval(longDuration)
        )
        XCTAssertFalse(CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(short, at: t0))
        XCTAssertEqual(
            CodexFiveHourWeeklyRatioWindows.displayWindows(
                [short, long], hideUnstartedShort: true, at: t0
            ).map(\.id),
            ["codex.primary", "codex.secondary"]
        )
    }

    func testUnstartedShortKeepsNearFullCountdownAsIdle() {
        let slack = CodexFiveHourWeeklyRatioWindows.shortStartedRemainingSlack
        let short = window(
            id: "codex.primary",
            slot: "primary",
            used: 0,
            duration: shortDuration,
            resetsAt: t0.addingTimeInterval(shortDuration - slack + 1)
        )
        XCTAssertTrue(CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(short, at: t0))
    }

    /// Floating idle poll anchored at read time; wall clock alone must not unhide the short window.
    func testUnstartedShortIgnoresLocalCountdownDriftAfterFullLengthRead() {
        let readAt = t0
        let short = window(
            id: "codex.primary",
            slot: "primary",
            used: 0,
            duration: shortDuration,
            resetsAt: readAt.addingTimeInterval(shortDuration)
        )
        let later = readAt.addingTimeInterval(3 * 60)
        XCTAssertTrue(
            CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(short, at: readAt),
            "full-length remaining at the quota read stays idle"
        )
        XCTAssertFalse(
            CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(short, at: later),
            "evaluating the same snapshot against wall clock would wrongly look started"
        )
        XCTAssertEqual(
            CodexFiveHourWeeklyRatioWindows.displayWindows(
                [short], hideUnstartedShort: true, at: readAt
            ).map(\.id),
            [],
            "display must use the read stamp so local drift keeps the bar hidden"
        )
        XCTAssertEqual(
            CodexFiveHourWeeklyRatioWindows.menuBarSplitLayout(
                short: short, hideUnstartedShort: true, expandIdle: true, at: readAt
            ),
            .fullWeekly
        )
    }

    func testUnstartedShortTreatsMissingUsageAsIdle() {
        let short = window(
            id: "codex.primary",
            slot: "primary",
            used: nil,
            duration: shortDuration,
            resetsAt: t0.addingTimeInterval(shortDuration)
        )
        XCTAssertTrue(CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(short, at: t0))
        XCTAssertFalse(
            CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(
                window(
                    id: "codex.secondary",
                    slot: "secondary",
                    used: 0,
                    duration: longDuration,
                    resetsAt: t0.addingTimeInterval(longDuration)
                ),
                at: t0
            )
        )
    }

    // MARK: - Open → observe → close

    func testClosesPeriodWhenShortResetsAtChanges() {
        let tracker = CodexFiveHourWeeklyRatioTracker()
        let shortResetA = t0.addingTimeInterval(shortDuration)
        let shortResetB = shortResetA.addingTimeInterval(shortDuration)
        let longReset = t0.addingTimeInterval(longDuration - 86_400)

        let first = [
            window(id: "codex.primary", slot: "primary", used: 40, duration: shortDuration, resetsAt: shortResetA),
            window(id: "codex.secondary", slot: "secondary", used: 10, duration: longDuration, resetsAt: longReset),
        ]
        XCTAssertNil(tracker.observe(windows: first, accountID: "acct", at: t0,
            weeklyHistory: [weeklySample(10, at: t0.addingTimeInterval(-60))]))

        let mid = [
            window(id: "codex.primary", slot: "primary", used: 97, duration: shortDuration, resetsAt: shortResetA),
            window(id: "codex.secondary", slot: "secondary", used: 28.4, duration: longDuration, resetsAt: longReset),
        ]
        XCTAssertNil(tracker.observe(windows: mid, accountID: "acct", at: t0.addingTimeInterval(3_600)))

        let closed = [
            window(id: "codex.primary", slot: "primary", used: 1, duration: shortDuration, resetsAt: shortResetB),
            window(id: "codex.secondary", slot: "secondary", used: 28.4, duration: longDuration, resetsAt: longReset),
        ]
        let record = tracker.observe(windows: closed, accountID: "acct", at: t0.addingTimeInterval(shortDuration + 60))
        XCTAssertNotNil(record)
        XCTAssertEqual(record?.accountID, "acct")
        XCTAssertEqual(record?.peak5h ?? -1, 97, accuracy: 0.0001)
        XCTAssertEqual(record?.weeklyStart ?? -1, 10, accuracy: 0.0001)
        XCTAssertEqual(record?.weeklyEnd ?? -1, 28.4, accuracy: 0.0001)
        XCTAssertEqual(record?.weeklyDelta ?? -1, 18.4, accuracy: 0.0001)
        XCTAssertEqual(record?.impliedWeeklyPctForFull5h ?? -1, 18.4 / 0.97, accuracy: 0.0001)
        XCTAssertEqual(record?.shortResetsAt, shortResetA)
        XCTAssertEqual(record?.longResetsAt, longReset)
        XCTAssertEqual(record?.shortDurationSeconds ?? -1, shortDuration, accuracy: 0.0001)
        XCTAssertTrue(record?.sampleComplete == true)
        XCTAssertNil(record?.incompleteReason)
    }

    func testAnchorJitterDoesNotCloseShortWindowOrInvalidateWeeklyEstimate() throws {
        let tracker = CodexFiveHourWeeklyRatioTracker()
        let end = t0.addingTimeInterval(shortDuration)
        let weeklyEnd = t0.addingTimeInterval(longDuration - 86_400)
        let readings = [weeklySample(44, at: t0.addingTimeInterval(-60))]
        func read(_ shortUsed: Double, _ weeklyUsed: Double, shortReset: Date, weeklyReset: Date, at stamp: Date)
            -> CodexFiveHourWeeklyRatioRecord? {
            tracker.observe(windows: [
                window(id: "codex.primary", slot: "primary", used: shortUsed, duration: shortDuration, resetsAt: shortReset),
                window(id: "codex.secondary", slot: "secondary", used: weeklyUsed, duration: longDuration, resetsAt: weeklyReset),
            ], accountID: "acct", at: stamp, weeklyHistory: readings)
        }
        XCTAssertNil(read(23, 46, shortReset: end, weeklyReset: weeklyEnd, at: t0.addingTimeInterval(60)))
        XCTAssertNil(read(100, 60, shortReset: end.addingTimeInterval(1), weeklyReset: weeklyEnd.addingTimeInterval(1),
                          at: end.addingTimeInterval(-60)))
        let closed = try XCTUnwrap(read(0, 60, shortReset: end.addingTimeInterval(shortDuration),
                                       weeklyReset: weeklyEnd, at: end.addingTimeInterval(30)))
        XCTAssertEqual(closed.peak5h, 100)
        XCTAssertEqual(closed.weeklyDelta, 16)
        XCTAssertEqual(closed.weeklyEstimate, 16)
    }

    func testMeanWeeklyShareAveragesAvailableEstimates() {
        func sample(estimate: Double?, complete: Bool = true) -> CodexFiveHourWeeklyRatioRecord {
            CodexFiveHourWeeklyRatioRecord(
                closedAt: t0, accountID: "acct", peak5h: 100,
                weeklyStart: estimate.map { _ in 0 }, weeklyEnd: estimate,
                weeklyDelta: estimate, impliedWeeklyPctForFull5h: estimate,
                shortResetsAt: t0.addingTimeInterval(shortDuration),
                longResetsAt: t0.addingTimeInterval(longDuration),
                sampleComplete: complete,
                incompleteReason: complete ? nil : .missingWeeklyBaseline
            )
        }
        XCTAssertNil(CodexFiveHourWeeklyRatioRecord.meanWeeklyShare(of: []))
        XCTAssertNil(CodexFiveHourWeeklyRatioRecord.meanWeeklyShare(of: [sample(estimate: nil, complete: false)]))
        let mean = CodexFiveHourWeeklyRatioRecord.meanWeeklyShare(of: [
            sample(estimate: 16), sample(estimate: 15), sample(estimate: 16),
        ])
        XCTAssertEqual(mean ?? -1, (16.0 + 15.0 + 16.0) / 3.0, accuracy: 0.0001)
    }

    // MARK: - Implied % skip rules

    func testSkipsImpliedPercentWhenWeeklyResetChangesMidPeriod() {
        let tracker = CodexFiveHourWeeklyRatioTracker()
        let shortResetA = t0.addingTimeInterval(shortDuration)
        let shortResetB = shortResetA.addingTimeInterval(shortDuration)
        let longResetA = t0.addingTimeInterval(longDuration)
        let longResetB = longResetA.addingTimeInterval(longDuration)

        XCTAssertNil(tracker.observe(
            windows: [
                window(id: "codex.primary", slot: "primary", used: 50, duration: shortDuration, resetsAt: shortResetA),
                window(id: "codex.secondary", slot: "secondary", used: 10, duration: longDuration, resetsAt: longResetA),
            ],
            accountID: "acct",
            at: t0
        ))
        XCTAssertNil(tracker.observe(
            windows: [
                window(id: "codex.primary", slot: "primary", used: 80, duration: shortDuration, resetsAt: shortResetA),
                window(id: "codex.secondary", slot: "secondary", used: 12, duration: longDuration, resetsAt: longResetB),
            ],
            accountID: "acct",
            at: t0.addingTimeInterval(1_000)
        ))
        let record = tracker.observe(
            windows: [
                window(id: "codex.primary", slot: "primary", used: 1, duration: shortDuration, resetsAt: shortResetB),
                window(id: "codex.secondary", slot: "secondary", used: 12, duration: longDuration, resetsAt: longResetB),
            ],
            accountID: "acct",
            at: t0.addingTimeInterval(shortDuration + 60)
        )
        XCTAssertEqual(record?.sampleComplete, false)
        XCTAssertEqual(record?.incompleteReason, .weeklyResetMidPeriod)
        XCTAssertNil(record?.impliedWeeklyPctForFull5h)
        XCTAssertEqual(record?.peak5h ?? -1, 80, accuracy: 0.0001)
    }

    func testDoesNotOpenOrRecordWhileShortWindowHasNoUsage() {
        // Idle Codex 5h: resetsAt drifts forward on each poll until first usage.
        let tracker = CodexFiveHourWeeklyRatioTracker()
        let longReset = t0.addingTimeInterval(longDuration)
        for offset in [0.0, 60.0, 120.0, 180.0] {
            let shortReset = t0.addingTimeInterval(shortDuration + offset)
            let record = tracker.observe(
                windows: [
                    window(id: "codex.primary", slot: "primary", used: 0, duration: shortDuration, resetsAt: shortReset),
                    window(id: "codex.secondary", slot: "secondary", used: 65, duration: longDuration, resetsAt: longReset),
                ],
                accountID: "acct",
                at: t0.addingTimeInterval(offset)
            )
            XCTAssertNil(record, "idle resetsAt drift must not append a record at offset \(offset)")
        }
    }

    func testOpensOnlyAfterShortWindowUsageAndStillClosesOnResetChange() {
        let tracker = CodexFiveHourWeeklyRatioTracker()
        let shortResetA = t0.addingTimeInterval(shortDuration)
        let shortResetB = shortResetA.addingTimeInterval(shortDuration)
        let longReset = t0.addingTimeInterval(longDuration - 86_400)

        XCTAssertNil(tracker.observe(
            windows: [
                window(id: "codex.primary", slot: "primary", used: 0, duration: shortDuration, resetsAt: shortResetA),
                window(id: "codex.secondary", slot: "secondary", used: 10, duration: longDuration, resetsAt: longReset),
            ],
            accountID: "acct",
            at: t0
        ))
        XCTAssertNil(tracker.observe(
            windows: [
                window(id: "codex.primary", slot: "primary", used: 12, duration: shortDuration, resetsAt: shortResetA),
                window(id: "codex.secondary", slot: "secondary", used: 11, duration: longDuration, resetsAt: longReset),
            ],
            accountID: "acct",
            at: t0.addingTimeInterval(30),
            weeklyHistory: [weeklySample(10, at: t0.addingTimeInterval(-60))]
        ))
        XCTAssertNil(tracker.observe(
            windows: [
                window(id: "codex.primary", slot: "primary", used: 40, duration: shortDuration, resetsAt: shortResetA),
                window(id: "codex.secondary", slot: "secondary", used: 15, duration: longDuration, resetsAt: longReset),
            ],
            accountID: "acct",
            at: t0.addingTimeInterval(3_600)
        ))
        let record = tracker.observe(
            windows: [
                window(id: "codex.primary", slot: "primary", used: 0, duration: shortDuration, resetsAt: shortResetB),
                window(id: "codex.secondary", slot: "secondary", used: 15, duration: longDuration, resetsAt: longReset),
            ],
            accountID: "acct",
            at: t0.addingTimeInterval(shortDuration + 60)
        )
        XCTAssertNotNil(record)
        XCTAssertEqual(record?.peak5h ?? -1, 40, accuracy: 0.0001)
        XCTAssertEqual(record?.weeklyStart ?? -1, 10, accuracy: 0.0001)
        XCTAssertEqual(record?.weeklyEnd ?? -1, 15, accuracy: 0.0001)
        XCTAssertTrue(record?.sampleComplete == true)
        // New window is idle again — do not open until usage returns.
        XCTAssertNil(tracker.observe(
            windows: [
                window(id: "codex.primary", slot: "primary", used: 0, duration: shortDuration, resetsAt: shortResetB.addingTimeInterval(30)),
                window(id: "codex.secondary", slot: "secondary", used: 15, duration: longDuration, resetsAt: longReset),
            ],
            accountID: "acct",
            at: t0.addingTimeInterval(shortDuration + 90)
        ))
    }

    func testSkipsImpliedPercentWhenUsageMissing() {
        let tracker = CodexFiveHourWeeklyRatioTracker()
        let shortResetA = t0.addingTimeInterval(shortDuration)
        let shortResetB = shortResetA.addingTimeInterval(shortDuration)
        let longReset = t0.addingTimeInterval(longDuration)

        XCTAssertNil(tracker.observe(
            windows: [
                window(id: "codex.primary", slot: "primary", used: 40, duration: shortDuration, resetsAt: shortResetA),
                window(id: "codex.secondary", slot: "secondary", used: nil, duration: longDuration, resetsAt: longReset),
            ],
            accountID: "acct",
            at: t0
        ))
        let record = tracker.observe(
            windows: [
                window(id: "codex.primary", slot: "primary", used: 50, duration: shortDuration, resetsAt: shortResetB),
                window(id: "codex.secondary", slot: "secondary", used: 11, duration: longDuration, resetsAt: longReset),
            ],
            accountID: "acct",
            at: t0.addingTimeInterval(shortDuration + 60)
        )
        XCTAssertEqual(record?.sampleComplete, false)
        XCTAssertEqual(record?.incompleteReason, .missingUsage)
        XCTAssertNil(record?.impliedWeeklyPctForFull5h)
    }

    func testLateFirstObservationUsesSavedPreWindowBaseline() {
        let shortEnd = t0.addingTimeInterval(shortDuration)
        let weekEnd = t0.addingTimeInterval(longDuration - 86_400)
        let tracker = CodexFiveHourWeeklyRatioTracker()

        func read(short: Double, weekly: Double, reset: Date) -> [CodexQuotaWindow] {
            [
                window(id: "codex.primary", slot: "primary", used: short, duration: shortDuration, resetsAt: reset),
                window(id: "codex.secondary", slot: "secondary", used: weekly, duration: longDuration, resetsAt: weekEnd),
            ]
        }

        let history = [
            weeklySample(43, at: t0.addingTimeInterval(-600)),
            weeklySample(44, at: t0.addingTimeInterval(-180)),
            weeklySample(59, at: t0.addingTimeInterval(10_800)),
        ]
        XCTAssertNil(tracker.observe(windows: read(short: 92, weekly: 59, reset: shortEnd), accountID: "acct",
            at: t0.addingTimeInterval(10_800), weeklyHistory: history))
        XCTAssertNil(tracker.observe(windows: read(short: 100, weekly: 60, reset: shortEnd),
            accountID: "acct", at: t0.addingTimeInterval(17_640)))
        let record = tracker.observe(windows: read(short: 1, weekly: 62, reset: shortEnd.addingTimeInterval(shortDuration)),
            accountID: "acct", at: shortEnd.addingTimeInterval(600))
        XCTAssertEqual(record?.weeklyStart, 44)
        XCTAssertEqual(record?.weeklyEnd, 60)
        XCTAssertEqual(record?.weeklyDelta, 16)
        XCTAssertEqual(record?.impliedWeeklyPctForFull5h, 16)
        XCTAssertEqual(record?.sampleComplete, true)
    }

    func testMissingBaselineRejectsStaleOtherCycleAndLateAfterReadings() {
        let weekEnd = t0.addingTimeInterval(longDuration - 86_400)
        let shortEnd = t0.addingTimeInterval(shortDuration)
        let weekly = window(id: "codex.secondary", slot: "secondary", used: 60, duration: longDuration, resetsAt: weekEnd)
        var short = window(id: "codex.primary", slot: "primary", used: 100, duration: shortDuration, resetsAt: shortEnd)
        let tracker = CodexFiveHourWeeklyRatioTracker()
        let history = [
            weeklySample(44, at: t0.addingTimeInterval(-4_000)),
            weeklySample(44, at: t0.addingTimeInterval(-180), periodStart: t0.addingTimeInterval(-200_000)),
            // First after start, but older than the 65-minute near-start window.
            weeklySample(59, at: t0.addingTimeInterval(4_000)),
        ]
        _ = tracker.observe(windows: [short, weekly], accountID: "acct",
            at: t0.addingTimeInterval(1_000), weeklyHistory: history)
        short.resetsAt = shortEnd.addingTimeInterval(shortDuration)
        short.usedPercent = 0
        let record = tracker.observe(windows: [short, weekly], accountID: "acct", at: shortEnd.addingTimeInterval(60))
        XCTAssertEqual(record?.incompleteReason, .missingWeeklyBaseline)
        XCTAssertNil(record?.impliedWeeklyPctForFull5h)
    }

    func testUsesFirstWeeklyReadingAfterStartWhenNoPriorBaseline() {
        let shortEnd = t0.addingTimeInterval(shortDuration)
        let weekEnd = t0.addingTimeInterval(longDuration - 86_400)
        let tracker = CodexFiveHourWeeklyRatioTracker()

        func read(short: Double, weekly: Double, reset: Date) -> [CodexQuotaWindow] {
            [
                window(id: "codex.primary", slot: "primary", used: short, duration: shortDuration, resetsAt: reset),
                window(id: "codex.secondary", slot: "secondary", used: weekly, duration: longDuration, resetsAt: weekEnd),
            ]
        }

        // No pre-window sample; earliest same-cycle reading is a few minutes after short start at 0%.
        let history = [
            weeklySample(0, at: t0.addingTimeInterval(300)),
            weeklySample(16, at: t0.addingTimeInterval(17_640)),
        ]
        XCTAssertNil(tracker.observe(windows: read(short: 92, weekly: 8, reset: shortEnd), accountID: "acct",
            at: t0.addingTimeInterval(3_600), weeklyHistory: history))
        XCTAssertNil(tracker.observe(windows: read(short: 100, weekly: 16, reset: shortEnd),
            accountID: "acct", at: t0.addingTimeInterval(17_640), weeklyHistory: history))
        let record = tracker.observe(
            windows: read(short: 1, weekly: 16, reset: shortEnd.addingTimeInterval(shortDuration)),
            accountID: "acct", at: shortEnd.addingTimeInterval(600), weeklyHistory: history
        )
        XCTAssertEqual(record?.weeklyStart, 0)
        XCTAssertEqual(record?.weeklyEnd, 16)
        XCTAssertEqual(record?.weeklyDelta, 16)
        XCTAssertEqual(record?.impliedWeeklyPctForFull5h, 16)
        XCTAssertEqual(record?.sampleComplete, true)
        XCTAssertNil(record?.incompleteReason)
    }

    func testOfflineGapLeavesWeeklyEstimateUnavailableButKeepsShortUsage() {
        let shortEnd = t0.addingTimeInterval(shortDuration)
        let weekEnd = t0.addingTimeInterval(longDuration - 86_400)
        var short = window(id: "codex.primary", slot: "primary", used: 18,
            duration: shortDuration, resetsAt: shortEnd)
        var weekly = window(id: "codex.secondary", slot: "secondary", used: 44,
            duration: longDuration, resetsAt: weekEnd)
        let tracker = CodexFiveHourWeeklyRatioTracker()
        _ = tracker.observe(windows: [short, weekly], accountID: "acct", at: t0.addingTimeInterval(3_800),
            weeklyHistory: [weeklySample(43, at: t0.addingTimeInterval(-600))])
        short.resetsAt = shortEnd.addingTimeInterval(28_800)
        short.usedPercent = 0
        weekly.usedPercent = 45
        let record = tracker.observe(windows: [short, weekly], accountID: "acct",
            at: shortEnd.addingTimeInterval(10_400))
        XCTAssertEqual(record?.peak5h, 18)
        XCTAssertEqual(record?.incompleteReason, .missingWeeklyEnd)
        XCTAssertNil(record?.weeklyDelta)
        XCTAssertNil(record?.weeklyEstimate)
    }

    func testUnchangedWeeklyReadingsDoNotReportZeroEstimate() {
        let shortEnd = t0.addingTimeInterval(shortDuration)
        let weekEnd = t0.addingTimeInterval(longDuration - 86_400)
        var short = window(id: "codex.primary", slot: "primary", used: 18,
            duration: shortDuration, resetsAt: shortEnd)
        let weekly = window(id: "codex.secondary", slot: "secondary", used: 44,
            duration: longDuration, resetsAt: weekEnd)
        let tracker = CodexFiveHourWeeklyRatioTracker()
        _ = tracker.observe(windows: [short, weekly], accountID: "acct", at: t0.addingTimeInterval(3_800),
            weeklyHistory: [weeklySample(44, at: t0.addingTimeInterval(-600))])
        short.resetsAt = shortEnd.addingTimeInterval(28_800)
        short.usedPercent = 0
        let record = tracker.observe(windows: [short, weekly], accountID: "acct",
            at: shortEnd.addingTimeInterval(10_400))
        XCTAssertEqual(record?.peak5h, 18)
        XCTAssertEqual(record?.incompleteReason, .noMeasurableWeeklyChange)
        XCTAssertNil(record?.weeklyDelta)
        XCTAssertNil(record?.weeklyEstimate)

        let legacy = CodexFiveHourWeeklyRatioRecord(
            closedAt: shortEnd.addingTimeInterval(10_400), accountID: "acct", peak5h: 18,
            weeklyStart: 44, weeklyEnd: 44, weeklyDelta: 0, impliedWeeklyPctForFull5h: 0,
            shortResetsAt: shortEnd, longResetsAt: weekEnd, sampleComplete: true, incompleteReason: nil)
        XCTAssertNil(legacy.weeklyEstimate)
    }

    func testRepairsStoredBaselineOnlyWithAccountAndWindowEvidence() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("quotai-ratio-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = CodexFiveHourWeeklyRatioStore(fileURL: url)
        let weekEnd = t0.addingTimeInterval(longDuration - 86_400)
        let shortEnd = t0.addingTimeInterval(shortDuration)
        let original = CodexFiveHourWeeklyRatioRecord(
            closedAt: shortEnd.addingTimeInterval(60), accountID: "acct", peak5h: 100,
            weeklyStart: 59, weeklyEnd: 60, weeklyDelta: 1, impliedWeeklyPctForFull5h: 1,
            shortResetsAt: shortEnd, longResetsAt: weekEnd, shortDurationSeconds: shortDuration,
            sampleComplete: true, incompleteReason: nil
        )
        try store.append(original)
        let weekly = window(id: "codex.secondary", slot: "secondary", used: 62, duration: longDuration, resetsAt: weekEnd)
        let history = [
            weeklySample(44, at: t0.addingTimeInterval(-180)),
            weeklySample(60, at: shortEnd.addingTimeInterval(-360)),
            weeklySample(62, at: shortEnd.addingTimeInterval(600)),
        ]
        let observation = CodexWindowObservationRecord(accountID: "acct", windowID: "codex.primary", bucketName: "Codex",
            durationSeconds: shortDuration, resetsAt: shortEnd, usedPercent: 100,
            observedAt: shortEnd.addingTimeInterval(-360), transition: .stableUpdate, coverage: .dated)
        XCTAssertEqual(try store.repairWeeklyBaselines(accountID: "other", weeklyWindow: weekly,
            weeklyHistory: history, observations: [observation]), 0)
        XCTAssertEqual(try store.repairWeeklyBaselines(accountID: "acct", weeklyWindow: weekly,
            weeklyHistory: history, observations: []), 0)
        XCTAssertEqual(try store.repairWeeklyBaselines(accountID: "acct", weeklyWindow: weekly,
            weeklyHistory: history, observations: [observation]), 1)
        XCTAssertEqual(try store.repairWeeklyBaselines(accountID: "acct", weeklyWindow: weekly,
            weeklyHistory: history, observations: [observation]), 0)
        let repaired = try XCTUnwrap(CodexFiveHourWeeklyRatioStore(fileURL: url).records.first)
        XCTAssertEqual(repaired.id, original.id)
        XCTAssertEqual(repaired.weeklyStart, 44)
        XCTAssertEqual(repaired.weeklyEnd, 60)
        XCTAssertEqual(repaired.weeklyDelta, 16)
        XCTAssertEqual(repaired.impliedWeeklyPctForFull5h, 16)
    }

    func testRepairsMissingBaselineFromFirstAfterStartReading() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("quotai-ratio-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = CodexFiveHourWeeklyRatioStore(fileURL: url)
        let weekEnd = t0.addingTimeInterval(longDuration - 86_400)
        let shortEnd = t0.addingTimeInterval(shortDuration)
        let original = CodexFiveHourWeeklyRatioRecord(
            closedAt: shortEnd.addingTimeInterval(60), accountID: "acct", peak5h: 100,
            weeklyStart: nil, weeklyEnd: 16, weeklyDelta: nil, impliedWeeklyPctForFull5h: nil,
            shortResetsAt: shortEnd, longResetsAt: weekEnd, shortDurationSeconds: shortDuration,
            sampleComplete: false, incompleteReason: .missingWeeklyBaseline
        )
        try store.append(original)
        let weekly = window(id: "codex.secondary", slot: "secondary", used: 16, duration: longDuration, resetsAt: weekEnd)
        let history = [
            weeklySample(0, at: t0.addingTimeInterval(300)),
            weeklySample(16, at: shortEnd.addingTimeInterval(-360)),
        ]
        let observation = CodexWindowObservationRecord(accountID: "acct", windowID: "codex.primary", bucketName: "Codex",
            durationSeconds: shortDuration, resetsAt: shortEnd, usedPercent: 100,
            observedAt: shortEnd.addingTimeInterval(-360), transition: .stableUpdate, coverage: .dated)
        XCTAssertEqual(try store.repairWeeklyBaselines(accountID: "acct", weeklyWindow: weekly,
            weeklyHistory: history, observations: [observation]), 1)
        let repaired = try XCTUnwrap(CodexFiveHourWeeklyRatioStore(fileURL: url).records.first)
        XCTAssertEqual(repaired.weeklyStart, 0)
        XCTAssertEqual(repaired.weeklyEnd, 16)
        XCTAssertEqual(repaired.weeklyDelta, 16)
        XCTAssertEqual(repaired.impliedWeeklyPctForFull5h, 16)
        XCTAssertEqual(repaired.sampleComplete, true)
        XCTAssertNil(repaired.incompleteReason)
    }

    // MARK: - Append-only store

    func testAppendOnlyRoundTripDoesNotEraseOnReload() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CodexFiveHourWeeklyRatioTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("codex-5h-weekly-ratio.json")

        let store = CodexFiveHourWeeklyRatioStore(fileURL: url)
        let first = CodexFiveHourWeeklyRatioRecord(
            closedAt: t0,
            accountID: "acct",
            peak5h: 97,
            weeklyStart: 10,
            weeklyEnd: 28.4,
            weeklyDelta: 18.4,
            impliedWeeklyPctForFull5h: 18.4 / 0.97,
            shortResetsAt: t0.addingTimeInterval(shortDuration),
            longResetsAt: t0.addingTimeInterval(longDuration),
            sampleComplete: true,
            incompleteReason: nil
        )
        try store.append(first)
        XCTAssertEqual(store.records.count, 1)

        let second = CodexFiveHourWeeklyRatioRecord(
            closedAt: t0.addingTimeInterval(shortDuration),
            accountID: "acct",
            peak5h: 0,
            weeklyStart: 28.4,
            weeklyEnd: 28.4,
            weeklyDelta: 0,
            impliedWeeklyPctForFull5h: nil,
            shortResetsAt: t0.addingTimeInterval(2 * shortDuration),
            longResetsAt: t0.addingTimeInterval(longDuration),
            sampleComplete: false,
            incompleteReason: .peakZero
        )
        try store.append(second)

        let reloaded = CodexFiveHourWeeklyRatioStore(fileURL: url)
        XCTAssertEqual(reloaded.records.count, 2)
        XCTAssertEqual(reloaded.records[0].peak5h, 97, accuracy: 0.0001)
        XCTAssertEqual(reloaded.records[1].incompleteReason, .peakZero)
        XCTAssertEqual(reloaded.records.map(\.closedAt), [first.closedAt, second.closedAt])
    }

    func testPurgePeakZeroArtifactsRemovesOnlyPeakZeroJunk() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CodexFiveHourWeeklyRatioPurge-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("codex-5h-weekly-ratio.json")
        let store = CodexFiveHourWeeklyRatioStore(fileURL: url)

        let keepComplete = CodexFiveHourWeeklyRatioRecord(
            closedAt: t0,
            accountID: "acct",
            peak5h: 40,
            weeklyStart: 10,
            weeklyEnd: 15,
            weeklyDelta: 5,
            impliedWeeklyPctForFull5h: 12.5,
            shortResetsAt: t0.addingTimeInterval(shortDuration),
            longResetsAt: t0.addingTimeInterval(longDuration),
            shortDurationSeconds: shortDuration,
            sampleComplete: true,
            incompleteReason: nil
        )
        let keepIncomplete = CodexFiveHourWeeklyRatioRecord(
            closedAt: t0.addingTimeInterval(60),
            accountID: "acct",
            peak5h: 50,
            weeklyStart: 15,
            weeklyEnd: nil,
            weeklyDelta: nil,
            impliedWeeklyPctForFull5h: nil,
            shortResetsAt: t0.addingTimeInterval(2 * shortDuration),
            longResetsAt: t0.addingTimeInterval(longDuration),
            sampleComplete: false,
            incompleteReason: .missingUsage
        )
        let dropLabeled = CodexFiveHourWeeklyRatioRecord(
            closedAt: t0.addingTimeInterval(120),
            accountID: "acct",
            peak5h: 0,
            weeklyStart: 15,
            weeklyEnd: 15,
            weeklyDelta: 0,
            impliedWeeklyPctForFull5h: nil,
            shortResetsAt: t0.addingTimeInterval(3 * shortDuration),
            longResetsAt: t0.addingTimeInterval(longDuration),
            sampleComplete: false,
            incompleteReason: .peakZero
        )
        let dropPeakOnly = CodexFiveHourWeeklyRatioRecord(
            closedAt: t0.addingTimeInterval(180),
            accountID: "acct",
            peak5h: 0,
            weeklyStart: 15,
            weeklyEnd: 15,
            weeklyDelta: 0,
            impliedWeeklyPctForFull5h: nil,
            shortResetsAt: t0.addingTimeInterval(4 * shortDuration),
            longResetsAt: t0.addingTimeInterval(longDuration),
            sampleComplete: false,
            incompleteReason: nil
        )
        try store.append(keepComplete)
        try store.append(keepIncomplete)
        try store.append(dropLabeled)
        try store.append(dropPeakOnly)

        XCTAssertEqual(try store.purgePeakZeroArtifacts(), 2)
        XCTAssertEqual(try store.purgePeakZeroArtifacts(), 0)
        XCTAssertEqual(store.records.map(\.id), [keepComplete.id, keepIncomplete.id])

        let reloaded = CodexFiveHourWeeklyRatioStore(fileURL: url)
        XCTAssertEqual(reloaded.records.map(\.id), [keepComplete.id, keepIncomplete.id])
    }

    func testChartSpanMapsFiveHourSliceOntoSevenDayElapsed() {
        let periodStart = t0
        let periodEnd = t0.addingTimeInterval(longDuration)
        // 5h window ending at 50% of the week → [~47.0, 50.0]
        let shortEnd = periodStart.addingTimeInterval(longDuration * 0.5)
        let record = CodexFiveHourWeeklyRatioRecord(
            closedAt: shortEnd,
            accountID: "acct",
            peak5h: 40,
            weeklyStart: 10,
            weeklyEnd: 12,
            weeklyDelta: 2,
            impliedWeeklyPctForFull5h: 5,
            shortResetsAt: shortEnd,
            longResetsAt: periodEnd,
            shortDurationSeconds: shortDuration,
            sampleComplete: true,
            incompleteReason: nil
        )
        let span = CodexFiveHourWeeklyRatioChartSpan.elapsedPercentSpan(
            record: record,
            periodStart: periodStart,
            periodEnd: periodEnd
        )
        XCTAssertNotNil(span)
        let expectedLo = ((longDuration * 0.5 - shortDuration) / longDuration) * 100
        XCTAssertEqual(span?.lo ?? -1, expectedLo, accuracy: 0.0001)
        XCTAssertEqual(span?.hi ?? -1, 50, accuracy: 0.0001)
    }

    func testChartSpanReturnsNilWhenFullyOutsideLongWindow() {
        let periodStart = t0
        let periodEnd = t0.addingTimeInterval(longDuration)
        let record = CodexFiveHourWeeklyRatioRecord(
            closedAt: periodStart.addingTimeInterval(-shortDuration),
            accountID: "acct",
            peak5h: 40,
            weeklyStart: 1,
            weeklyEnd: 2,
            weeklyDelta: 1,
            impliedWeeklyPctForFull5h: 2.5,
            shortResetsAt: periodStart,
            longResetsAt: periodEnd,
            shortDurationSeconds: shortDuration,
            sampleComplete: true,
            incompleteReason: nil
        )
        // Ends exactly at periodStart → fully outside (shortEnd <= periodStart).
        XCTAssertNil(
            CodexFiveHourWeeklyRatioChartSpan.elapsedPercentSpan(
                record: record,
                periodStart: periodStart,
                periodEnd: periodEnd
            )
        )
    }
}
