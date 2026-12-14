import XCTest
@testable import QuotAICore

final class RemainingTimeTests: XCTestCase {
    func testFullDays() {
        XCTAssertEqual(RemainingTime.format(seconds: 2 * 86_400), "2d")
        XCTAssertEqual(RemainingTime.format(seconds: 86_400), "1d")
    }

    func testUnderOneDayUsesHours() {
        XCTAssertEqual(RemainingTime.format(seconds: 86_399), "23h")
        XCTAssertEqual(RemainingTime.format(seconds: 5 * 3_600), "5h")
        XCTAssertEqual(RemainingTime.format(seconds: 3_600), "1h")
    }

    func testUnderOneHourUsesMinutes() {
        XCTAssertEqual(RemainingTime.format(seconds: 3_599), "59m")
        XCTAssertEqual(RemainingTime.format(seconds: 15 * 60), "15m")
        XCTAssertEqual(RemainingTime.format(seconds: 45.60 * 60), "45m")
        XCTAssertEqual(RemainingTime.format(seconds: 51 * 60 + 30), "51m")
        XCTAssertEqual(RemainingTime.format(seconds: 1), "0m")
        XCTAssertEqual(RemainingTime.format(seconds: 0), "0m")
    }

    func testDaysHelper() {
        XCTAssertEqual(RemainingTime.format(days: 3), "3d")
        XCTAssertEqual(RemainingTime.format(days: 0.5), "12h")
    }

    func testDetailedCombinesUnits() {
        XCTAssertEqual(RemainingTime.formatDetailed(seconds: 29 * 86_400 + 14 * 3_600), "29d 14h")
        XCTAssertEqual(RemainingTime.formatDetailed(seconds: 5 * 86_400), "5d")
        XCTAssertEqual(RemainingTime.formatDetailed(seconds: 5 * 3_600 + 12 * 60), "5h 12m")
        XCTAssertEqual(RemainingTime.formatDetailed(seconds: 4 * 60), "4m")
        XCTAssertEqual(RemainingTime.formatDetailed(seconds: 0), "0m")
    }

    func testLockoutStackDays() {
        // Both values single-digit: no zero padding.
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 2 * 86_400 + 3 * 3_600), ["2D", "3H"])
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 25 * 3_600), ["1D", "1H"])
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 2 * 86_400), ["2D", "0H"])
        // A mixed value ≥ 10 keeps padding for the whole stack.
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 86_400 + 13 * 3_600), ["01D", "13H"])
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 123 * 86_400 + 4 * 3_600), ["123D", "04H"])
    }

    func testLockoutStackHours() {
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 1 * 3_600 + 2 * 60 + 3), ["1H", "2M"])
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 5 * 3_600), ["5H", "0M"])
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 13 * 3_600 + 5 * 60), ["13H", "05M"])
    }

    func testDealTimeoutStackDays() {
        XCTAssertEqual(RemainingTime.dealTimeoutStack(seconds: 4 * 86_400 + 13 * 3_600), ["4", "d"])
        XCTAssertEqual(RemainingTime.dealTimeoutStack(seconds: 25 * 3_600), ["1", "d"])
        XCTAssertEqual(RemainingTime.dealTimeoutStack(seconds: 4 * 86_400), ["4", "d"])
    }

    func testDealTimeoutStackHours() {
        XCTAssertEqual(RemainingTime.dealTimeoutStack(seconds: 13 * 3_600 + 45 * 60), ["13", "h"])
        XCTAssertEqual(RemainingTime.dealTimeoutStack(seconds: 3_600), ["1", "h"])
    }

    func testDealCountdownBoundaries() {
        XCTAssertEqual(RemainingTime.dealTimeoutStack(seconds: 86_399), ["23", "h"])
        XCTAssertEqual(RemainingTime.dealTimeoutStack(seconds: 86_400), ["1", "d"])
        XCTAssertEqual(RemainingTime.dealTimeoutStack(seconds: 3_599), ["59", "m"])
        XCTAssertEqual(RemainingTime.dealTimeoutStack(seconds: 3_600), ["1", "h"])
    }

    func testDealTimeoutStackMinutes() {
        XCTAssertEqual(RemainingTime.dealTimeoutStack(seconds: 45 * 60), ["45", "m"])
        XCTAssertEqual(RemainingTime.dealTimeoutStack(seconds: 30), ["0", "m"])
    }

    func testDealTimeoutColumnsDays() {
        XCTAssertEqual(RemainingTime.dealTimeoutColumns(seconds: 8 * 86_400 + 13 * 3_600), ["8d", "13h"])
        XCTAssertEqual(RemainingTime.dealTimeoutColumns(seconds: 86_400), ["1d", "0h"])
    }

    func testDealTimeoutColumn() {
        XCTAssertEqual(RemainingTime.dealTimeoutColumn(seconds: 8 * 86_400 + 13 * 3_600), ["8d"])
        XCTAssertEqual(RemainingTime.dealTimeoutColumn(seconds: 13 * 3_600 + 45 * 60), ["13h"])
        XCTAssertEqual(RemainingTime.dealTimeoutColumn(seconds: 45 * 60), ["45m"])
        XCTAssertEqual(RemainingTime.dealTimeoutColumn(seconds: 30), ["0m"])
    }

    func testDealTimeoutColumnsHoursAndMinutes() {
        XCTAssertEqual(RemainingTime.dealTimeoutColumns(seconds: 13 * 3_600 + 45 * 60), ["13h", "45m"])
        XCTAssertEqual(RemainingTime.dealTimeoutColumns(seconds: 3_600), ["1h", "0m"])
        XCTAssertEqual(RemainingTime.dealTimeoutColumns(seconds: 45 * 60), ["45m"])
        XCTAssertEqual(RemainingTime.dealTimeoutColumns(seconds: 30), ["0m"])
    }

    func testDealTimeoutRemainderFraction() {
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 3 * 86_400 + 20 * 3_600), 20.0 / 24.0, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 4 * 86_400 + 13 * 3_600), 13.0 / 24.0, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 3 * 3_600 + 20 * 60), 1.0 / 3.0, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 13 * 3_600 + 45 * 60), 0.75, accuracy: 0.001)
    }

    func testDealTimeoutRemainderFractionBoundaries() {
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 86_400), 0, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 86_399), 3_599.0 / 3_600.0, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 3_600), 0, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 0), 0, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: -60), 0, accuracy: 0.001)
    }

    func testDealTimeoutRemainderFractionMinutesQuantizedToSixSeconds() {
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 45 * 60), 0, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 45 * 60 + 5), 0, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 45 * 60 + 30), 0.5, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 45 * 60 + 35), 0.5, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 45 * 60 + 36), 0.6, accuracy: 0.001)
        XCTAssertEqual(RemainingTime.dealTimeoutRemainderFraction(seconds: 59), 0.9, accuracy: 0.001)
    }

    func testMenuBarLabelCapitalizesUnit() {
        XCTAssertEqual(RemainingTime.menuBarLabel("5d"), "5D")
        XCTAssertEqual(RemainingTime.menuBarLabel("13h"), "13H")
        XCTAssertEqual(RemainingTime.menuBarLabel("45m"), "45M")
        XCTAssertEqual(RemainingTime.menuBarLabel("d"), "D")
        XCTAssertEqual(RemainingTime.menuBarLabel("5H"), "5H")
    }

    func testMenuBarLabelLeavesOtherLabelsUntouched() {
        XCTAssertEqual(RemainingTime.menuBarLabel("38%"), "38%")
        XCTAssertEqual(RemainingTime.menuBarLabel("—"), "—")
        XCTAssertEqual(RemainingTime.menuBarLabel("↻"), "↻")
        XCTAssertEqual(RemainingTime.menuBarLabel("29d 14h"), "29d 14h")
        XCTAssertEqual(RemainingTime.menuBarLabel(""), "")
    }

    func testLockoutStackMinutes() {
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 42 * 60 + 10), ["42M", "10S"])
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 19 * 60 + 45), ["19M", "45S"])
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 59), ["00M", "59S"])
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 9 * 60 + 5), ["9M", "5S"])
        XCTAssertEqual(RemainingTime.lockoutStack(seconds: 0.4), ["↻"])
    }
}
