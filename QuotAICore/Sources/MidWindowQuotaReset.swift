import Foundation

/// A material used-% drop inside an open billing window (same meter, same period start).
public struct MidWindowQuotaResetEvent: Identifiable, Equatable, Codable, Sendable {
    public var id: String
    public var meterId: PaceHistoryMeterId
    public var accountID: String?
    public var periodStart: Date
    public var beforeUsedPct: Double
    public var afterUsedPct: Double
    public var beforeElapsedPct: Double
    public var afterElapsedPct: Double
    public var beforeTimestamp: Date
    public var afterTimestamp: Date

    public var dropMagnitude: Double { beforeUsedPct - afterUsedPct }

    /// Elapsed-% interval where the reset could have occurred: last known reading before the drop → first known after.
    public var uncertaintyElapsedSpan: (lo: Double, hi: Double) {
        let lo = min(beforeElapsedPct, afterElapsedPct)
        let hi = max(beforeElapsedPct, afterElapsedPct)
        return (lo, hi)
    }

    public init(
        id: String,
        meterId: PaceHistoryMeterId,
        accountID: String?,
        periodStart: Date,
        beforeUsedPct: Double,
        afterUsedPct: Double,
        beforeElapsedPct: Double,
        afterElapsedPct: Double,
        beforeTimestamp: Date,
        afterTimestamp: Date
    ) {
        self.id = id
        self.meterId = meterId
        self.accountID = accountID
        self.periodStart = periodStart
        self.beforeUsedPct = beforeUsedPct
        self.afterUsedPct = afterUsedPct
        self.beforeElapsedPct = beforeElapsedPct
        self.afterElapsedPct = afterElapsedPct
        self.beforeTimestamp = beforeTimestamp
        self.afterTimestamp = afterTimestamp
    }

    /// Stable id: meter + account + period start + after-timestamp (never duplicate the same cliff).
    public static func stableId(
        meterId: PaceHistoryMeterId,
        accountID: String?,
        periodStart: Date,
        afterTimestamp: Date
    ) -> String {
        let account = accountID ?? ""
        return "\(meterId.rawValue)|\(account)|\(periodStart.timeIntervalSince1970)|\(afterTimestamp.timeIntervalSince1970)"
    }
}

/// Pure detector for mid-window used-% cliffs on a meter’s time-ordered series.
public enum MidWindowQuotaResetDetector {
    /// Absolute used-% points that must fall between consecutive same-period samples.
    public static let threshold: Double = 5.0

    /// Emit one event per consecutive pair that shares period start (with meter jitter) and drops ≥ threshold.
    public static func events(in series: [PaceHistorySample]) -> [MidWindowQuotaResetEvent] {
        let ordered = series.sorted { $0.timestamp < $1.timestamp }
        guard ordered.count >= 2 else { return [] }
        var found: [MidWindowQuotaResetEvent] = []
        for index in 1..<ordered.count {
            let prior = ordered[index - 1]
            let next = ordered[index]
            guard prior.meterId == next.meterId,
                  accountsMatch(prior.accountID, next.accountID),
                  samePeriod(prior, next) else { continue }
            let drop = prior.usedPct - next.usedPct
            guard drop >= threshold else { continue }
            let periodStart = prior.periodStart
            let id = MidWindowQuotaResetEvent.stableId(
                meterId: prior.meterId,
                accountID: prior.accountID ?? next.accountID,
                periodStart: periodStart,
                afterTimestamp: next.timestamp
            )
            found.append(
                MidWindowQuotaResetEvent(
                    id: id,
                    meterId: prior.meterId,
                    accountID: prior.accountID ?? next.accountID,
                    periodStart: periodStart,
                    beforeUsedPct: prior.usedPct,
                    afterUsedPct: next.usedPct,
                    beforeElapsedPct: prior.elapsedPct,
                    afterElapsedPct: next.elapsedPct,
                    beforeTimestamp: prior.timestamp,
                    afterTimestamp: next.timestamp
                )
            )
        }
        return found
    }

    public static func periodTolerance(for meterId: PaceHistoryMeterId) -> TimeInterval {
        if case .codex = meterId { return CodexWindowObservationClassifier.anchorJitter }
        return 1
    }

    private static func samePeriod(_ a: PaceHistorySample, _ b: PaceHistorySample) -> Bool {
        if a.periodStart == b.periodStart { return true }
        return abs(a.periodStart.timeIntervalSince(b.periodStart)) <= periodTolerance(for: a.meterId)
    }

    private static func accountsMatch(_ a: String?, _ b: String?) -> Bool {
        a == b || a == nil || b == nil
    }
}

/// File-backed mid-window quota reset events (`mid-window-quota-resets.json`).
public final class MidWindowQuotaResetStore: @unchecked Sendable {
    public static let defaultFileName = "mid-window-quota-resets.json"

    public static var defaultFileURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return support
            .appendingPathComponent("dev.marotron.QuotAI", isDirectory: true)
            .appendingPathComponent(defaultFileName)
    }

    private struct DiskPayload: Codable {
        var events: [MidWindowQuotaResetEvent]
        var didBackfill: Bool
    }

    private let fileURL: URL
    private let lock = NSLock()
    private var events: [MidWindowQuotaResetEvent]
    private var didBackfill: Bool

    public init(fileURL: URL = MidWindowQuotaResetStore.defaultFileURL) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL),
           let payload = try? JSONDecoder().decode(DiskPayload.self, from: data) {
            events = payload.events
            didBackfill = payload.didBackfill
        } else {
            events = []
            didBackfill = false
        }
    }

    public func allEvents() -> [MidWindowQuotaResetEvent] {
        lock.lock()
        defer { lock.unlock() }
        return events.sorted { $0.afterTimestamp < $1.afterTimestamp }
    }

    /// Merge newly detected events; returns how many were inserted.
    @discardableResult
    public func merge(_ incoming: [MidWindowQuotaResetEvent]) throws -> Int {
        lock.lock()
        defer { lock.unlock() }
        guard !incoming.isEmpty else { return 0 }
        var known = Set(events.map(\.id))
        var added = 0
        for event in incoming where !known.contains(event.id) {
            events.append(event)
            known.insert(event.id)
            added += 1
        }
        if added > 0 {
            try saveLocked()
        }
        return added
    }

    /// Keep events whose period still matches an active or previous full-resolution series.
    public func retain(matchingPeriods periods: [(meterId: PaceHistoryMeterId, accountID: String?, periodStart: Date)]) throws {
        lock.lock()
        defer { lock.unlock() }
        let before = events.count
        events = events.filter { event in
            periods.contains { period in
                period.meterId == event.meterId
                    && (period.accountID == event.accountID || period.accountID == nil || event.accountID == nil)
                    && abs(period.periodStart.timeIntervalSince(event.periodStart))
                        <= MidWindowQuotaResetDetector.periodTolerance(for: event.meterId)
            }
        }
        if events.count != before {
            try saveLocked()
        }
    }

    public func removeAll() throws {
        lock.lock()
        defer { lock.unlock() }
        events = []
        didBackfill = true
        try saveLocked()
    }

    /// One-shot scan of retained pace history after upgrade / first launch.
    @discardableResult
    public func backfillIfNeeded(from history: PaceHistorySampleStore) throws -> Int {
        lock.lock()
        let already = didBackfill
        lock.unlock()
        guard !already else { return 0 }
        let scanned = history.retainedFullResolutionSeries().flatMap {
            MidWindowQuotaResetDetector.events(in: $0)
        }
        let added = try merge(scanned)
        lock.lock()
        defer { lock.unlock() }
        didBackfill = true
        try saveLocked()
        return added
    }

    private func saveLocked() throws {
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(DiskPayload(events: events, didBackfill: didBackfill))
        try data.write(to: fileURL, options: .atomic)
    }
}
