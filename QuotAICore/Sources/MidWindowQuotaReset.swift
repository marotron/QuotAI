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
        var windowEvents: [CodexEarlyWindowReset]?
    }

    private let fileURL: URL
    private let lock = NSLock()
    private var events: [MidWindowQuotaResetEvent]
    private var windowEvents: [CodexEarlyWindowReset]
    private var didBackfill: Bool

    public init(fileURL: URL = MidWindowQuotaResetStore.defaultFileURL) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL),
           let payload = try? JSONDecoder().decode(DiskPayload.self, from: data) {
            events = payload.events
            windowEvents = payload.windowEvents ?? []
            didBackfill = payload.didBackfill
        } else {
            events = []
            windowEvents = []
            didBackfill = false
        }
    }

    public func allEvents() -> [MidWindowQuotaResetEvent] {
        lock.lock()
        defer { lock.unlock() }
        return events.sorted { $0.afterTimestamp < $1.afterTimestamp }
    }

    public func allWindowEvents() -> [CodexEarlyWindowReset] {
        lock.lock()
        defer { lock.unlock() }
        return windowEvents.sorted { $0.newStart < $1.newStart }
    }

    /// Scope legacy unowned Codex events only when their window was adopted for this account.
    public func adoptLegacyCodexEvents(
        accountID: String, matchingPeriods: [PaceHistorySampleStore.ResetPeriod]
    ) throws {
        lock.lock()
        defer { lock.unlock() }
        func unownedCodex(_ meter: PaceHistoryMeterId, _ account: String?) -> Bool {
            guard case .codex = meter else { return false }
            return account == nil
        }
        guard events.contains(where: { unownedCodex($0.meterId, $0.accountID) })
            || windowEvents.contains(where: { unownedCodex($0.meterId, $0.accountID) }) else { return }
        func canAdopt(_ meter: PaceHistoryMeterId, _ start: Date) -> Bool {
            guard case .codex = meter else { return false }
            return matchingPeriods.contains {
                $0.meterId == meter && $0.accountID == accountID
                    && CodexWindowObservationClassifier.anchorsMatch($0.start, start)
            }
        }
        let previousEvents = events
        let previousWindowEvents = windowEvents
        for index in events.indices where events[index].accountID == nil
            && canAdopt(events[index].meterId, events[index].periodStart) {
            events[index].accountID = accountID
            events[index].id = MidWindowQuotaResetEvent.stableId(
                meterId: events[index].meterId, accountID: accountID,
                periodStart: events[index].periodStart, afterTimestamp: events[index].afterTimestamp
            )
        }
        for index in windowEvents.indices where windowEvents[index].accountID == nil
            && canAdopt(windowEvents[index].meterId, windowEvents[index].periodStart) {
            windowEvents[index].accountID = accountID
            windowEvents[index].id = CodexEarlyWindowReset.stableID(
                meter: windowEvents[index].meterId, accountID: accountID,
                oldStart: windowEvents[index].periodStart, newStart: windowEvents[index].newStart
            )
        }
        if events != previousEvents || windowEvents != previousWindowEvents {
            var seen = Set<String>()
            events = events.filter { seen.insert($0.id).inserted }
            var unique: [String: CodexEarlyWindowReset] = [:]
            for event in windowEvents {
                if unique[event.id]?.evidence == .observed { continue }
                unique[event.id] = event
            }
            windowEvents = Array(unique.values)
            do { try saveLocked() } catch {
                events = previousEvents
                windowEvents = previousWindowEvents
                throw error
            }
        }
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

    /// Re-running detection can upgrade a possible overlap when original readings support it.
    @discardableResult
    public func mergeWindowEvents(_ incoming: [CodexEarlyWindowReset]) throws -> Int {
        lock.lock()
        defer { lock.unlock() }
        let previous = windowEvents
        var changed = 0
        for event in incoming {
            if let index = windowEvents.firstIndex(where: { $0.id == event.id }) {
                if windowEvents[index].evidence == .possible && event.evidence == .observed {
                    windowEvents[index] = event
                    changed += 1
                }
            } else {
                windowEvents.append(event)
                changed += 1
            }
        }
        if changed > 0 {
            do { try saveLocked() } catch {
                windowEvents = previous
                throw error
            }
        }
        return changed
    }

    /// Keep events for any retained period, including compact summaries.
    public func retain(matchingPeriods periods: [(meterId: PaceHistoryMeterId, accountID: String?, periodStart: Date)]) throws {
        lock.lock()
        defer { lock.unlock() }
        func contains(_ meter: PaceHistoryMeterId, _ account: String?, _ start: Date) -> Bool {
            periods.contains { period in
                period.meterId == meter
                    && (period.accountID == account || period.accountID == nil || account == nil)
                    && abs(period.periodStart.timeIntervalSince(start))
                        <= MidWindowQuotaResetDetector.periodTolerance(for: meter)
            }
        }
        let before = events.count + windowEvents.count
        events = events.filter { contains($0.meterId, $0.accountID, $0.periodStart) }
        windowEvents = windowEvents.filter { contains($0.meterId, $0.accountID, $0.periodStart) }
        if events.count + windowEvents.count != before {
            try saveLocked()
        }
    }

    public func removeAll() throws {
        lock.lock()
        defer { lock.unlock() }
        events = []
        windowEvents = []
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

    /// Recover previously pruned events only from original retained readings, never compact cells.
    @discardableResult
    public func recoverRetainedHistory(from history: PaceHistorySampleStore) throws -> Int {
        try merge(history.retainedFullResolutionSeries().flatMap { MidWindowQuotaResetDetector.events(in: $0) })
    }

    private func saveLocked() throws {
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(DiskPayload(events: events, didBackfill: didBackfill, windowEvents: windowEvents))
        try data.write(to: fileURL, options: .atomic)
    }
}
