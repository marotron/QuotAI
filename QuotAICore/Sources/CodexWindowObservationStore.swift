import Foundation

/// An observed ordinary 5-hour window that intersects the displayed weekly period.
public struct CodexWeeklyShortWindow: Identifiable, Equatable, Sendable {
    public var id: Date { end }
    public let start: Date
    public let end: Date
    public let usedPercent: Double
    public let accountID: String?

    public static func overlapping(
        weeklyStart: Date, weeklyEnd: Date, records: [CodexWindowObservationRecord], live: CodexQuotaWindow?,
        liveAccountID: String? = nil
    ) -> [Self] {
        guard weeklyEnd > weeklyStart else { return [] }
        return history(records: records, live: live, liveAccountID: liveAccountID).filter {
            $0.start < weeklyEnd && $0.end > weeklyStart
        }
    }

    public static func history(
        records: [CodexWindowObservationRecord], live: CodexQuotaWindow?, liveAccountID: String? = nil
    ) -> [Self] {
        var windows: [Self] = []
        var anchors: [Int: [Int]] = [:]

        func append(id: String, duration: TimeInterval?, end: Date?, used: Double?, accountID: String?) {
            guard CodexFiveHourWeeklyRatioWindows.isOrdinaryWindowID(id),
                  let duration, duration.isFinite,
                  abs(duration - CodexFiveHourWeeklyRatioWindows.shortTarget) / CodexFiveHourWeeklyRatioWindows.shortTarget
                    <= CodexFiveHourWeeklyRatioWindows.durationTolerance,
                  let end, let bucket = CodexWindowObservationClassifier.anchorBucket(end),
                  let used, used.isFinite, used > 0 else { return }
            let start = end.addingTimeInterval(-duration)
            let nearby = (bucket - 1...bucket + 1).flatMap { anchors[$0] ?? [] }
            if let prior = nearby.first(where: {
                let priorAccount = windows[$0].accountID
                return (priorAccount == accountID || priorAccount == nil || accountID == nil)
                    && CodexWindowObservationClassifier.anchorsMatch(windows[$0].end, end)
            }) {
                let existing = windows[prior]
                if let previousBucket = CodexWindowObservationClassifier.anchorBucket(existing.end),
                   previousBucket != bucket {
                    anchors[previousBucket]?.removeAll { $0 == prior }
                    anchors[bucket, default: []].append(prior)
                }
                windows[prior] = Self(start: start, end: end,
                    usedPercent: max(existing.usedPercent, used), accountID: accountID ?? existing.accountID)
            } else {
                anchors[bucket, default: []].append(windows.count)
                windows.append(Self(start: start, end: end, usedPercent: used, accountID: accountID))
            }
        }

        for record in records.sorted(by: { $0.observedAt < $1.observedAt }) where record.coverage == .dated {
            append(id: record.windowID, duration: record.durationSeconds, end: record.resetsAt,
                   used: record.usedPercent, accountID: record.accountID)
        }
        if let live {
            append(id: live.id, duration: live.duration, end: live.resetsAt, used: live.usedPercent, accountID: liveAccountID)
        }
        return windows.sorted { $0.start < $1.start }
    }
}

/// A reported ordinary Codex weekly cycle. Uses the provider's duration and reset.
public struct CodexWeeklyHistoryPeriod: Equatable, Sendable {
    public let windowID: String
    public let interval: DateInterval
    public var start: Date { interval.start }
    public var end: Date { interval.end }

    public init?(windowID: String, duration: TimeInterval?, resetsAt: Date?) {
        guard CodexFiveHourWeeklyRatioWindows.isOrdinaryWindowID(windowID),
              let duration, let resetsAt, resetsAt.timeIntervalSinceReferenceDate.isFinite,
              abs(duration - CodexFiveHourWeeklyRatioWindows.longTarget)
                <= CodexFiveHourWeeklyRatioWindows.longTarget * CodexFiveHourWeeklyRatioWindows.durationTolerance
        else { return nil }
        self.windowID = windowID
        interval = DateInterval(start: resetsAt.addingTimeInterval(-duration), end: resetsAt)
    }

    public static func history(records: [CodexWindowObservationRecord], live: CodexQuotaWindow?) -> [Self] {
        var weeks = records.compactMap { record -> Self? in
            guard record.coverage == .dated else { return nil }
            return Self(windowID: record.windowID, duration: record.durationSeconds, resetsAt: record.resetsAt)
        }
        if let live, let current = Self(windowID: live.id, duration: live.duration, resetsAt: live.resetsAt) {
            weeks.removeAll { CodexWindowObservationClassifier.anchorsMatch($0.end, current.end) }
            weeks.append(current)
        }
        return weeks.sorted { $0.start < $1.start }
    }

    public func previous(in weeks: [Self]) -> Self? {
        weeks.last { $0.start < start && CodexWindowObservationClassifier.anchorsMatch($0.end, start) }
    }
}

/// Two time portions of one short window. Usage is independently observed in each cycle.
public struct CodexWeeklyWindowSplit: Equatable, Sendable {
    public struct Portion: Equatable, Sendable {
        public let interval: DateInterval
        public let week: CodexWeeklyHistoryPeriod?

        /// Report only a positive, measured movement. The new cycle's used quota is directly
        /// observed in that cycle. A short-window duration never substitutes for quota evidence.
        public func weeklyChange(
            in samples: [PaceHistorySample], asOf now: Date, startsAtReset: Bool
        ) -> Double? {
            guard let week else { return nil }
            let through = min(now, interval.end)
            let readings = samples.filter {
                $0.meterId == .codex(week.windowID)
                    && CodexWindowObservationClassifier.anchorsMatch($0.periodStart, week.start)
                    && $0.timestamp >= week.start && $0.timestamp < week.end
                    && (0...100).contains($0.usedPct)
            }
            guard let latest = readings.filter({
                $0.timestamp >= interval.start && $0.timestamp <= through
                    && through.timeIntervalSince($0.timestamp) <= CodexRatioWeeklyBaseline.maximumAge
            }).max(by: { $0.timestamp < $1.timestamp }) else { return nil }
            if startsAtReset { return latest.usedPct > 0 ? latest.usedPct : nil }
            guard let baseline = CodexRatioWeeklyBaseline.usedPercent(
                before: interval.start, meterID: .codex(week.windowID), weeklyStart: week.start, in: readings
            ), latest.usedPct > baseline else { return nil }
            return latest.usedPct - baseline
        }
    }

    public let before: Portion
    public let after: Portion

    public static func resolve(short: DateInterval, weeks: [CodexWeeklyHistoryPeriod]) -> Self? {
        // Prefer the previous cycle's reported reset when the next cycle starts within polling jitter.
        let ending = weeks.last { short.start < $0.end && $0.end < short.end && $0.start <= short.start }
        let starting = weeks.first { short.start < $0.start && $0.start < short.end && short.end <= $0.end }
        guard let reset = ending?.end ?? starting?.start else { return nil }
        let next = starting.flatMap {
            CodexWindowObservationClassifier.anchorsMatch($0.start, reset) ? $0 : nil
        }
        return Self(
            before: Portion(interval: DateInterval(start: short.start, end: reset), week: ending),
            after: Portion(interval: DateInterval(start: reset, end: short.end), week: next)
        )
    }
}

/// One row in the combined Codex history. A closed ratio can enrich an observed window.
public struct CodexAdvancedWindow: Identifiable {
    public enum ID: Hashable {
        case observed(Date)
        case ratio(UUID)
    }

    public let observed: CodexWeeklyShortWindow?
    public let ratio: CodexFiveHourWeeklyRatioRecord?

    public let id: ID

    private let date: Date

    private init(observed: CodexWeeklyShortWindow, ratio: CodexFiveHourWeeklyRatioRecord?) {
        self.id = .observed(observed.end)
        self.observed = observed
        self.ratio = ratio
        self.date = observed.end
    }

    private init(ratio: CodexFiveHourWeeklyRatioRecord) {
        self.id = .ratio(ratio.id)
        self.observed = nil
        self.ratio = ratio
        self.date = ratio.shortResetsAt ?? ratio.closedAt
    }

    public var interval: DateInterval? {
        if let observed { return DateInterval(start: observed.start, end: observed.end) }
        guard let ratio, let end = ratio.shortResetsAt else { return nil }
        let duration = ratio.shortDurationSeconds ?? CodexFiveHourWeeklyRatioWindows.shortTarget
        guard duration.isFinite, duration > 0 else { return nil }
        return DateInterval(start: end.addingTimeInterval(-duration), end: end)
    }

    public static func rows(
        windows: [CodexWeeklyShortWindow],
        ratios: [CodexFiveHourWeeklyRatioRecord]
    ) -> [Self] {
        let withAnchors = ratios.compactMap { ratio -> (Int, CodexFiveHourWeeklyRatioRecord)? in
            guard let end = ratio.shortResetsAt,
                  let bucket = CodexWindowObservationClassifier.anchorBucket(end) else { return nil }
            return (bucket, ratio)
        }
        let buckets = Dictionary(grouping: withAnchors, by: { $0.0 })
        var used = Set<UUID>()

        func matches(accountID: String?, end: Date) -> [CodexFiveHourWeeklyRatioRecord] {
            guard let bucket = CodexWindowObservationClassifier.anchorBucket(end) else { return [] }
            return (bucket - 1...bucket + 1).flatMap { buckets[$0] ?? [] }.map(\.1).filter {
                !used.contains($0.id) && $0.accountID == accountID
                    && CodexWindowObservationClassifier.anchorsMatch($0.shortResetsAt, end)
            }
        }

        func preferred(_ matches: [CodexFiveHourWeeklyRatioRecord], near end: Date) -> CodexFiveHourWeeklyRatioRecord? {
            matches.min { a, b in
                let validA = a.closedAt >= end || CodexWindowObservationClassifier.anchorsMatch(a.closedAt, end)
                let validB = b.closedAt >= end || CodexWindowObservationClassifier.anchorsMatch(b.closedAt, end)
                if validA != validB { return validA }
                if (a.weeklyEstimate != nil) != (b.weeklyEstimate != nil) { return a.weeklyEstimate != nil }
                if a.peak5h != b.peak5h { return a.peak5h > b.peak5h }
                let distanceA = abs(a.shortResetsAt?.timeIntervalSince(end) ?? 0)
                let distanceB = abs(b.shortResetsAt?.timeIntervalSince(end) ?? 0)
                return distanceA == distanceB ? a.closedAt > b.closedAt : distanceA < distanceB
            }.flatMap { record in
                guard record.closedAt >= end || CodexWindowObservationClassifier.anchorsMatch(record.closedAt, end)
                else { return nil }
                return record
            }
        }

        var rows = windows.map { window in
            let nearby = matches(accountID: window.accountID, end: window.end)
            used.formUnion(nearby.map(\.id))
            return Self(observed: window, ratio: preferred(nearby, near: window.end))
        }
        let byEnd = ratios.sorted { ($0.shortResetsAt ?? $0.closedAt) < ($1.shortResetsAt ?? $1.closedAt) }
        for ratio in byEnd where !used.contains(ratio.id) {
            guard let end = ratio.shortResetsAt else {
                rows.append(Self(ratio: ratio))
                continue
            }
            let nearby = matches(accountID: ratio.accountID, end: end)
            used.formUnion(nearby.map(\.id))
            if let record = preferred(nearby, near: end) { rows.append(Self(ratio: record)) }
        }
        return rows.sorted { $0.date < $1.date }
    }

    /// Live pace keeps only windows that intersect the current Codex weekly period.
    public static func intersecting(weekStart: Date, weekEnd: Date, rows: [Self]) -> [Self] {
        guard weekEnd > weekStart else { return [] }
        return rows.filter { row in
            guard let interval = row.interval else { return false }
            return interval.start < weekEnd && interval.end > weekStart
        }
    }
}

/// How a successful Codex read relates to the prior observation for that window.
public enum CodexWindowTransition: String, Codable, Equatable, Sendable {
    /// Same reset anchor → update the open record in place.
    case stableUpdate
    /// New anchor after the previous scheduled end → observed rollover.
    case observedRollover
    /// Anchor moved before the previous scheduled end → schedule change.
    case scheduleChange
    /// No defensible active period (idle / missing timing).
    case idleOrUnknown
}

/// Whether an observation can enter dated billing aggregation.
public enum CodexObservationCoverage: String, Codable, Equatable, Sendable {
    case dated
    case undated
    case incomplete
    case rejectedAmbiguous
}

/// Account-scoped summary of one observed Codex allowance window.
public struct CodexWindowObservationRecord: Identifiable, Equatable, Codable, Sendable {
    public var id: UUID
    public var accountID: String?
    public var windowID: String
    public var bucketName: String
    public var durationSeconds: TimeInterval?
    public var resetsAt: Date?
    public var usedPercent: Double?
    public var observedAt: Date
    public var transition: CodexWindowTransition
    public var coverage: CodexObservationCoverage

    public init(
        id: UUID = UUID(),
        accountID: String?,
        windowID: String,
        bucketName: String,
        durationSeconds: TimeInterval?,
        resetsAt: Date?,
        usedPercent: Double?,
        observedAt: Date,
        transition: CodexWindowTransition,
        coverage: CodexObservationCoverage
    ) {
        self.id = id
        self.accountID = accountID
        self.windowID = windowID
        self.bucketName = bucketName
        self.durationSeconds = durationSeconds
        self.resetsAt = resetsAt
        self.usedPercent = usedPercent
        self.observedAt = observedAt
        self.transition = transition
        self.coverage = coverage
    }
}

/// Pure classification for successive observations of the same window identity.
public enum CodexWindowObservationClassifier {
    /// Sub-minute `resetsAt` / duration noise treated as the same open window.
    public static let anchorJitter: TimeInterval = 60

    public static func anchorsMatch(_ a: Date?, _ b: Date?, tolerance: TimeInterval = anchorJitter) -> Bool {
        guard let a, let b else { return a == nil && b == nil }
        return abs(a.timeIntervalSince(b)) <= tolerance
    }

    static func anchorBucket(_ date: Date) -> Int? {
        let bucket = floor(date.timeIntervalSinceReferenceDate / anchorJitter)
        return Int(exactly: bucket)
    }

    public static func transition(
        previousResetsAt: Date?,
        previousDuration: TimeInterval?,
        nextResetsAt: Date?,
        nextDuration: TimeInterval?,
        observedAt: Date
    ) -> CodexWindowTransition {
        guard let nextResetsAt, let nextDuration, nextDuration > 0, nextDuration.isFinite else {
            return .idleOrUnknown
        }
        guard let previousResetsAt else {
            return .stableUpdate
        }
        if previousResetsAt == nextResetsAt {
            return .stableUpdate
        }
        // Sub-minute anchor jitter (serialization / clock) → treat as same window.
        let durationSkew = abs(nextDuration - (previousDuration ?? 0))
        if anchorsMatch(previousResetsAt, nextResetsAt), durationSkew <= anchorJitter {
            return .stableUpdate
        }
        // New anchor after the previous schedule ended → rollover.
        if nextResetsAt > previousResetsAt, observedAt >= previousResetsAt {
            return .observedRollover
        }
        // Anchor moved while the previous window should still have been open.
        if nextResetsAt != previousResetsAt, observedAt < previousResetsAt {
            return .scheduleChange
        }
        return .observedRollover
    }

    public static func coverage(
        durationSeconds: TimeInterval?,
        resetsAt: Date?,
        usedPercent: Double?,
        windowID: String
    ) -> CodexObservationCoverage {
        // Ordinary billing math only trusts unambiguous ordinary-bucket windows.
        if !windowID.hasPrefix("codex.") {
            return .rejectedAmbiguous
        }
        guard let durationSeconds, durationSeconds > 0, durationSeconds.isFinite else {
            return usedPercent == nil ? .incomplete : .undated
        }
        guard resetsAt != nil else {
            return usedPercent == nil ? .incomplete : .undated
        }
        if usedPercent == nil { return .incomplete }
        return .dated
    }
}

/// Subscription billing boundaries from a user-entered plan auto-renewal date.
/// No authorized Codex API source yet — without a stored renewal date this is unavailable.
public enum CodexBillingCycleDates: Equatable, Sendable {
    case unavailable
    case known(start: Date, end: Date)

    /// UserDefaults key for the optional ChatGPT/Codex plan auto-renewal date
    /// (`timeIntervalSince1970`; `≤ 0` means unset).
    public static let renewalDateDefaultsKey = "codexPlanRenewalDate"

    public var isAvailable: Bool {
        if case .known = self { return true }
        return false
    }

    /// Resolves the monthly cycle containing `now` from a plan auto-renewal anniversary.
    /// Uses start-of-day local (or supplied) calendar boundaries; rolls forward after the
    /// renewal day and pulls back when the entered date is months ahead.
    public static func resolve(
        renewalDate: Date?,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> CodexBillingCycleDates {
        guard let renewalDate else { return .unavailable }
        var end = calendar.startOfDay(for: renewalDate)
        var guardCount = 0
        while now >= end {
            guard let next = calendar.date(byAdding: .month, value: 1, to: end) else {
                return .unavailable
            }
            end = next
            guardCount += 1
            if guardCount > 240 { return .unavailable }
        }
        guardCount = 0
        while true {
            guard let start = calendar.date(byAdding: .month, value: -1, to: end) else {
                return .unavailable
            }
            if now >= start {
                return .known(start: start, end: end)
            }
            end = start
            guardCount += 1
            if guardCount > 240 { return .unavailable }
        }
    }

    public static func resolve(
        storedRenewalInterval: Double,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> CodexBillingCycleDates {
        guard storedRenewalInterval > 0 else { return .unavailable }
        return resolve(
            renewalDate: Date(timeIntervalSince1970: storedRenewalInterval),
            now: now,
            calendar: calendar
        )
    }
}

/// File-backed Codex window observations, retained until a manual trim or credential reset.
public final class CodexWindowObservationStore: @unchecked Sendable {
    public static let defaultFileName = "codex-window-observations.json"

    public static var defaultFileURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return support
            .appendingPathComponent("dev.marotron.QuotAI", isDirectory: true)
            .appendingPathComponent(defaultFileName)
    }

    private let fileURL: URL
    private let lock = NSLock()
    private var records: [CodexWindowObservationRecord]

    public init(fileURL: URL = CodexWindowObservationStore.defaultFileURL) {
        self.fileURL = fileURL
        self.records = Self.load(from: fileURL)
        let before = records.count
        records.removeAll { Self.isIdleUnstartedShortRecord($0) || Self.isFloatingWeeklyRecord($0) }
        collapseNearDuplicateAnchorsLocked()
        if records.count != before {
            try? Self.save(records, to: fileURL)
        }
    }

    public func allRecords() -> [CodexWindowObservationRecord] {
        lock.lock()
        defer { lock.unlock() }
        return records
    }

    public func records(accountID: String?) -> [CodexWindowObservationRecord] {
        lock.lock()
        defer { lock.unlock() }
        return records.filter { $0.accountID == accountID }
    }

    /// Drop every observation (disconnect / disable / account change).
    public func removeAll() throws {
        lock.lock()
        defer { lock.unlock() }
        records = []
        try Self.save(records, to: fileURL)
    }

    /// Apply a successful validated Codex read. Stable anchors update in place; others append.
    @discardableResult
    public func observe(
        windows: [CodexQuotaWindow],
        accountID: String?,
        at stamp: Date
    ) throws -> [CodexWindowObservationRecord] {
        lock.lock()
        defer { lock.unlock() }
        var applied: [CodexWindowObservationRecord] = []
        for window in windows {
            // Codex starts the ≈5h window on first use; idle polls drift resetsAt with 0% used.
            // Do not invent short-window history from that floating countdown (same rule as 5h→7d).
            if CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(window) || window.hasFloatingWeeklyReset(at: stamp) {
                continue
            }
            let previous = records.last {
                $0.accountID == accountID && $0.windowID == window.id
            }
            let transition = CodexWindowObservationClassifier.transition(
                previousResetsAt: previous?.resetsAt,
                previousDuration: previous?.durationSeconds,
                nextResetsAt: window.resetsAt,
                nextDuration: window.duration,
                observedAt: stamp
            )
            let coverage = CodexWindowObservationClassifier.coverage(
                durationSeconds: window.duration,
                resetsAt: window.resetsAt,
                usedPercent: window.usedPercent,
                windowID: window.id
            )
            if transition == .stableUpdate, let previous,
               CodexWindowObservationClassifier.anchorsMatch(previous.resetsAt, window.resetsAt),
               let index = records.firstIndex(where: { $0.id == previous.id }) {
                if CodexFiveHourWeeklyRatioWindows.isApproximateShortWindow(window),
                   let prior = previous.usedPercent, let used = window.usedPercent {
                    records[index].usedPercent = max(prior, used)
                } else {
                    records[index].usedPercent = window.usedPercent
                }
                records[index].durationSeconds = window.duration
                records[index].resetsAt = window.resetsAt ?? previous.resetsAt
                records[index].observedAt = stamp
                records[index].transition = .stableUpdate
                records[index].coverage = coverage
                applied.append(records[index])
                continue
            }
            let record = CodexWindowObservationRecord(
                accountID: accountID,
                windowID: window.id,
                bucketName: window.bucketName,
                durationSeconds: window.duration,
                resetsAt: window.resetsAt,
                usedPercent: window.usedPercent,
                observedAt: stamp,
                transition: transition,
                coverage: coverage
            )
            records.append(record)
            applied.append(record)
        }
        try Self.save(records, to: fileURL)
        return applied
    }

    public func trim(before cutoff: Date, accountID: String?) throws {
        lock.lock()
        defer { lock.unlock() }
        let kept = records.filter { record in
            guard record.accountID == accountID || record.accountID == nil else { return true }
            return (record.resetsAt ?? record.observedAt) > cutoff
        }
        try Self.save(kept, to: fileURL)
        records = kept
    }

    /// Idle ≈5h observations (used % ≤ 0 / missing) from floating pre-start polls.
    static func isIdleUnstartedShortRecord(_ record: CodexWindowObservationRecord) -> Bool {
        guard let duration = record.durationSeconds, duration > 0, duration.isFinite else {
            return false
        }
        let target = CodexFiveHourWeeklyRatioWindows.shortTarget
        let tol = CodexFiveHourWeeklyRatioWindows.durationTolerance
        guard abs(duration - target) / target <= tol else { return false }
        guard let used = record.usedPercent, used.isFinite else { return true }
        return used <= 0
    }

    private static func isFloatingWeeklyRecord(_ record: CodexWindowObservationRecord) -> Bool {
        let window = CodexQuotaWindow(id: record.windowID, bucketName: record.bucketName, slot: "",
            usedPercent: record.usedPercent, duration: record.durationSeconds, resetsAt: record.resetsAt)
        return window.hasFloatingWeeklyReset(at: record.observedAt)
    }

    /// Keep one record per account + windowID + near-equal `resetsAt` (latest `observedAt`).
    private func collapseNearDuplicateAnchorsLocked() {
        var kept: [CodexWindowObservationRecord] = []
        for record in records.sorted(by: { $0.observedAt < $1.observedAt }) {
            if let index = kept.firstIndex(where: {
                $0.accountID == record.accountID
                    && $0.windowID == record.windowID
                    && CodexWindowObservationClassifier.anchorsMatch($0.resetsAt, record.resetsAt)
            }) {
                kept[index] = record
            } else {
                kept.append(record)
            }
        }
        records = kept
    }

    // MARK: - Persistence

    private struct DiskPayload: Codable {
        var records: [CodexWindowObservationRecord]
    }

    private static func load(from url: URL) -> [CodexWindowObservationRecord] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        guard let payload = try? JSONDecoder().decode(DiskPayload.self, from: data) else { return [] }
        return payload.records
    }

    private static func save(_ records: [CodexWindowObservationRecord], to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(DiskPayload(records: records))
        try data.write(to: url, options: .atomic)
    }
}
