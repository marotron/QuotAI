import XCTest
@testable import QuotAICore

final class QuotaHistoryDateRangeTests: XCTestCase {
    func testCalendarBoundariesAnd24HourTimes() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let locale = Locale(identifier: "en_GB")
        func date(_ value: String) -> Date { ISO8601DateFormatter().date(from: value)! }
        func formatted(_ a: String, _ b: String) -> String {
            QuotaHistoryDateRange.format(start: date(a), end: date(b), calendar: calendar, locale: locale, now: date("2026-12-05T12:00:00Z"))
        }
        XCTAssertEqual(formatted("2026-12-03T13:04:05Z", "2026-12-03T13:47:09Z"), "3 Dec, 13:04 – 47")
        XCTAssertEqual(formatted("2026-12-03T13:04:05Z", "2026-12-03T15:47:09Z"), "3 Dec, 13:04 – 15:47")
        XCTAssertEqual(formatted("2026-12-03T13:04:05Z", "2026-12-10T15:47:09Z"), "3 – 10 Dec")
        XCTAssertEqual(formatted("2026-11-26T13:04:05Z", "2026-12-03T15:47:09Z"), "26 Nov – 3 Dec")
        XCTAssertEqual(formatted("2026-12-31T13:04:05Z", "2027-01-01T15:47:09Z"), "31 Dec – 1 Jan 2027")
        XCTAssertEqual(formatted("2026-12-05T13:04:05Z", "2026-12-05T15:47:09Z"), "5 Dec (today), 13:04 – 15:47")
        XCTAssertEqual(formatted("2026-12-05T13:04:05Z", "2026-12-05T13:47:09Z"), "5 Dec (today), 13:04 – 47")
        XCTAssertEqual(formatted("2026-12-03T13:04:05Z", "2026-12-05T15:47:09Z"), "3 Dec, 13:04 – 5 Dec (today), 15:47")
        XCTAssertEqual(formatted("2026-12-05T13:04:05Z", "2026-12-10T15:47:09Z"), "5 Dec (today), 13:04 – 10 Dec, 15:47")
        XCTAssertEqual(QuotaHistoryDateRange.format(start: date("2026-11-30T23:45:00Z"), end: date("2026-12-01T09:30:00Z"), calendar: calendar, locale: locale, now: date("2026-12-05T12:00:00Z"), includeTimeAcrossDays: true), "30 Nov, 23:45 – 1 Dec, 9:30")
        let janFirst = date("2027-01-01T16:00:00Z")
        XCTAssertEqual(QuotaHistoryDateRange.format(start: date("2026-12-31T03:04:00Z"), end: date("2027-01-01T15:47:00Z"), calendar: calendar, locale: locale, now: janFirst), "31 Dec 2026, 3:04 – 1 Jan (today), 15:47")
        XCTAssertEqual(QuotaHistoryDateRange.format(start: date("2026-12-03T13:04:05Z"), end: date("2026-12-05T15:47:09Z"), calendar: calendar, locale: locale, now: date("2026-12-05T12:00:00Z"), includeToday: false), "3 Dec, 13:04 – 5 Dec, 15:47")
        XCTAssertEqual(formatted("2025-12-31T13:04:05Z", "2026-01-01T15:47:09Z"), "31 Dec 2025 – 1 Jan")
        XCTAssertEqual(formatted("2025-12-03T13:04:05Z", "2025-12-10T15:47:09Z"), "3 – 10 Dec 2025")
    }
}
