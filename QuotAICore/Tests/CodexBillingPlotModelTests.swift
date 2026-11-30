import XCTest
@testable import QuotAICore

final class CodexBillingPlotModelTests: XCTestCase {
    private let hour: TimeInterval = 3600
    private let day: TimeInterval = 86_400

    func testKindMatchesOrdinaryDurations() {
        XCTAssertEqual(CodexBillingPlotModel.kind(forDuration: 5 * hour), .short)
        XCTAssertEqual(CodexBillingPlotModel.kind(forDuration: 7 * day), .weekly)
        XCTAssertNil(CodexBillingPlotModel.kind(forDuration: 2 * day))
    }

    func testWindowsSkipIdleUnstartedLiveShort() {
        let cycleStart = Date(timeIntervalSince1970: 1_000_000)
        let cycleEnd = cycleStart.addingTimeInterval(30 * day)
        let asOf = cycleStart.addingTimeInterval(10 * day)
        let idleShort = CodexQuotaWindow(
            id: "codex.primary",
            bucketName: "Codex",
            slot: "primary",
            usedPercent: 0,
            duration: 5 * hour,
            resetsAt: asOf.addingTimeInterval(5 * hour)
        )
        let weekly = CodexQuotaWindow(
            id: "codex.secondary",
            bucketName: "Codex",
            slot: "secondary",
            usedPercent: 20,
            duration: 7 * day,
            resetsAt: asOf.addingTimeInterval(3 * day)
        )
        let windows = CodexBillingPlotModel.windows(
            records: [],
            liveWindows: [idleShort, weekly],
            cycleStart: cycleStart,
            cycleEnd: cycleEnd,
            asOf: asOf
        )
        XCTAssertEqual(windows.map(\.kind), [.weekly])
    }

    func testWindowsIncludeLiveWeeklyOverlappingCycle() {
        let cycleStart = Date(timeIntervalSince1970: 1_000_000)
        let cycleEnd = cycleStart.addingTimeInterval(30 * day)
        let asOf = cycleStart.addingTimeInterval(10 * day)
        let resetsAt = asOf.addingTimeInterval(3 * day)
        let live = CodexQuotaWindow(
            id: "codex.week",
            bucketName: "Codex",
            slot: "primary",
            usedPercent: 32,
            duration: 7 * day,
            resetsAt: resetsAt
        )
        let windows = CodexBillingPlotModel.windows(
            records: [],
            liveWindows: [live],
            cycleStart: cycleStart,
            cycleEnd: cycleEnd,
            asOf: asOf
        )
        XCTAssertEqual(windows.count, 1)
        XCTAssertEqual(windows[0].kind, .weekly)
        XCTAssertEqual(windows[0].usedPercent, 32)
    }

    func testShortClippedToWeeklyIntersection() {
        let weekStart = Date(timeIntervalSince1970: 0)
        let weekEnd = weekStart.addingTimeInterval(7 * day)
        let weekly = CodexBillingPlotWindow(
            id: "w", kind: .weekly, start: weekStart, end: weekEnd,
            usedPercent: 40, observedAt: weekStart.addingTimeInterval(2 * day),
            supportedEnd: weekStart.addingTimeInterval(2 * day)
        )
        let short = CodexBillingPlotWindow(
            id: "s", kind: .short,
            start: weekStart.addingTimeInterval(-hour),
            end: weekStart.addingTimeInterval(4 * hour),
            usedPercent: 10, observedAt: weekStart.addingTimeInterval(hour),
            supportedEnd: weekStart.addingTimeInterval(hour)
        )
        let clipped = CodexBillingPlotModel.shortClippedToWeekly([short], weekly: [weekly])
        XCTAssertEqual(clipped.count, 1)
        XCTAssertEqual(clipped[0].start, weekStart)
        XCTAssertEqual(clipped[0].end, weekStart.addingTimeInterval(4 * hour))
    }

    func testNearDuplicateWeeklyAnchorsCollapse() {
        let cycleStart = Date(timeIntervalSince1970: 1_000_000)
        let cycleEnd = cycleStart.addingTimeInterval(30 * day)
        let asOf = cycleStart.addingTimeInterval(12 * day)
        let endA = cycleStart.addingTimeInterval(14 * day)
        let endB = endA.addingTimeInterval(1) // 1s jitter
        let older = CodexWindowObservationRecord(
            accountID: "a",
            windowID: "codex.secondary",
            bucketName: "Codex",
            durationSeconds: 7 * day,
            resetsAt: endA,
            usedPercent: 32,
            observedAt: asOf.addingTimeInterval(-3600),
            transition: .stableUpdate,
            coverage: .dated
        )
        let newer = CodexWindowObservationRecord(
            accountID: "a",
            windowID: "codex.secondary",
            bucketName: "Codex",
            durationSeconds: 7 * day,
            resetsAt: endB,
            usedPercent: 32,
            observedAt: asOf,
            transition: .scheduleChange,
            coverage: .dated
        )
        let windows = CodexBillingPlotModel.windows(
            records: [older, newer],
            liveWindows: [],
            cycleStart: cycleStart,
            cycleEnd: cycleEnd,
            asOf: asOf
        )
        XCTAssertEqual(windows.filter { $0.kind == .weekly }.count, 1)
    }

    func testOverlappingWeeklyScheduleReplacementCollapses() {
        let cycleStart = Date(timeIntervalSince1970: 1_000_000)
        let cycleEnd = cycleStart.addingTimeInterval(30 * day)
        let asOf = cycleStart.addingTimeInterval(10 * day)
        let endA = cycleStart.addingTimeInterval(14 * day)
        let endB = endA.addingTimeInterval(3600) // 1h schedule shift
        let older = CodexWindowObservationRecord(
            accountID: "a",
            windowID: "codex.secondary",
            bucketName: "Codex",
            durationSeconds: 7 * day,
            resetsAt: endA,
            usedPercent: 40,
            observedAt: asOf.addingTimeInterval(-7200),
            transition: .stableUpdate,
            coverage: .dated
        )
        let newer = CodexWindowObservationRecord(
            accountID: "a",
            windowID: "codex.secondary",
            bucketName: "Codex",
            durationSeconds: 7 * day,
            resetsAt: endB,
            usedPercent: 41,
            observedAt: asOf,
            transition: .scheduleChange,
            coverage: .dated
        )
        let windows = CodexBillingPlotModel.windows(
            records: [older, newer],
            liveWindows: [],
            cycleStart: cycleStart,
            cycleEnd: cycleEnd,
            asOf: asOf
        )
        let weekly = windows.filter { $0.kind == .weekly }
        XCTAssertEqual(weekly.count, 1)
        XCTAssertEqual(weekly[0].usedPercent, 41)
    }

    func testAdjacentWeeklyWindowsStaySeparate() {
        let cycleStart = Date(timeIntervalSince1970: 1_000_000)
        let cycleEnd = cycleStart.addingTimeInterval(30 * day)
        let asOf = cycleStart.addingTimeInterval(20 * day)
        let mid = cycleStart.addingTimeInterval(14 * day)
        let first = CodexWindowObservationRecord(
            accountID: "a",
            windowID: "codex.secondary",
            bucketName: "Codex",
            durationSeconds: 7 * day,
            resetsAt: mid,
            usedPercent: 71.6,
            observedAt: mid,
            transition: .observedRollover,
            coverage: .dated
        )
        let second = CodexWindowObservationRecord(
            accountID: "a",
            windowID: "codex.secondary",
            bucketName: "Codex",
            durationSeconds: 7 * day,
            resetsAt: mid.addingTimeInterval(7 * day),
            usedPercent: 32,
            observedAt: asOf,
            transition: .observedRollover,
            coverage: .dated
        )
        let windows = CodexBillingPlotModel.windows(
            records: [first, second],
            liveWindows: [],
            cycleStart: cycleStart,
            cycleEnd: cycleEnd,
            asOf: asOf
        )
        XCTAssertEqual(windows.filter { $0.kind == .weekly }.count, 2)
    }

    func testBillingDaysAndMondayIndex() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        // Wednesday 2026-11-25 00:00 UTC
        let wednesday = Date(timeIntervalSince1970: 1_795_564_800)
        XCTAssertEqual(CodexBillingPlotModel.mondayIndex(wednesday, calendar: calendar), 2)
        let days = CodexBillingPlotModel.billingDays(
            cycleStart: wednesday,
            cycleEnd: wednesday.addingTimeInterval(3 * day),
            calendar: calendar
        )
        XCTAssertEqual(days.count, 3)
    }
}
