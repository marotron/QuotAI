import Foundation

/// Why a closed 5h→7d sample could not compute an implied weekly percent.
public enum CodexFiveHourWeeklyRatioIncompleteReason: String, Codable, Sendable, Equatable {
    case weeklyResetMidPeriod
    case missingUsage
    case missingWeeklyBaseline
    case missingWeeklyEnd
    case noMeasurableWeeklyChange
    case peakZero
}

/// One permanently stored closed short-window period.
public struct CodexFiveHourWeeklyRatioRecord: Equatable, Codable, Sendable, Identifiable {
    public var id: UUID
    public var closedAt: Date
    public var accountID: String?
    public var peak5h: Double
    public var weeklyStart: Double?
    public var weeklyEnd: Double?
    public var weeklyDelta: Double?
    public var impliedWeeklyPctForFull5h: Double?
    public var shortResetsAt: Date?
    public var longResetsAt: Date?
    /// Short-window duration at close (seconds). Nil on older JSON → chart falls back to 5h.
    public var shortDurationSeconds: TimeInterval?
    public var sampleComplete: Bool
    public var incompleteReason: CodexFiveHourWeeklyRatioIncompleteReason?

    /// A zero delta in older records can mean the same reading was used twice.
    /// Even two equal readings cannot resolve a change below the meter precision.
    public var weeklyEstimate: Double? {
        guard sampleComplete, let delta = weeklyDelta, delta.isFinite, delta > 0,
              let estimate = impliedWeeklyPctForFull5h, estimate.isFinite, estimate >= 0.05
        else { return nil }
        return estimate
    }

    /// Mean of available `weeklyEstimate` values (e.g. current-week 5h→7d samples).
    public static func meanWeeklyShare(of records: [CodexFiveHourWeeklyRatioRecord]) -> Double? {
        let values = records.compactMap(\.weeklyEstimate)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    public init(
        id: UUID = UUID(),
        closedAt: Date,
        accountID: String?,
        peak5h: Double,
        weeklyStart: Double?,
        weeklyEnd: Double?,
        weeklyDelta: Double?,
        impliedWeeklyPctForFull5h: Double?,
        shortResetsAt: Date?,
        longResetsAt: Date?,
        shortDurationSeconds: TimeInterval? = nil,
        sampleComplete: Bool,
        incompleteReason: CodexFiveHourWeeklyRatioIncompleteReason?
    ) {
        self.id = id
        self.closedAt = closedAt
        self.accountID = accountID
        self.peak5h = peak5h
        self.weeklyStart = weeklyStart
        self.weeklyEnd = weeklyEnd
        self.weeklyDelta = weeklyDelta
        self.impliedWeeklyPctForFull5h = impliedWeeklyPctForFull5h
        self.shortResetsAt = shortResetsAt
        self.longResetsAt = longResetsAt
        self.shortDurationSeconds = shortDurationSeconds
        self.sampleComplete = sampleComplete
        self.incompleteReason = incompleteReason
    }
}

/// Maps a closed ≈5h slice onto the live Codex ≈7d elapsed-% axis for chart bands.
public enum CodexFiveHourWeeklyRatioChartSpan {
    public static let defaultShortDuration: TimeInterval = CodexFiveHourWeeklyRatioWindows.shortTarget

    /// Elapsed-% span on `[periodStart, periodEnd]`, or nil when unmappable / fully outside.
    public static func elapsedPercentSpan(
        record: CodexFiveHourWeeklyRatioRecord,
        periodStart: Date,
        periodEnd: Date
    ) -> (lo: Double, hi: Double)? {
        guard let shortEnd = record.shortResetsAt else { return nil }
        let shortDuration = record.shortDurationSeconds ?? defaultShortDuration
        guard shortDuration > 0, shortDuration.isFinite else { return nil }
        return elapsedPercentSpan(start: shortEnd.addingTimeInterval(-shortDuration), end: shortEnd,
                                  periodStart: periodStart, periodEnd: periodEnd)
    }

    public static func elapsedPercentSpan(
        start shortStart: Date, end shortEnd: Date, periodStart: Date, periodEnd: Date
    ) -> (lo: Double, hi: Double)? {
        let periodDuration = periodEnd.timeIntervalSince(periodStart)
        guard shortEnd > shortStart, periodDuration > 0 else { return nil }
        if shortEnd <= periodStart || shortStart >= periodEnd { return nil }
        guard let lo = CursorDiscrepancyElapsed.percent(
            at: shortStart,
            periodStart: periodStart,
            periodEnd: periodEnd
        ),
        let hi = CursorDiscrepancyElapsed.percent(
            at: shortEnd,
            periodStart: periodStart,
            periodEnd: periodEnd
        ) else { return nil }
        return (min(lo, hi), max(lo, hi))
    }
}

/// Picks the ≈5h and ≈7d windows by duration, never by primary/secondary slot.
public enum CodexFiveHourWeeklyRatioWindows {
    public static let shortTarget: TimeInterval = 5 * 3600
    public static let longTarget: TimeInterval = 7 * 86400
    /// Relative tolerance around each target duration.
    public static let durationTolerance: Double = 0.25

    public static func selectPair(
        from windows: [CodexQuotaWindow]
    ) -> (short: CodexQuotaWindow, long: CodexQuotaWindow)? {
        let timed = ordinaryTimedWindows(windows)
        guard let short = nearest(to: shortTarget, in: timed),
              let long = nearest(to: longTarget, in: timed.filter { $0.0.id != short.0.id }),
              short.1 < long.1
        else { return nil }
        return (short.0, long.0)
    }

    /// Only the ordinary Codex allowance can share a menu-bar dial.
    public static func menuBarSplitPair(
        from windows: [CodexQuotaWindow]
    ) -> (short: CodexQuotaWindow, long: CodexQuotaWindow)? {
        selectPair(from: windows)
    }

    /// The ordinary weekly boundary can come before the active short window's own reset.
    /// Keep returning it after it passes until a fresh weekly reading moves the boundary.
    public static func earlierWeeklyReset(
        for windowID: CodexQuotaWindow.ID, in windows: [CodexQuotaWindow], at now: Date
    ) -> Date? {
        guard let pair = selectPair(from: windows), pair.short.id == windowID,
              !isUnstartedShortWindow(pair.short, at: now),
              let shortEnd = pair.short.resetsAt, let shortDuration = pair.short.duration,
              let weeklyEnd = pair.long.resetsAt,
              shortEnd.timeIntervalSinceReferenceDate.isFinite, weeklyEnd.timeIntervalSinceReferenceDate.isFinite,
              shortEnd > now, weeklyEnd < shortEnd,
              weeklyEnd > shortEnd.addingTimeInterval(-shortDuration)
        else { return nil }
        return weeklyEnd
    }

    /// Find the ordinary weekly window even when the provider omits the short one.
    public static func weeklyWindow(from windows: [CodexQuotaWindow]) -> CodexQuotaWindow? {
        nearest(to: longTarget, in: ordinaryTimedWindows(windows))?.0
    }

    public static func isOrdinaryWindowID(_ id: String) -> Bool {
        id == "codex.primary" || id == "codex.secondary"
    }

    private static func ordinaryTimedWindows(_ windows: [CodexQuotaWindow]) -> [(CodexQuotaWindow, TimeInterval)] {
        windows.compactMap { window in
            guard isOrdinaryWindowID(window.id), let duration = window.duration,
                  duration > 0, duration.isFinite else { return nil }
            return (window, duration)
        }
    }

    public enum MenuBarSplitLayout: Equatable, Sendable {
        case split(showShort: Bool)
        case fullWeekly
    }

    public static func menuBarSplitLayout(
        short: CodexQuotaWindow, hideUnstartedShort: Bool, expandIdle: Bool, at now: Date = Date()
    ) -> MenuBarSplitLayout {
        // `at` = successful read stamp (same rule as displayWindows / isUnstartedShortWindow).
        guard isUnstartedShortWindow(short, at: now) else { return .split(showShort: true) }
        return expandIdle ? .fullWeekly : .split(showShort: !hideUnstartedShort)
    }

    /// True when duration matches the ordinary ≈5-hour Codex window (slot-independent).
    public static func isApproximateShortWindow(_ window: CodexQuotaWindow) -> Bool {
        guard let duration = window.duration, duration > 0, duration.isFinite else { return false }
        return abs(duration - shortTarget) / shortTarget <= durationTolerance
    }

    /// Idle floating polls keep remaining ≈ full duration; first use anchors a shorter countdown.
    /// Slack absorbs a few seconds of response/eval latency without treating idle as started.
    public static let shortStartedRemainingSlack: TimeInterval = 60

    /// Codex does not start the ≈5h window until first use; idle polls often report 0% (or missing)
    /// used with a floating full-length countdown. Treat as started once used % > 0 **or** remaining
    /// at the successful quota **read** is materially under the window length (e.g. 4h 55m left).
    ///
    /// Pass the read stamp as `at` (last successful fetch / observation time). Do **not** pass live
    /// wall-clock `Date()` for display or scheduling: local countdown alone must not unhide an idle
    /// floating `resetsAt` that was still ≈ full length when the quota was read.
    public static func isUnstartedShortWindow(_ window: CodexQuotaWindow, at now: Date = Date()) -> Bool {
        guard isApproximateShortWindow(window) else { return false }
        if let used = window.usedPercent, used.isFinite, used > 0 { return false }
        guard let duration = window.duration, let end = window.resetsAt,
              duration > 0, duration.isFinite,
              end.timeIntervalSinceReferenceDate.isFinite
        else { return true }
        let remaining = end.timeIntervalSince(now)
        return remaining + shortStartedRemainingSlack >= duration
    }

    /// Menu-bar / dropdown display set. Refresh rules and billing math keep the raw list.
    /// `at` must be the successful Codex read stamp (see `isUnstartedShortWindow`).
    public static func displayWindows(
        _ windows: [CodexQuotaWindow],
        hideUnstartedShort: Bool,
        at now: Date = Date()
    ) -> [CodexQuotaWindow] {
        guard hideUnstartedShort else { return windows }
        return windows.filter { !isUnstartedShortWindow($0, at: now) }
    }

    private static func nearest(
        to target: TimeInterval,
        in candidates: [(CodexQuotaWindow, TimeInterval)]
    ) -> (CodexQuotaWindow, TimeInterval)? {
        guard let best = candidates.min(by: { abs($0.1 - target) < abs($1.1 - target) }) else {
            return nil
        }
        guard abs(best.1 - target) / target <= durationTolerance else { return nil }
        return best
    }
}

enum CodexRatioWeeklyBaseline {
    // The longest supported polling interval is one hour. Allow five minutes
    // of scheduling slack before treating the preceding sample as too old.
    static let maximumAge: TimeInterval = 65 * 60

    /// Prefer the latest same-cycle weekly reading in the 65 minutes before `shortStart`.
    /// If none, use the earliest same-cycle reading in the 65 minutes after (floor when the week opens with the short window).
    static func usedPercent(
        before shortStart: Date, meterID: PaceHistoryMeterId,
        weeklyStart: Date, in samples: [PaceHistorySample]
    ) -> Double? {
        let sameCycle = samples.filter {
            $0.meterId == meterID && CodexWindowObservationClassifier.anchorsMatch($0.periodStart, weeklyStart)
                && $0.timestamp >= weeklyStart
                && (0...100).contains($0.usedPct)
        }
        if let prior = sameCycle.filter({
            $0.timestamp < shortStart
                && shortStart.timeIntervalSince($0.timestamp) <= maximumAge
        }).max(by: { $0.timestamp < $1.timestamp }) {
            return prior.usedPct
        }
        return sameCycle.filter({
            $0.timestamp >= shortStart
                && $0.timestamp.timeIntervalSince(shortStart) <= maximumAge
        }).min(by: { $0.timestamp < $1.timestamp })?.usedPct
    }
}

/// In-memory observer: opens after the short window starts (used % > 0 or shortened countdown;
/// Codex starts the 5h window on first use), closes when that window's `resetsAt` changes.
/// Idle floating full-length `resetsAt` values are ignored.
public final class CodexFiveHourWeeklyRatioTracker: @unchecked Sendable {
    private struct OpenPeriod {
        var accountID: String?
        var shortResetsAt: Date
        var shortDurationSeconds: TimeInterval?
        var longResetsAt: Date?
        var peak5h: Double
        var weeklyStart: Double?
        var weeklyEnd: Double?
        var lastWeeklyReadingAt: Date?
        var weeklyResetChanged: Bool
        var missingUsage: Bool
    }

    private let lock = NSLock()
    private var open: OpenPeriod?

    public init() {}

    /// Returns a closed record when an opened short window rolls; otherwise updates or stays idle.
    @discardableResult
    public func observe(
        windows: [CodexQuotaWindow],
        accountID: String?,
        at stamp: Date,
        weeklyHistory: [PaceHistorySample] = []
    ) -> CodexFiveHourWeeklyRatioRecord? {
        lock.lock()
        defer { lock.unlock() }

        guard let pair = CodexFiveHourWeeklyRatioWindows.selectPair(from: windows),
              let shortReset = pair.short.resetsAt
        else { return nil }

        if let current = open, current.accountID != accountID {
            open = nil
        }

        if let current = open,
           !CodexWindowObservationClassifier.anchorsMatch(current.shortResetsAt, shortReset) {
            if stamp < current.shortResetsAt {
                // An idle response cannot close an active window early.
                guard !CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(pair.short, at: stamp) else { return nil }
                // An active schedule correction supersedes the previous anchor.
                open = Self.startIfActive(pair: pair, accountID: accountID, at: stamp, weeklyHistory: weeklyHistory)
                return nil
            }
            let record = Self.close(current, nextWeekly: pair.long, at: stamp)
            open = Self.startIfActive(pair: pair, accountID: accountID, at: stamp, weeklyHistory: weeklyHistory)
            return record
        }

        if open == nil {
            open = Self.startIfActive(pair: pair, accountID: accountID, at: stamp, weeklyHistory: weeklyHistory)
            return nil
        }

        if !CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(pair.short, at: stamp) {
            applyObservation(pair: pair, at: stamp)
        }
        return nil
    }

    /// Drop the in-memory open period without writing a record (e.g. tracking turned off).
    public func abandonOpenPeriod() {
        lock.lock()
        defer { lock.unlock() }
        open = nil
    }

    private func applyObservation(pair: (short: CodexQuotaWindow, long: CodexQuotaWindow), at stamp: Date) {
        guard var current = open else { return }
        if let duration = pair.short.duration, duration > 0, duration.isFinite {
            current.shortDurationSeconds = duration
        }
        if let used = pair.short.usedPercent, used.isFinite {
            current.peak5h = max(current.peak5h, used)
        } else {
            current.missingUsage = true
        }
        if let weekly = pair.long.usedPercent, weekly.isFinite {
            if stamp <= current.shortResetsAt {
                current.weeklyEnd = weekly
                current.lastWeeklyReadingAt = stamp
            }
        } else {
            current.missingUsage = true
        }
        if let longReset = pair.long.resetsAt {
            if let started = current.longResetsAt, !CodexWindowObservationClassifier.anchorsMatch(started, longReset) {
                current.weeklyResetChanged = true
            } else if current.longResetsAt == nil {
                current.longResetsAt = longReset
            }
        }
        open = current
    }

    /// Codex does not start the ≈5h window until first usage; unused polls often show a drifting `resetsAt`.
    private static func startIfActive(
        pair: (short: CodexQuotaWindow, long: CodexQuotaWindow),
        accountID: String?,
        at stamp: Date,
        weeklyHistory: [PaceHistorySample]
    ) -> OpenPeriod? {
        guard let shortReset = pair.short.resetsAt, shortReset >= stamp,
              !CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(pair.short, at: stamp)
        else { return nil }
        let shortUsed: Double
        let missingUsageFromShort: Bool
        if let used = pair.short.usedPercent, used.isFinite {
            shortUsed = max(0, used)
            missingUsageFromShort = false
        } else {
            shortUsed = 0
            missingUsageFromShort = true
        }
        var missing = missingUsageFromShort
        let weekly: Double?
        if let used = pair.long.usedPercent, used.isFinite {
            weekly = used
        } else {
            weekly = nil
            missing = true
        }
        let shortDuration: TimeInterval?
        if let duration = pair.short.duration, duration > 0, duration.isFinite {
            shortDuration = duration
        } else {
            shortDuration = nil
        }
        let baseline: Double?
        if let shortDuration, let longDuration = pair.long.duration, let longReset = pair.long.resetsAt,
           shortReset <= longReset {
            baseline = CodexRatioWeeklyBaseline.usedPercent(
                before: shortReset.addingTimeInterval(-shortDuration),
                meterID: .codex(pair.long.id),
                weeklyStart: longReset.addingTimeInterval(-longDuration),
                in: weeklyHistory
            )
        } else {
            baseline = nil
        }
        let startsInPriorWeek: Bool
        if let shortDuration, let longDuration = pair.long.duration, let longReset = pair.long.resetsAt {
            let longStart = longReset.addingTimeInterval(-longDuration)
            startsInPriorWeek = longStart > shortReset.addingTimeInterval(-shortDuration)
                && longStart < shortReset
        } else {
            startsInPriorWeek = false
        }
        return OpenPeriod(
            accountID: accountID,
            shortResetsAt: shortReset,
            shortDurationSeconds: shortDuration,
            longResetsAt: pair.long.resetsAt,
            peak5h: shortUsed,
            weeklyStart: baseline,
            weeklyEnd: weekly,
            lastWeeklyReadingAt: weekly.map { _ in stamp },
            weeklyResetChanged: startsInPriorWeek,
            missingUsage: missing
        )
    }

    private static func close(
        _ open: OpenPeriod, nextWeekly: CodexQuotaWindow, at stamp: Date
    ) -> CodexFiveHourWeeklyRatioRecord {
        let weeklyStart = open.weeklyStart
        let weeklyEnd = open.weeklyEnd
        let weeklyDelta: Double?
        if let weeklyStart, let weeklyEnd {
            weeklyDelta = weeklyEnd - weeklyStart
        } else {
            weeklyDelta = nil
        }

        let reason: CodexFiveHourWeeklyRatioIncompleteReason?
        let implied: Double?
        let crossesWeeklyReset = open.longResetsAt.map {
            $0 < open.shortResetsAt && $0 > open.shortResetsAt.addingTimeInterval(
                -(open.shortDurationSeconds ?? CodexFiveHourWeeklyRatioWindows.shortTarget)
            )
        } ?? false
        let endObserved = open.lastWeeklyReadingAt.map {
            (0...CodexRatioWeeklyBaseline.maximumAge).contains(open.shortResetsAt.timeIntervalSince($0))
        } ?? false
        // An unchanged same-cycle reading after expiry can corroborate the last in-window amount.
        let endCorroborated = open.longResetsAt.map { longReset in
            stamp >= open.shortResetsAt && stamp < longReset
                && CodexWindowObservationClassifier.anchorsMatch(nextWeekly.resetsAt, longReset)
                && nextWeekly.usedPercent == weeklyEnd
        } ?? false
        if open.weeklyResetChanged || crossesWeeklyReset {
            reason = .weeklyResetMidPeriod
            implied = nil
        } else if open.missingUsage || weeklyEnd == nil {
            reason = .missingUsage
            implied = nil
        } else if weeklyStart == nil {
            reason = .missingWeeklyBaseline
            implied = nil
        } else if open.peak5h <= 0 {
            reason = .peakZero
            implied = nil
        } else if !endObserved && !endCorroborated {
            reason = .missingWeeklyEnd
            implied = nil
        } else if let weeklyDelta, weeklyDelta > 0 {
            reason = nil
            implied = weeklyDelta / (open.peak5h / 100)
        } else {
            reason = .noMeasurableWeeklyChange
            implied = nil
        }

        return CodexFiveHourWeeklyRatioRecord(
            closedAt: stamp,
            accountID: open.accountID,
            peak5h: open.peak5h,
            weeklyStart: weeklyStart,
            weeklyEnd: weeklyEnd,
            weeklyDelta: reason == nil ? weeklyDelta : nil,
            impliedWeeklyPctForFull5h: implied,
            shortResetsAt: open.shortResetsAt,
            longResetsAt: open.longResetsAt,
            shortDurationSeconds: open.shortDurationSeconds,
            sampleComplete: reason == nil,
            incompleteReason: reason
        )
    }
}

/// JSON history of closed 5h→7d ratio records. Keeps genuine samples and can
/// repair understated baselines while the matching weekly evidence is available.
public final class CodexFiveHourWeeklyRatioStore: @unchecked Sendable {
    public static let defaultFileName = "codex-5h-weekly-ratio.json"

    public static var defaultFileURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return support
            .appendingPathComponent("dev.marotron.QuotAI", isDirectory: true)
            .appendingPathComponent(defaultFileName)
    }

    private let fileURL: URL
    private let lock = NSLock()
    private var stored: [CodexFiveHourWeeklyRatioRecord]

    public init(fileURL: URL = CodexFiveHourWeeklyRatioStore.defaultFileURL) {
        self.fileURL = fileURL
        self.stored = Self.load(from: fileURL)
    }

    public var records: [CodexFiveHourWeeklyRatioRecord] {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }

    public func append(_ record: CodexFiveHourWeeklyRatioRecord) throws {
        lock.lock()
        defer { lock.unlock() }
        stored.append(record)
        try Self.save(stored, to: fileURL)
    }

    public func trim(before cutoff: Date, accountID: String?) throws {
        lock.lock()
        defer { lock.unlock() }
        let kept = stored.filter { record in
            guard record.accountID == accountID || record.accountID == nil else { return true }
            return (record.shortResetsAt ?? record.closedAt) > cutoff
        }
        try Self.save(kept, to: fileURL)
        stored = kept
    }

    /// Recover a baseline only for a confirmed short window in the same account
    /// and retained week, with an in-window sample corroborating the saved end.
    @discardableResult
    public func repairWeeklyBaselines(
        accountID: String, weeklyWindow: CodexQuotaWindow,
        weeklyHistory: [PaceHistorySample], observations: [CodexWindowObservationRecord]
    ) throws -> Int {
        guard let weeklyDuration = weeklyWindow.duration,
              weeklyDuration > 0, weeklyDuration.isFinite,
              let weekStart = weeklyHistory.first?.periodStart
        else { return 0 }

        lock.lock()
        defer { lock.unlock() }
        let weekEnd = weekStart.addingTimeInterval(weeklyDuration)
        let meterID = PaceHistoryMeterId.codex(weeklyWindow.id)
        var revised = stored
        var count = 0
        for index in revised.indices {
            let record = revised[index]
            guard record.accountID == accountID,
                  record.peak5h > 0, record.peak5h.isFinite,
                  CodexWindowObservationClassifier.anchorsMatch(record.longResetsAt, weekEnd),
                  let end = record.shortResetsAt, end <= weekEnd,
                  let weeklyEnd = record.weeklyEnd,
                  observations.contains(where: {
                      $0.accountID == accountID && $0.coverage == .dated
                          && CodexFiveHourWeeklyRatioWindows.isOrdinaryWindowID($0.windowID)
                          && $0.windowID != weeklyWindow.id
                          && CodexWindowObservationClassifier.anchorsMatch($0.resetsAt, end)
                  })
            else { continue }
            let duration = record.shortDurationSeconds ?? CodexFiveHourWeeklyRatioWindows.shortTarget
            guard duration > 0, duration.isFinite else { continue }
            let start = end.addingTimeInterval(-duration)
            guard let baseline = CodexRatioWeeklyBaseline.usedPercent(
                before: start, meterID: meterID, weeklyStart: weekStart, in: weeklyHistory
            ), baseline <= weeklyEnd
            else { continue }

            if record.incompleteReason == .missingWeeklyBaseline, record.weeklyStart == nil {
                let delta = weeklyEnd - baseline
                guard delta > 0 else { continue }
                revised[index].weeklyStart = baseline
                revised[index].weeklyDelta = delta
                revised[index].impliedWeeklyPctForFull5h = delta / (record.peak5h / 100)
                revised[index].sampleComplete = true
                revised[index].incompleteReason = nil
                count += 1
                continue
            }

            guard record.sampleComplete, let oldStart = record.weeklyStart, baseline < oldStart,
                  weeklyHistory.contains(where: {
                      $0.meterId == meterID && CodexWindowObservationClassifier.anchorsMatch($0.periodStart, weekStart)
                          && $0.timestamp >= start && $0.timestamp <= end && $0.usedPct == weeklyEnd
                  })
            else { continue }
            let delta = weeklyEnd - baseline
            revised[index].weeklyStart = baseline
            revised[index].weeklyDelta = delta
            revised[index].impliedWeeklyPctForFull5h = delta / (record.peak5h / 100)
            count += 1
        }
        guard count > 0 else { return 0 }
        try Self.save(revised, to: fileURL)
        stored = revised
        return count
    }

    /// Removes idle false-close artifacts (`peakZero` or peak ≤ 0). Keeps other incompletes.
    @discardableResult
    public func purgePeakZeroArtifacts() throws -> Int {
        lock.lock()
        defer { lock.unlock() }
        let kept = stored.filter { !Self.isPeakZeroArtifact($0) }
        let removed = stored.count - kept.count
        guard removed > 0 else { return 0 }
        stored = kept
        try Self.save(stored, to: fileURL)
        return removed
    }

    public static func isPeakZeroArtifact(_ record: CodexFiveHourWeeklyRatioRecord) -> Bool {
        record.incompleteReason == .peakZero || record.peak5h <= 0
    }

    private struct DiskPayload: Codable {
        var records: [CodexFiveHourWeeklyRatioRecord]
    }

    private static func load(from url: URL) -> [CodexFiveHourWeeklyRatioRecord] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        guard let payload = try? JSONDecoder().decode(DiskPayload.self, from: data) else { return [] }
        return payload.records
    }

    private static func save(_ records: [CodexFiveHourWeeklyRatioRecord], to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(DiskPayload(records: records))
        try data.write(to: url, options: .atomic)
    }
}
