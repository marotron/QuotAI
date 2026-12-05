import SwiftUI
import QuotAICore

/// Full-width timing line under a usage/elapsed pair.
/// Matches Cards proto `.allowance-timing`: 10 pt, 12 pt line box, no per-side shrink.
struct QuotaWindowTimingRow: View {
    var leading: String
    var trailing: String
    /// When set (exhausted window with future reset), replaces muted trailing text.
    var timeoutChip: (countdown: String, stamp: String)? = nil

    private static let fontSize: CGFloat = 10
    private static let lineBox: CGFloat = 12

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            Text(leading)
                .font(.system(size: Self.fontSize))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            if let timeoutChip {
                QuotaTimeoutChip(countdown: timeoutChip.countdown, stamp: timeoutChip.stamp)
                    .layoutPriority(1)
            } else {
                Text(trailing)
                    .font(.system(size: Self.fontSize))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .multilineTextAlignment(.trailing)
                    .layoutPriority(1)
            }
        }
        .frame(maxWidth: .infinity, minHeight: Self.lineBox, maxHeight: Self.lineBox, alignment: .center)
        .accessibilityElement(children: .combine)
    }
}

enum QuotaWindowTimingCopy {
    static func leading(
        elapsedPercent: Double?,
        elapsedSeconds: TimeInterval?,
        durationSeconds: TimeInterval?,
        resetPending: Bool,
        hasTiming: Bool,
        zeroIdle: Bool,
        highlightTimeLeft: Bool = false,
        secondsRemaining: TimeInterval? = nil
    ) -> String {
        if zeroIdle {
            return "No active countdown observed"
        }
        if !hasTiming {
            return "Reset time unavailable"
        }
        if resetPending {
            let duration = durationSeconds.map(RemainingTime.formatDetailed(seconds:)) ?? "—"
            return "100% elapsed · \(duration)"
        }
        if highlightTimeLeft {
            let leftPct = elapsedPercent.map { "\(QuotaPercent.display(max(0, 100 - $0)))% left" } ?? "— left"
            let span: String
            if let secondsRemaining {
                span = RemainingTime.formatDetailed(seconds: max(0, secondsRemaining))
            } else if let durationSeconds, let elapsedPercent {
                let leftFrac = max(0, 1 - min(max(elapsedPercent / 100, 0), 1))
                span = RemainingTime.formatDetailed(seconds: durationSeconds * leftFrac)
            } else {
                span = "—"
            }
            return "\(leftPct) · \(span)"
        }
        let pct = elapsedPercent.map { "\(QuotaPercent.display($0))% elapsed" } ?? "— elapsed"
        let span: String
        if let elapsedSeconds {
            span = RemainingTime.formatDetailed(seconds: elapsedSeconds)
        } else if let durationSeconds, let elapsedPercent {
            span = RemainingTime.formatDetailed(seconds: durationSeconds * min(max(elapsedPercent / 100, 0), 1))
        } else {
            span = "—"
        }
        return "\(pct) · \(span)"
    }

    static func trailing(
        secondsRemaining: TimeInterval?,
        resetsAt: Date?,
        resetPending: Bool,
        hasTiming: Bool,
        zeroIdle: Bool,
        now: Date
    ) -> String {
        if zeroIdle || !hasTiming {
            return ""
        }
        if resetPending {
            return "Reset passed · awaiting refresh"
        }
        let countdown = secondsRemaining.map { "Resets in \(RemainingTime.formatDetailed(seconds: $0))" }
            ?? "Resets in —"
        guard let resetsAt else { return countdown }
        return "\(countdown) · \(resetStamp(resetsAt))"
    }

    /// Ink-on-yellow chip parts for an exhausted window still waiting on reset.
    static func timeoutChip(
        secondsRemaining: TimeInterval?,
        resetsAt: Date?
    ) -> (countdown: String, stamp: String)? {
        guard let resetsAt else { return nil }
        let countdown = secondsRemaining.map(RemainingTime.formatDetailed(seconds:)) ?? "—"
        return (countdown, resetClock(resetsAt))
    }

    /// Proto/spec form `23 Nov, 13:31` — date and time joined with a comma (never “at”).
    static func resetStamp(_ date: Date) -> String {
        let dayMonth = date.formatted(.dateTime.day().month(.abbreviated))
        let time = resetClock(date)
        return "\(dayMonth), \(time)"
    }

    /// Clock-only stamp for the exhausted timeout chip (`20:58`).
    static func resetClock(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute())
    }
}

/// Presents an earlier weekly reset while preserving the separate 5-hour reset.
struct CodexEarlierWeeklyTiming {
    let weeklyReset: Date
    let shortReset: Date
    let now: Date

    init?(window: CodexQuotaWindow, windows: [CodexQuotaWindow], now: Date) {
        guard let weeklyReset = CodexFiveHourWeeklyRatioWindows.earlierWeeklyReset(
            for: window.id, in: windows, at: now
        ), let shortReset = window.resetsAt else { return nil }
        self.weeklyReset = weeklyReset
        self.shortReset = shortReset
        self.now = now
    }

    private var countdown: String? {
        let seconds = weeklyReset.timeIntervalSince(now)
        guard seconds > 0 else { return nil }
        return seconds < RemainingTime.minute ? "<1m" : RemainingTime.formatDetailed(seconds: seconds)
    }

    var cardText: String {
        let weekly = countdown.map { "Weekly resets in \($0)" } ?? "Weekly reset due"
        return "\(weekly) · 5h resets \(shortReset.formatted(.dateTime.hour().minute()))"
    }

    var listText: String {
        countdown.map { "7d in \($0)" } ?? "7d reset due"
    }

    var menuBarText: String {
        guard let countdown else { return "W↻" }
        let compact = countdown == "<1m" ? countdown : RemainingTime.format(seconds: weeklyReset.timeIntervalSince(now))
        return "W\(compact)"
    }

    var help: String {
        let weekly = countdown == nil ? "Weekly reset due, awaiting refresh" : "Weekly resets first"
        return "\(weekly) · \(QuotaWindowTimingCopy.resetStamp(weeklyReset))\n5-hour resets \(QuotaWindowTimingCopy.resetStamp(shortReset))"
    }
}
