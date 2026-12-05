import Foundation

/// Quota families that share one Connect call each.
public enum RefreshFamily: Equatable, Sendable, CaseIterable {
    case cursor
    case grok
}

/// When to poll Cursor vs Grok under one shared schedule or fixed interval.
public enum RefreshPlanner {
    /// Families whose last fetch is missing or at least as old as their interval.
    /// `cursorForced` / `grokForced` replace Fixed/Dynamic/override composition (e.g. exhausted wait).
    /// `cursorOverride` / `grokOverride` only shorten via `min` (high-usage rules).
    public static func dueFamilies(
        dynamic: Bool,
        fixedMinutes: Int,
        schedule: RefreshSchedule,
        cursorPeriodEnds: [Date],
        grokPeriodEnds: [Date],
        lastCursor: Date?,
        lastGrok: Date?,
        now: Date,
        cursorOverride: TimeInterval? = nil,
        grokOverride: TimeInterval? = nil,
        cursorForced: TimeInterval? = nil,
        grokForced: TimeInterval? = nil
    ) -> [RefreshFamily] {
        let cursorInterval = resolvedInterval(
            forced: cursorForced, override: cursorOverride, dynamic: dynamic,
            fixedMinutes: fixedMinutes, schedule: schedule, periodEnds: cursorPeriodEnds, now: now
        )
        let grokInterval = resolvedInterval(
            forced: grokForced, override: grokOverride, dynamic: dynamic,
            fixedMinutes: fixedMinutes, schedule: schedule, periodEnds: grokPeriodEnds, now: now
        )
        var due: [RefreshFamily] = []
        if isDue(last: lastCursor, interval: cursorInterval, now: now) {
            due.append(.cursor)
        }
        if isDue(last: lastGrok, interval: grokInterval, now: now) {
            due.append(.grok)
        }
        return due
    }

    /// Earliest wall time a family becomes due (or `now` if already due / never fetched).
    public static func nextFire(
        dynamic: Bool,
        fixedMinutes: Int,
        schedule: RefreshSchedule,
        cursorPeriodEnds: [Date],
        grokPeriodEnds: [Date],
        lastCursor: Date?,
        lastGrok: Date?,
        now: Date,
        cursorOverride: TimeInterval? = nil,
        grokOverride: TimeInterval? = nil,
        cursorForced: TimeInterval? = nil,
        grokForced: TimeInterval? = nil
    ) -> Date {
        let cursorInterval = resolvedInterval(
            forced: cursorForced, override: cursorOverride, dynamic: dynamic,
            fixedMinutes: fixedMinutes, schedule: schedule, periodEnds: cursorPeriodEnds, now: now
        )
        let grokInterval = resolvedInterval(
            forced: grokForced, override: grokOverride, dynamic: dynamic,
            fixedMinutes: fixedMinutes, schedule: schedule, periodEnds: grokPeriodEnds, now: now
        )
        let cursorFire = dueAt(last: lastCursor, interval: cursorInterval, now: now)
        let grokFire = dueAt(last: lastGrok, interval: grokInterval, now: now)
        return min(cursorFire, grokFire)
    }

    private static func resolvedInterval(
        forced: TimeInterval?,
        override: TimeInterval?,
        dynamic: Bool,
        fixedMinutes: Int,
        schedule: RefreshSchedule,
        periodEnds: [Date],
        now: Date
    ) -> TimeInterval {
        if let forced { return forced }
        return min(override ?? .infinity, interval(
            dynamic: dynamic,
            fixedMinutes: fixedMinutes,
            schedule: schedule,
            periodEnds: periodEnds,
            now: now
        ))
    }

    /// Seconds until this family's next poll under dynamic schedule or fixed minutes.
    public static func interval(
        dynamic: Bool,
        fixedMinutes: Int,
        schedule: RefreshSchedule,
        periodEnds: [Date],
        now: Date
    ) -> TimeInterval {
        if dynamic {
            return schedule.interval(periodEnds: periodEnds, now: now)
        }
        return TimeInterval(max(1, fixedMinutes) * 60)
    }

    private static func isDue(last: Date?, interval: TimeInterval, now: Date) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) >= interval
    }

    private static func dueAt(last: Date?, interval: TimeInterval, now: Date) -> Date {
        guard let last else { return now }
        let at = last.addingTimeInterval(interval)
        return at > now ? at : now
    }
}

/// Pull Cursor/Grok forward shortly after a known period end so Fixed/Dynamic cadence
/// is not required to clear **Reset passed · awaiting refresh**.
public enum PeriodResetRefresh {
    public static let graceAfterReset: TimeInterval = 10

    /// Soonest wall time to read again for an elapsed (or imminent) period end, or `nil` if none pending.
    /// Skips ends already covered by a successful refresh at or after that boundary.
    public static func anticipatedFire(
        periodEnds: [Date],
        lastSuccessfulRefresh: Date?,
        now: Date,
        grace: TimeInterval = graceAfterReset
    ) -> Date? {
        var soonest: Date?
        let grace = max(0, grace)
        for end in periodEnds {
            guard end.timeIntervalSinceReferenceDate.isFinite else { continue }
            if let lastSuccessfulRefresh, lastSuccessfulRefresh >= end { continue }
            let due = end.addingTimeInterval(grace)
            let fire = due > now ? due : now
            soonest = soonest.map { min($0, fire) } ?? fire
        }
        return soonest
    }
}
