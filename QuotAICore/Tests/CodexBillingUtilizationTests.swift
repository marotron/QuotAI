import XCTest
@testable import QuotAICore

final class CodexBillingUtilizationTests: XCTestCase {
    private let day: TimeInterval = 86_400

    func testFourteenDaysTwoFullWeeksIsOneHundred() {
        let start = Date(timeIntervalSince1970: 0)
        let w1 = CodexWeeklyAllowanceWindow(
            spanStart: start, spanEnd: start.addingTimeInterval(7 * day), usedPercent: 100
        )
        let w2 = CodexWeeklyAllowanceWindow(
            spanStart: start.addingTimeInterval(7 * day),
            spanEnd: start.addingTimeInterval(14 * day),
            usedPercent: 100
        )
        let asOf = start.addingTimeInterval(14 * day)
        let cycleEnd = start.addingTimeInterval(30 * day)
        XCTAssertEqual(
            CodexBillingUtilization.monthlyPacePercent(
                windows: [w1, w2], cycleStart: start, asOf: asOf, cycleEnd: cycleEnd
            ),
            100
        )
    }

    func testFourteenDaysOneFullWeekIsFifty() {
        let start = Date(timeIntervalSince1970: 0)
        let w1 = CodexWeeklyAllowanceWindow(
            spanStart: start, spanEnd: start.addingTimeInterval(7 * day), usedPercent: 100
        )
        let asOf = start.addingTimeInterval(14 * day)
        let cycleEnd = start.addingTimeInterval(30 * day)
        XCTAssertEqual(
            CodexBillingUtilization.monthlyPacePercent(
                windows: [w1], cycleStart: start, asOf: asOf, cycleEnd: cycleEnd
            ),
            50
        )
    }

    func testSevenDaysHalfUsedIsFifty() {
        let start = Date(timeIntervalSince1970: 0)
        let w1 = CodexWeeklyAllowanceWindow(
            spanStart: start, spanEnd: start.addingTimeInterval(7 * day), usedPercent: 50
        )
        let asOf = start.addingTimeInterval(7 * day)
        let cycleEnd = start.addingTimeInterval(30 * day)
        XCTAssertEqual(
            CodexBillingUtilization.monthlyPacePercent(
                windows: [w1], cycleStart: start, asOf: asOf, cycleEnd: cycleEnd
            ),
            50
        )
    }

    func testThreeAndHalfDaysSixtyFiveIsOneThirty() {
        let start = Date(timeIntervalSince1970: 0)
        let asOf = start.addingTimeInterval(3.5 * day)
        // Live cumulative reading: supported span ends at as-of, not the scheduled weekly end.
        let w1 = CodexWeeklyAllowanceWindow(
            spanStart: start, spanEnd: asOf, usedPercent: 65
        )
        let cycleEnd = start.addingTimeInterval(30 * day)
        XCTAssertEqual(
            CodexBillingUtilization.monthlyPacePercent(
                windows: [w1], cycleStart: start, asOf: asOf, cycleEnd: cycleEnd
            ),
            130
        )
    }

    func testDailyAllocationHalfDayOfEightyFour() {
        let start = Date(timeIntervalSince1970: 0)
        let w1 = CodexWeeklyAllowanceWindow(
            spanStart: start, spanEnd: start.addingTimeInterval(7 * day), usedPercent: 84
        )
        let dayStart = start
        let dayEnd = start.addingTimeInterval(0.5 * day)
        let cycleEnd = start.addingTimeInterval(30 * day)
        let daily = CodexBillingUtilization.dailyUsedPercent(
            windows: [w1],
            dayStart: dayStart,
            dayEnd: dayEnd,
            cycleStart: start,
            asOf: start.addingTimeInterval(7 * day),
            cycleEnd: cycleEnd
        )
        XCTAssertEqual(daily ?? -1, 6.0, accuracy: 0.05)
    }

    func testPartialCycleContribution() {
        let start = Date(timeIntervalSince1970: 0)
        // 70% week, only 2 of 7 days in cycle → 0.20 equivalents
        let w1 = CodexWeeklyAllowanceWindow(
            spanStart: start.addingTimeInterval(-5 * day),
            spanEnd: start.addingTimeInterval(2 * day),
            usedPercent: 70
        )
        let asOf = start.addingTimeInterval(14 * day)
        let cycleEnd = start.addingTimeInterval(30 * day)
        let used = CodexBillingUtilization.monthlyUsedEquivalents(
            windows: [w1], cycleStart: start, asOf: asOf, cycleEnd: cycleEnd
        )
        XCTAssertEqual(used, 0.20, accuracy: 1e-9)
    }

    func testB4MissingTimingFixturePace() {
        // Dated weekly history only; 38% of ideal at 94% of cycle elapsed.
        let cycleStart = Date(timeIntervalSince1970: 0)
        let cycleEnd = cycleStart.addingTimeInterval(30 * day)
        let asOf = cycleStart.addingTimeInterval(0.94 * 30 * day)
        // Ideal weeks ≈ 0.94 * 30/7 ≈ 4.0286; need used ≈ 0.38 * ideal ≈ 1.5309
        let usedNeeded = 0.38 * (0.94 * 30 * day) / CodexBillingUtilization.weekSeconds
        let w1 = CodexWeeklyAllowanceWindow(
            spanStart: cycleStart,
            spanEnd: cycleStart.addingTimeInterval(usedNeeded / 1.0 * CodexBillingUtilization.weekSeconds),
            usedPercent: 100
        )
        // Construct windows that sum to the expected used equivalents via one full window + fraction.
        let fullWeeks = Int(usedNeeded)
        var windows: [CodexWeeklyAllowanceWindow] = []
        for i in 0..<fullWeeks {
            let s = cycleStart.addingTimeInterval(Double(i) * 7 * day)
            windows.append(CodexWeeklyAllowanceWindow(
                spanStart: s, spanEnd: s.addingTimeInterval(7 * day), usedPercent: 100
            ))
        }
        let frac = usedNeeded - Double(fullWeeks)
        if frac > 1e-9 {
            let s = cycleStart.addingTimeInterval(Double(fullWeeks) * 7 * day)
            windows.append(CodexWeeklyAllowanceWindow(
                spanStart: s,
                spanEnd: s.addingTimeInterval(7 * day),
                usedPercent: frac * 100
            ))
        }
        let pace = CodexBillingUtilization.monthlyPacePercent(
            windows: windows, cycleStart: cycleStart, asOf: asOf, cycleEnd: cycleEnd
        )
        let elapsed = CodexBillingUtilization.billingElapsedPercent(
            cycleStart: cycleStart, asOf: asOf, cycleEnd: cycleEnd
        )
        XCTAssertEqual(pace, 38)
        XCTAssertEqual(elapsed, 94)
        let _ = w1
    }

    func testHeatRampEndpoints() {
        let cold = CodexBillingUtilization.weekStripHeatRGB(usedPercent: 0)
        XCTAssertEqual(cold.r, 0.039, accuracy: 0.01)
        let mid = CodexBillingUtilization.weekStripHeatRGB(usedPercent: 40)
        XCTAssertEqual(mid.g, 0.722, accuracy: 0.02)
        let hot = CodexBillingUtilization.weekStripHeatRGB(usedPercent: 100)
        XCTAssertEqual(hot.r, 1.0, accuracy: 0.01)
        XCTAssertEqual(hot.g, 0.271, accuracy: 0.02)
    }
}
