import Foundation

/// Dated Codex window for monthly billing plots (spec §4).
public struct CodexBillingPlotWindow: Equatable, Identifiable, Sendable {
    public enum Kind: String, Equatable, Sendable { case weekly, short }

    public var id: String
    public var kind: Kind
    public var start: Date
    public var end: Date
    public var usedPercent: Double
    public var observedAt: Date
    /// Pace allocation end (capped at last observation / as-of).
    public var supportedEnd: Date

    public init(
        id: String,
        kind: Kind,
        start: Date,
        end: Date,
        usedPercent: Double,
        observedAt: Date,
        supportedEnd: Date
    ) {
        self.id = id
        self.kind = kind
        self.start = start
        self.end = end
        self.usedPercent = usedPercent
        self.observedAt = observedAt
        self.supportedEnd = supportedEnd
    }

    public var allowanceWindow: CodexWeeklyAllowanceWindow {
        CodexWeeklyAllowanceWindow(
            spanStart: start,
            spanEnd: max(start, min(supportedEnd, end)),
            usedPercent: usedPercent
        )
    }
}

/// Collects monthly plot windows from observations + live meters.
public enum CodexBillingPlotModel {
    public static func kind(forDuration duration: TimeInterval) -> CodexBillingPlotWindow.Kind? {
        let tol = CodexFiveHourWeeklyRatioWindows.durationTolerance
        guard duration > 0 else { return nil }
        if abs(duration - CodexFiveHourWeeklyRatioWindows.longTarget)
            / CodexFiveHourWeeklyRatioWindows.longTarget <= tol { return .weekly }
        if abs(duration - CodexFiveHourWeeklyRatioWindows.shortTarget)
            / CodexFiveHourWeeklyRatioWindows.shortTarget <= tol { return .short }
        return nil
    }

    /// Same-window reset jitter (matches observation classifier).
    public static let anchorTolerance: TimeInterval = CodexWindowObservationClassifier.anchorJitter

    /// Weekly windows that overlap at least this fraction of the shorter span are one window.
    public static let weeklyOverlapMergeFraction: Double = 0.5

    /// True when `candidate` should collapse into `existing` (jitter or weekly replacement).
    public static func isSamePlotWindow(
        _ existing: CodexBillingPlotWindow,
        kind: CodexBillingPlotWindow.Kind,
        start: Date,
        end: Date
    ) -> Bool {
        guard existing.kind == kind else { return false }
        if abs(existing.end.timeIntervalSince(end)) <= anchorTolerance,
           abs(existing.start.timeIntervalSince(start)) <= anchorTolerance {
            return true
        }
        guard kind == .weekly else { return false }
        let overlap = CodexBillingUtilization.overlapSeconds(
            aStart: existing.start, aEnd: existing.end, bStart: start, bEnd: end
        )
        let shorter = min(
            existing.end.timeIntervalSince(existing.start),
            end.timeIntervalSince(start)
        )
        return shorter > 0 && overlap / shorter >= weeklyOverlapMergeFraction
    }

    /// Deduped windows overlapping `[cycleStart, cycleEnd)`.
    public static func windows(
        records: [CodexWindowObservationRecord],
        liveWindows: [CodexQuotaWindow],
        cycleStart: Date,
        cycleEnd: Date,
        asOf: Date
    ) -> [CodexBillingPlotWindow] {
        var byKey: [String: CodexBillingPlotWindow] = [:]

        func mergeKey(kind: CodexBillingPlotWindow.Kind, start: Date, end: Date) -> String {
            if let existing = byKey.values.first(where: {
                isSamePlotWindow($0, kind: kind, start: start, end: end)
            }) {
                return existing.id
            }
            return "\(kind.rawValue)|\(Int(start.timeIntervalSince1970))|\(Int(end.timeIntervalSince1970))"
        }

        func upsert(
            kind: CodexBillingPlotWindow.Kind,
            start: Date,
            end: Date,
            used: Double,
            observedAt: Date,
            supportedEnd: Date
        ) {
            guard CodexBillingUtilization.overlapSeconds(
                aStart: start, aEnd: end, bStart: cycleStart, bEnd: cycleEnd
            ) > 0 else { return }
            let key = mergeKey(kind: kind, start: start, end: end)
            let next = CodexBillingPlotWindow(
                id: key, kind: kind, start: start, end: end,
                usedPercent: used, observedAt: observedAt, supportedEnd: supportedEnd
            )
            if let existing = byKey[key], existing.observedAt > next.observedAt { return }
            byKey[key] = next
        }

        for record in records {
            guard record.coverage == .dated,
                  let duration = record.durationSeconds,
                  let kind = kind(forDuration: duration),
                  let resetsAt = record.resetsAt,
                  let used = record.usedPercent
            else { continue }
            // Skip idle ≈5h marks (window not started until first use).
            if kind == .short, used <= 0 { continue }
            let start = resetsAt.addingTimeInterval(-duration)
            upsert(
                kind: kind, start: start, end: resetsAt, used: used,
                observedAt: record.observedAt,
                supportedEnd: min(resetsAt, max(start, min(record.observedAt, asOf)))
            )
        }

        for window in liveWindows {
            guard let duration = window.duration,
                  let kind = kind(forDuration: duration),
                  let resetsAt = window.resetsAt,
                  let used = window.usedPercent
            else { continue }
            if kind == .short, CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(window, at: asOf) {
                continue
            }
            let start = resetsAt.addingTimeInterval(-duration)
            upsert(
                kind: kind, start: start, end: resetsAt, used: used,
                observedAt: asOf,
                supportedEnd: min(resetsAt, max(start, asOf))
            )
        }

        return byKey.values.sorted { $0.start < $1.start }
    }

    /// Short marks only where they intersect a weekly window (spec §4).
    public static func shortClippedToWeekly(
        _ short: [CodexBillingPlotWindow],
        weekly: [CodexBillingPlotWindow]
    ) -> [CodexBillingPlotWindow] {
        short.flatMap { session in
            weekly.compactMap { week -> CodexBillingPlotWindow? in
                let start = max(session.start, week.start)
                let end = min(session.end, week.end)
                guard end > start else { return nil }
                return CodexBillingPlotWindow(
                    id: "\(session.id)|\(week.id)",
                    kind: .short,
                    start: start,
                    end: end,
                    usedPercent: session.usedPercent,
                    observedAt: session.observedAt,
                    supportedEnd: min(session.supportedEnd, end)
                )
            }
        }
    }

    /// Local days intersecting `[cycleStart, cycleEnd)`.
    public static func billingDays(
        cycleStart: Date,
        cycleEnd: Date,
        calendar: Calendar = .current
    ) -> [Date] {
        guard cycleEnd > cycleStart else { return [] }
        var days: [Date] = []
        var cursor = calendar.startOfDay(for: cycleStart)
        while cursor < cycleEnd {
            let next = calendar.date(byAdding: .day, value: 1, to: cursor) ?? cycleEnd
            if next > cycleStart { days.append(cursor) }
            cursor = next
            if days.count > 400 { break }
        }
        return days
    }

    /// Monday = 0 … Sunday = 6.
    public static func mondayIndex(_ date: Date, calendar: Calendar = .current) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }
}
