import Foundation

/// Below-chart discrepancy / mid-window-reset notices: only events tied to a live quota window.
public enum LiveQuotaPanelNotices {
    /// Latest Cursor discrepancy whose timestamp falls inside the live Cursor billing period.
    public static func latestDiscrepancy(
        events: [CursorDiscrepancyEvent],
        cursorPeriod: ClosedRange<Date>?
    ) -> CursorDiscrepancyEvent? {
        guard let cursorPeriod else { return nil }
        return events.last { cursorPeriod.contains($0.timestamp) }
    }

    /// Latest mid-window reset whose meter + `periodStart` match a live quota window.
    public static func latestMidWindowReset(
        events: [MidWindowQuotaResetEvent],
        livePeriods: [(meterId: PaceHistoryMeterId, periodStart: Date)]
    ) -> MidWindowQuotaResetEvent? {
        guard !livePeriods.isEmpty else { return nil }
        return events.last { event in
            livePeriods.contains { live in
                live.meterId == event.meterId
                    && abs(live.periodStart.timeIntervalSince(event.periodStart))
                        <= MidWindowQuotaResetDetector.periodTolerance(for: event.meterId)
            }
        }
    }
}
