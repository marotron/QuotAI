import Foundation

public enum QuotaHistoryDateRange {
    public static func format(start: Date, end: Date?, calendar: Calendar = .current, locale: Locale = .current, now: Date = Date(), includeToday: Bool = true, includeTimeAcrossDays: Bool = false) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale

        func value(_ date: Date, _ pattern: String) -> String {
            formatter.dateFormat = pattern
            return formatter.string(from: date)
        }

        let currentYear = calendar.component(.year, from: now)
        func dayMonthYear(_ date: Date) -> String {
            let dateText = value(date, calendar.component(.year, from: date) == currentYear ? "d MMM" : "d MMM yyyy")
            return includeToday && calendar.isDate(date, inSameDayAs: now) ? dateText + " (today)" : dateText
        }

        guard let end else { return dayMonthYear(start) + ", " + value(start, "H:mm") }
        let first = calendar.dateComponents([.year, .month, .day, .hour], from: start)
        let last = calendar.dateComponents([.year, .month, .day, .hour], from: end)
        if first.year == last.year && first.month == last.month && first.day == last.day {
            let sameHour = first.hour == last.hour
            let times = value(start, "H:mm") + " – " + value(end, sameHour ? "mm" : "H:mm")
            return dayMonthYear(start) + ", " + times
        }
        if includeTimeAcrossDays || calendar.isDate(start, inSameDayAs: now) || calendar.isDate(end, inSameDayAs: now) {
            return dayMonthYear(start) + ", " + value(start, "H:mm") + " – " + dayMonthYear(end) + ", " + value(end, "H:mm")
        }
        if first.year == last.year && first.month == last.month {
            return value(start, "d") + " – " + dayMonthYear(end)
        }
        if first.year == last.year {
            return value(start, "d MMM") + " – " + dayMonthYear(end)
        }
        return dayMonthYear(start) + " – " + dayMonthYear(end)
    }
}
