import Foundation

/// A reported new weekly schedule overlaps the preceding schedule.
public struct CodexEarlyWindowReset: Identifiable, Codable, Equatable, Sendable {
    public enum Evidence: String, Codable, Sendable {
        case possible
        case observed
    }

    public var id: String
    public let meterId: PaceHistoryMeterId
    public var accountID: String?
    public let periodStart: Date
    public let scheduledEnd: Date
    public let newStart: Date
    public let newEnd: Date
    public let evidence: Evidence
    /// Actual readings only; compact chart cells never supply these fields.
    public let beforeUsedPct: Double?
    public let afterUsedPct: Double?
    public let beforeTimestamp: Date?
    public let afterTimestamp: Date?

    /// Superseded scheduled remainder: new start → old scheduled end. Drawn as a
    /// neutral remainder, not as the reset event itself.
    public var overlapElapsedSpan: (lo: Double, hi: Double)? {
        CodexFiveHourWeeklyRatioChartSpan.elapsedPercentSpan(
            start: newStart, end: scheduledEnd, periodStart: periodStart, periodEnd: scheduledEnd
        )
    }

    /// Short reset-boundary band on the old window's elapsed axis: last old reading →
    /// first new reading when retained, otherwise collapsed onto `newStart` (callers
    /// widen it to a minimum visible width). Zero-width is valid here.
    public var boundaryElapsedSpan: (lo: Double, hi: Double)? {
        guard let lo = CursorDiscrepancyElapsed.percent(
            at: beforeTimestamp ?? newStart, periodStart: periodStart, periodEnd: scheduledEnd
        ), let hi = CursorDiscrepancyElapsed.percent(
            at: afterTimestamp ?? newStart, periodStart: periodStart, periodEnd: scheduledEnd
        ) else { return nil }
        return (min(lo, hi), max(lo, hi))
    }

    /// Reading-gap span on the old window's elapsed axis: last reading of the old
    /// window → first reading of the successor window. This is the uncertainty
    /// interval the amber band should span; callers pass plotted-reading timestamps
    /// (original for full-resolution traces, grid-reconstructed for compact ones —
    /// display only, never evidence for the observed/possible classification).
    public func readingGapElapsedSpan(lastOldReading: Date, firstNewReading: Date) -> (lo: Double, hi: Double)? {
        guard let lo = CursorDiscrepancyElapsed.percent(
            at: lastOldReading, periodStart: periodStart, periodEnd: scheduledEnd
        ), let hi = CursorDiscrepancyElapsed.percent(
            at: firstNewReading, periodStart: periodStart, periodEnd: scheduledEnd
        ) else { return nil }
        return (min(lo, hi), max(lo, hi))
    }

    /// Elapsed % of `newStart` within the old scheduled window (boundary rule position).
    public var newStartElapsed: Double? {
        CursorDiscrepancyElapsed.percent(
            at: newStart, periodStart: periodStart, periodEnd: scheduledEnd
        )
    }

    static func stableID(meter: PaceHistoryMeterId, accountID: String?, oldStart: Date, newStart: Date) -> String {
        "\(meter.rawValue)|\(accountID ?? "")|\(oldStart.timeIntervalSince1970)|\(newStart.timeIntervalSince1970)"
    }
}

public enum CodexEarlyWindowResetDetector {
    private struct Key: Hashable {
        let meter: PaceHistoryMeterId
        let accountID: String?
    }

    /// Capture the transition before compaction discards the old full-resolution series.
    public static func event(before: PaceHistorySample, after: PaceHistorySample) -> CodexEarlyWindowReset? {
        guard before.meterId == after.meterId, before.accountID == after.accountID,
              before.timestamp < after.timestamp,
              after.periodStart.timeIntervalSince(before.periodStart) > CodexWindowObservationClassifier.anchorJitter
        else { return nil }
        let periods = [before, after].map { sample in
            PaceHistorySampleStore.ResetPeriod(
                meterId: sample.meterId, accountID: sample.accountID, start: sample.periodStart,
                end: sample.periodEnd, firstReading: sample, lastReading: sample
            )
        }
        return events(in: periods).first
    }

    /// Adjacent reported schedules only. A compact archive can support a possible overlap,
    /// but not the usage drop or observation times needed to classify it as observed.
    public static func events(in periods: [PaceHistorySampleStore.ResetPeriod]) -> [CodexEarlyWindowReset] {
        let weekly = periods.filter { period in
            guard case .codex(let id) = period.meterId, let end = period.end else { return false }
            return CodexWeeklyHistoryPeriod(
                windowID: id, duration: end.timeIntervalSince(period.start), resetsAt: end
            ) != nil
        }
        let grouped = Dictionary(grouping: weekly) { Key(meter: $0.meterId, accountID: $0.accountID) }
        return grouped.values.flatMap { group -> [CodexEarlyWindowReset] in
            let ordered = group.sorted { $0.start < $1.start }
            return zip(ordered, ordered.dropFirst()).compactMap { old, next in
                guard let oldEnd = old.end, let newEnd = next.end,
                      next.start.timeIntervalSince(old.start) > CodexWindowObservationClassifier.anchorJitter,
                      next.start < oldEnd else { return nil }
                let before = old.lastReading
                let after = next.firstReading
                if let before, let after, before.timestamp >= after.timestamp { return nil }
                let observed: Bool
                if let before, let after {
                    observed = before.timestamp < next.start && after.timestamp >= next.start
                        && after.timestamp < oldEnd && before.timestamp < after.timestamp
                        && before.usedPct - after.usedPct >= MidWindowQuotaResetDetector.threshold
                } else {
                    observed = false
                }
                let id = CodexEarlyWindowReset.stableID(
                    meter: old.meterId, accountID: old.accountID, oldStart: old.start, newStart: next.start
                )
                return CodexEarlyWindowReset(
                    id: id, meterId: old.meterId, accountID: old.accountID, periodStart: old.start,
                    scheduledEnd: oldEnd, newStart: next.start, newEnd: newEnd,
                    evidence: observed ? .observed : .possible,
                    beforeUsedPct: before?.usedPct, afterUsedPct: after?.usedPct,
                    beforeTimestamp: before?.timestamp, afterTimestamp: after?.timestamp
                )
            }
        }.sorted { $0.newStart < $1.newStart }
    }
}
