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
        var windows: [Self] = []

        func append(id: String, duration: TimeInterval?, end: Date?, used: Double?, accountID: String?) {
            guard CodexFiveHourWeeklyRatioWindows.isOrdinaryWindowID(id),
                  let duration, duration.isFinite,
                  abs(duration - CodexFiveHourWeeklyRatioWindows.shortTarget) / CodexFiveHourWeeklyRatioWindows.shortTarget
                    <= CodexFiveHourWeeklyRatioWindows.durationTolerance,
                  let end, let used, used.isFinite, used > 0 else { return }
            let start = end.addingTimeInterval(-duration)
            guard start < weeklyEnd, end > weeklyStart else { return }
            if let prior = windows.firstIndex(where: {
                CodexWindowObservationClassifier.anchorsMatch($0.end, end)
            }) {
                let knownAccountID = accountID ?? windows[prior].accountID
                windows[prior] = Self(start: start, end: end, usedPercent: used, accountID: knownAccountID)
            } else {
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

    public static func rows(
        windows: [CodexWeeklyShortWindow],
        ratios: [CodexFiveHourWeeklyRatioRecord]
    ) -> [Self] {
        var unmatched = ratios
        var rows = windows.map { window in
            let match = unmatched.enumerated().compactMap { index, ratio -> (index: Int, distance: TimeInterval)? in
                guard ratio.accountID == window.accountID, let end = ratio.shortResetsAt,
                      CodexWindowObservationClassifier.anchorsMatch(end, window.end) else { return nil }
                return (index, abs(end.timeIntervalSince(window.end)))
            }.min { a, b in
                if a.distance != b.distance { return a.distance < b.distance }
                return unmatched[a.index].closedAt > unmatched[b.index].closedAt
            }
            return Self(observed: window, ratio: match.map { unmatched.remove(at: $0.index) })
        }
        rows.append(contentsOf: unmatched.map(Self.init(ratio:)))
        return rows.sorted { $0.date < $1.date }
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

/// File-backed Codex window observations. Account-scoped; 90-day retention; purge on disconnect.
public final class CodexWindowObservationStore: @unchecked Sendable {
    public static let defaultFileName = "codex-window-observations.json"
    public static let retention: TimeInterval = 90 * 24 * 60 * 60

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
        _ = try? pruneLocked(now: Date())
        // Persist idle-short purge so week-strip history matches disk after relaunch.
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
            if CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(window) {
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
                records[index].usedPercent = window.usedPercent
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
        try pruneLocked(now: stamp)
        try Self.save(records, to: fileURL)
        return applied
    }

    public func prune(now: Date = Date()) throws {
        lock.lock()
        defer { lock.unlock() }
        try pruneLocked(now: now)
        try Self.save(records, to: fileURL)
    }

    private func pruneLocked(now: Date) throws {
        let cutoff = now.addingTimeInterval(-Self.retention)
        records.removeAll { $0.observedAt < cutoff }
        records.removeAll { Self.isIdleUnstartedShortRecord($0) }
        collapseNearDuplicateAnchorsLocked()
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
