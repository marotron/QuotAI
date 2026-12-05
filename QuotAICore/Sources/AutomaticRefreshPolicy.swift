import Foundation

/// Local-clock quiet hours use a half-open interval; equal times disable the window.
public enum AutomaticRefreshPolicy {
    public static func isQuiet(now: Date, enabled: Bool, startMinute: Int, endMinute: Int,
                               calendar: Calendar = .current) -> Bool {
        guard enabled, (0..<1440).contains(startMinute), (0..<1440).contains(endMinute),
              startMinute != endMinute else { return false }
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        return startMinute < endMinute
            ? minute >= startMinute && minute < endMinute
            : minute >= startMinute || minute < endMinute
    }

    /// A usable reading can activate a rule only until its known future reset.
    public static func thresholdEnd(meter: QuotaMeter, threshold: Int, now: Date) -> Date? {
        guard !meter.isUnavailable, let used = meter.percentUsed, used.isFinite,
              used >= Double(threshold), let end = meter.periodEnd, end > now else { return nil }
        return end
    }
}

/// While a quota window is exhausted and waiting on a known future reset, automatic polling
/// slows to a fixed cadence (early provider-side resets are still catchable) instead of
/// Fixed/Dynamic/high-usage acceleration. Post-reset pull-forward remains separate.
public enum ExhaustedQuotaRefresh {
    public static let intervalWhileExhausted: TimeInterval = 15 * 60

    public static func isWaiting(percentUsed: Double?, periodEnd: Date?, now: Date) -> Bool {
        guard let used = percentUsed, used.isFinite, used >= 100,
              let end = periodEnd, end > now else { return false }
        return true
    }

    public static func isWaiting(meters: [QuotaMeter], now: Date) -> Bool {
        meters.contains { isWaiting(percentUsed: $0.percentUsed, periodEnd: $0.periodEnd, now: now) }
    }

    public static func isWaiting(windows: [CodexQuotaWindow], now: Date) -> Bool {
        windows.contains { isWaiting(percentUsed: $0.usedPercent, periodEnd: $0.resetsAt, now: now) }
    }

    /// Exhausted waiting replaces Fixed/Dynamic/high-usage; otherwise keep `base`.
    public static func interval(base: TimeInterval, waiting: Bool) -> TimeInterval {
        waiting ? intervalWhileExhausted : base
    }
}
