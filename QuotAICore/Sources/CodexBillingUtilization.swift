import Foundation

/// One weekly-window contribution for monthly/daily allocation (spec §5).
public struct CodexWeeklyAllowanceWindow: Equatable, Sendable {
    /// Supported time span represented by the reading (half-open preferred at call sites).
    public var spanStart: Date
    public var spanEnd: Date
    /// Used percentage 0…100 for that span.
    public var usedPercent: Double

    public init(spanStart: Date, spanEnd: Date, usedPercent: Double) {
        self.spanStart = spanStart
        self.spanEnd = spanEnd
        self.usedPercent = usedPercent
    }

    public var allowanceFraction: Double { usedPercent / 100 }
}

/// Monthly pace and daily allocation from dated weekly windows (spec §5).
public enum CodexBillingUtilization {
    public static let weekSeconds: TimeInterval = 7 * 24 * 60 * 60

    /// `A × seconds(W ∩ B) / seconds(W)`.
    public static func allocatedWeeklyAllowance(
        window: CodexWeeklyAllowanceWindow,
        into intervalStart: Date,
        intervalEnd: Date
    ) -> Double {
        let w = seconds(window.spanStart, window.spanEnd)
        guard w > 0 else { return 0 }
        let overlap = overlapSeconds(
            aStart: window.spanStart, aEnd: window.spanEnd,
            bStart: intervalStart, bEnd: intervalEnd
        )
        guard overlap > 0 else { return 0 }
        return window.allowanceFraction * overlap / w
    }

    public static func monthlyUsedEquivalents(
        windows: [CodexWeeklyAllowanceWindow],
        cycleStart: Date,
        asOf: Date,
        cycleEnd: Date
    ) -> Double {
        let elapsed = elapsedBillingSeconds(cycleStart: cycleStart, asOf: asOf, cycleEnd: cycleEnd)
        guard elapsed > 0 else { return 0 }
        let intervalEnd = cycleStart.addingTimeInterval(elapsed)
        return windows.reduce(0) {
            $0 + allocatedWeeklyAllowance(window: $1, into: cycleStart, intervalEnd: intervalEnd)
        }
    }

    public static func monthlyIdealEquivalents(
        cycleStart: Date,
        asOf: Date,
        cycleEnd: Date
    ) -> Double {
        elapsedBillingSeconds(cycleStart: cycleStart, asOf: asOf, cycleEnd: cycleEnd) / weekSeconds
    }

    /// Whole percent. Nil when elapsed is zero or ideal is non-positive.
    public static func monthlyPacePercent(
        windows: [CodexWeeklyAllowanceWindow],
        cycleStart: Date,
        asOf: Date,
        cycleEnd: Date
    ) -> Int? {
        let ideal = monthlyIdealEquivalents(cycleStart: cycleStart, asOf: asOf, cycleEnd: cycleEnd)
        guard ideal > 0 else { return nil }
        let used = monthlyUsedEquivalents(
            windows: windows, cycleStart: cycleStart, asOf: asOf, cycleEnd: cycleEnd
        )
        return QuotaPercent.display(100 * used / ideal)
    }

    public static func billingElapsedPercent(
        cycleStart: Date,
        asOf: Date,
        cycleEnd: Date
    ) -> Int? {
        let total = cycleEnd.timeIntervalSince(cycleStart)
        guard total > 0 else { return nil }
        let elapsed = elapsedBillingSeconds(cycleStart: cycleStart, asOf: asOf, cycleEnd: cycleEnd)
        return QuotaPercent.display(100 * elapsed / total)
    }

    /// Share of one weekly allowance assigned to a local calendar day ∩ elapsed billing.
    public static func dailyUsedPercent(
        windows: [CodexWeeklyAllowanceWindow],
        dayStart: Date,
        dayEnd: Date,
        cycleStart: Date,
        asOf: Date,
        cycleEnd: Date
    ) -> Double? {
        let elapsed = elapsedBillingSeconds(cycleStart: cycleStart, asOf: asOf, cycleEnd: cycleEnd)
        guard elapsed > 0 else { return nil }
        let elapsedEnd = cycleStart.addingTimeInterval(elapsed)
        let sliceStart = max(dayStart, cycleStart)
        let sliceEnd = min(dayEnd, elapsedEnd)
        guard sliceEnd > sliceStart else { return nil }
        let sum = windows.reduce(0.0) {
            $0 + allocatedWeeklyAllowance(window: $1, into: sliceStart, intervalEnd: sliceEnd)
        }
        return 100 * sum
    }

    public static func elapsedBillingSeconds(
        cycleStart: Date,
        asOf: Date,
        cycleEnd: Date
    ) -> TimeInterval {
        let total = cycleEnd.timeIntervalSince(cycleStart)
        guard total > 0 else { return 0 }
        return min(max(asOf.timeIntervalSince(cycleStart), 0), total)
    }

    public static func overlapSeconds(
        aStart: Date, aEnd: Date,
        bStart: Date, bEnd: Date
    ) -> TimeInterval {
        let start = max(aStart, bStart)
        let end = min(aEnd, bEnd)
        return max(0, end.timeIntervalSince(start))
    }

    private static func seconds(_ start: Date, _ end: Date) -> TimeInterval {
        max(0, end.timeIntervalSince(start))
    }

    /// Heat ramp for 5-hour week-strip marks: blue → teal ≈40% → amber ≈75% → red at 100%.
    public static func weekStripHeatRGB(usedPercent: Double) -> (r: Double, g: Double, b: Double) {
        let t = min(max(usedPercent / 100, 0), 1)
        let blue = (r: 0.039, g: 0.518, b: 1.0)       // #0a84ff
        let teal = (r: 0.078, g: 0.722, b: 0.651)     // #14b8a6
        let amber = (r: 1.0, g: 0.624, b: 0.039)      // #ff9f0a
        let red = (r: 1.0, g: 0.271, b: 0.227)        // #ff453a
        if t <= 0.4 {
            return lerp(blue, teal, t / 0.4)
        }
        if t <= 0.75 {
            return lerp(teal, amber, (t - 0.4) / 0.35)
        }
        return lerp(amber, red, (t - 0.75) / 0.25)
    }

    private static func lerp(
        _ a: (r: Double, g: Double, b: Double),
        _ b: (r: Double, g: Double, b: Double),
        _ t: Double
    ) -> (r: Double, g: Double, b: Double) {
        let u = min(max(t, 0), 1)
        return (
            r: a.r + (b.r - a.r) * u,
            g: a.g + (b.g - a.g) * u,
            b: a.b + (b.b - a.b) * u
        )
    }
}
