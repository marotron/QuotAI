import Foundation

/// Stable ids for pace-history series (menu meters).
public enum PaceHistoryMeterId: Hashable, Sendable, CaseIterable, Codable {
    case cursor, other, grok
    case codex(String)

    public static let allCases: [Self] = [.cursor, .other, .grok]
    public var rawValue: String {
        switch self {
        case .cursor: return "cursor"
        case .other: return "other"
        case .grok: return "grok"
        case .codex(let id): return "codex:" + id
        }
    }
    public init?(rawValue: String) {
        switch rawValue {
        case "cursor": self = .cursor
        case "other": self = .other
        case "grok": self = .grok
        default:
            guard rawValue.hasPrefix("codex:"), rawValue.count > 6 else { return nil }
            self = .codex(String(rawValue.dropFirst(6)))
        }
    }
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let id = Self(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown history meter")
        }
        self = id
    }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// One refresh sample on the used % × elapsed % plane.
public struct PaceHistorySample: Equatable, Codable, Sendable {
    public var meterId: PaceHistoryMeterId
    /// Used quota percent (0…100).
    public var usedPct: Double
    /// Billing-window elapsed percent (0…100).
    public var elapsedPct: Double
    public var timestamp: Date
    /// Billing window start; changing this rolls the meter’s series.
    public var periodStart: Date
    /// Provider-supplied end when known.
    public var periodEnd: Date?
    public var accountID: String?

    public init(
        meterId: PaceHistoryMeterId,
        usedPct: Double,
        elapsedPct: Double,
        timestamp: Date,
        periodStart: Date,
        periodEnd: Date? = nil,
        accountID: String? = nil
    ) {
        self.meterId = meterId
        self.usedPct = usedPct
        self.elapsedPct = elapsedPct
        self.timestamp = timestamp
        self.periodStart = periodStart
        self.periodEnd = periodEnd
        self.accountID = accountID
    }
}

/// Current and previous readings plus compact completed quota history.
public final class PaceHistorySampleStore: @unchecked Sendable {
    public static let defaultFileName = "pace-history.json"

    public static var defaultFileURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return support
            .appendingPathComponent("dev.marotron.QuotAI", isDirectory: true)
            .appendingPathComponent(defaultFileName)
    }

    public struct ArchivedPeriod: Hashable, Sendable {
        public let start: Date
        public let end: Date?
        public let fullResolution: Bool
    }

    /// Saved period boundaries and, only when retained at full resolution, actual readings.
    public struct ResetPeriod: Sendable {
        public let meterId: PaceHistoryMeterId
        public let accountID: String?
        public let start: Date
        public let end: Date?
        public let firstReading: PaceHistorySample?
        public let lastReading: PaceHistorySample?
    }

    private struct Meter: Hashable, Codable {
        let id: PaceHistoryMeterId
        let accountID: String?
        init(_ sample: PaceHistorySample) {
            id = sample.meterId
            accountID = sample.accountID
        }
        init(_ id: PaceHistoryMeterId, accountID: String?) {
            self.id = id
            if case .codex = id { self.accountID = accountID } else { self.accountID = nil }
        }
    }

    private struct Summary: Codable {
        var meter: Meter
        let start: Date
        let end: Date?
        /// Nil for legacy summaries, whose end may have been inferred from elapsed %.
        let endReported: Bool?
        let cells: Data

        init(_ samples: [PaceHistorySample], first: PaceHistorySample) {
            meter = Meter(first)
            start = first.periodStart
            let resolved = samples.reversed().lazy.compactMap { sample -> (Date, Bool)? in
                if let end = sample.periodEnd, end > first.periodStart { return (end, true) }
                let elapsed = sample.timestamp.timeIntervalSince(first.periodStart)
                guard elapsed > 0, sample.elapsedPct > 0, sample.elapsedPct < 100 else { return nil }
                return (first.periodStart.addingTimeInterval(elapsed * 100 / sample.elapsedPct), false)
            }.first
            end = resolved?.0
            endReported = resolved?.1
            var grid = [UInt8](repeating: .max, count: 101)
            for sample in samples where sample.elapsedPct.isFinite && sample.usedPct.isFinite {
                let x = Self.cell(sample.elapsedPct)
                grid[x] = UInt8(Self.cell(sample.usedPct))
            }
            cells = Data(grid)
        }

        private static func cell(_ percent: Double, lastIndex: Int = 100) -> Int {
            Int((min(100, max(0, percent)) * Double(lastIndex) / 100).rounded())
        }

        // Earlier archives used 100 positions. New windows include both ends of the 1% grid.
        private var lastIndex: Int { cells.count == 101 ? 100 : 99 }

        var isEmptyWeeklyFragment: Bool {
            guard case .codex(let id) = meter.id, let end,
                  CodexWeeklyHistoryPeriod(windowID: id, duration: end.timeIntervalSince(start), resetsAt: end) != nil
            else { return false }
            return cells.first == 0 && cells.dropFirst().allSatisfy { $0 == .max }
        }

        /// A recovered raw prefix may coexist with compact readings from later in the same window.
        func readingsOutside(_ raw: [PaceHistorySample]) -> [PaceHistorySample] {
            guard let first = raw.first, let last = raw.last else { return readings }
            let lo = Self.cell(first.elapsedPct, lastIndex: lastIndex)
            let hi = Self.cell(last.elapsedPct, lastIndex: lastIndex)
            return readings.filter {
                let column = Self.cell($0.elapsedPct, lastIndex: lastIndex)
                return column < lo || column > hi
            }
        }

        var readings: [PaceHistorySample] {
            cells.enumerated().compactMap { column, row in
                guard column <= lastIndex, row <= lastIndex else { return nil }
                let elapsed = Double(column) * 100 / Double(lastIndex)
                let timestamp = end.map { start.addingTimeInterval($0.timeIntervalSince(start) * elapsed / 100) } ?? start
                return PaceHistorySample(meterId: meter.id, usedPct: Double(row) * 100 / Double(lastIndex),
                    elapsedPct: elapsed, timestamp: timestamp, periodStart: start, periodEnd: end, accountID: meter.accountID)
            }
        }
    }

    private struct Archive: Codable {
        var previous: [[PaceHistorySample]] = []
        var summaries: [Summary] = []

        mutating func removeFloatingWeeks(current: [PaceHistorySample]) -> Bool {
            let activeEnds = Dictionary(grouping: current, by: Meter.init).compactMapValues { $0.last?.periodEnd }
            let historical = summaries
            let oldCount = summaries.count
            summaries.removeAll { candidate in
                guard candidate.isEmptyWeeklyFragment, let end = candidate.end else { return false }
                func closeLaterEnd(_ later: Date) -> Bool {
                    let difference = later.timeIntervalSince(end)
                    return difference > 0 && difference <= 86_400
                }
                return activeEnds[candidate.meter].map(closeLaterEnd) == true || historical.contains {
                    $0.meter == candidate.meter && $0.end.map(closeLaterEnd) == true
                }
            }
            guard summaries.count != oldCount else { return false }
            previous.removeAll { points in
                guard let first = points.first, points.count == 1, first.usedPct == 0 else { return false }
                let matches = historical.contains {
                    $0.meter == Meter(first) && $0.start == first.periodStart && $0.isEmptyWeeklyFragment
                }
                return matches && !summaries.contains { $0.meter == Meter(first) && $0.start == first.periodStart }
            }
            return true
        }

        mutating func close(_ readings: [PaceHistorySample], keepPreviousFullResolution: Bool = true) {
            let readings = readings.sorted { $0.timestamp < $1.timestamp }
            guard let first = readings.first else { return }
            let meter = Meter(first)
            summaries.removeAll { $0.meter == meter && $0.start == first.periodStart }
            summaries.append(Summary(readings, first: first))
            if let index = previous.firstIndex(where: { $0.first.map(Meter.init) == meter }) {
                if let current = previous[index].first, current.periodStart <= first.periodStart {
                    if keepPreviousFullResolution {
                        previous[index] = readings
                    } else {
                        previous.remove(at: index)
                    }
                }
            } else if keepPreviousFullResolution {
                previous.append(readings)
            }
        }
    }

    private let fileURL: URL
    private let lock = NSLock()
    private var samples: [PaceHistorySample]
    private var archive: Archive
    private var didAdoptLegacyCodexHistory = false

    private var archiveURL: URL { historyURL(suffix: "-archive.json") }
    private var legacyFolders: [URL] { [historyURL(suffix: "-codex-weeks"), historyURL(suffix: "-grok-weeks")] }

    private func historyURL(suffix: String) -> URL {
        fileURL.deletingLastPathComponent().appendingPathComponent(fileURL.deletingPathExtension().lastPathComponent + suffix)
    }

    public init(fileURL: URL = PaceHistorySampleStore.defaultFileURL) {
        self.fileURL = fileURL
        samples = Self.load(from: fileURL)
        archive = Archive()
        if let data = try? Data(contentsOf: archiveURL),
           let decoded = try? JSONDecoder().decode(Archive.self, from: data) {
            archive = decoded
        }
        try? migrateLegacyArchives()
        var corrected = archive
        if corrected.removeFloatingWeeks(current: samples) {
            // Show corrected history even when the archive is temporarily unwritable.
            archive = corrected
            try? saveArchive(corrected)
        }
    }

    private func migrateLegacyArchives() throws {
        let files = legacyFolders.flatMap {
            (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)) ?? []
        }.filter { $0.pathExtension == "json" }
        guard !files.isEmpty else { return }
        var updated = archive
        let migrated = files.filter { file in
            let readings = Self.load(from: file)
            guard !readings.isEmpty else { return false }
            updated.close(readings)
            return true
        }
        guard !migrated.isEmpty else { return }
        try saveArchive(updated)
        for file in migrated { try FileManager.default.removeItem(at: file) }
    }

    public func series(for meterId: PaceHistoryMeterId) -> [PaceHistorySample] {
        lock.lock()
        defer { lock.unlock() }
        return samples.filter { $0.meterId == meterId }
    }

    /// Current readings grouped by quota, scoped to the selected Codex account.
    public func activeSeries(accountID: String?) -> [PaceHistoryMeterId: [PaceHistorySample]] {
        lock.lock()
        defer { lock.unlock() }
        return Dictionary(grouping: samples.filter {
            Meter($0) == Meter($0.meterId, accountID: accountID)
        }, by: \.meterId)
    }

    /// Active series plus each meter’s previous full-resolution archive (for one-shot anomaly backfill).
    public func retainedFullResolutionSeries() -> [[PaceHistorySample]] {
        lock.lock()
        defer { lock.unlock() }
        var meters = Set(samples.map(Meter.init))
        for readings in archive.previous {
            if let first = readings.first { meters.insert(Meter(first)) }
        }
        var groups: [[PaceHistorySample]] = []
        for meter in meters {
            let active = samples.filter { Meter($0) == meter }
            if !active.isEmpty { groups.append(active) }
            if let previous = archive.previous.first(where: { $0.first.map(Meter.init) == meter }), !previous.isEmpty {
                groups.append(previous)
            }
        }
        return groups
    }

    /// Period starts still retained at full resolution (active + previous) for mid-window reset pruning.
    public func retainedFullResolutionPeriods() -> [(meterId: PaceHistoryMeterId, accountID: String?, periodStart: Date)] {
        lock.lock()
        defer { lock.unlock() }
        var periods: [(PaceHistoryMeterId, String?, Date)] = []
        var seen = Set<Meter>()
        for sample in samples {
            let meter = Meter(sample)
            guard !seen.contains(meter) else { continue }
            seen.insert(meter)
            if let start = samples.last(where: { Meter($0) == meter })?.periodStart {
                periods.append((meter.id, meter.accountID, start))
            }
        }
        for readings in archive.previous {
            guard let first = readings.first else { continue }
            let meter = Meter(first)
            periods.append((meter.id, meter.accountID, first.periodStart))
        }
        return periods
    }

    /// Includes compact archives; reconstructed grid points are never treated as original evidence.
    public func retainedResetPeriods(observations: [CodexWindowObservationRecord] = []) -> [ResetPeriod] {
        lock.lock()
        defer { lock.unlock() }
        let observationsByMeter = Dictionary(grouping: observations) {
            Meter(.codex($0.windowID), accountID: $0.accountID)
        }
        func period(_ meter: Meter, start: Date, end: Date?, raw: [PaceHistorySample]) -> ResetPeriod {
            ResetPeriod(meterId: meter.id, accountID: meter.accountID, start: start, end: end,
                        firstReading: raw.min { $0.timestamp < $1.timestamp },
                        lastReading: raw.max { $0.timestamp < $1.timestamp })
        }
        var periods = archive.summaries.map { summary in
            let raw = archive.previous.first {
                $0.first.map { Meter($0) == summary.meter && $0.periodStart == summary.start } == true
            } ?? []
            let verifiedEnd = summary.end.flatMap { end -> Date? in
                if summary.endReported == true { return end }
                if raw.contains(where: { $0.periodEnd == end }) { return end }
                return (observationsByMeter[summary.meter] ?? []).compactMap { observation -> Date? in
                    guard case .codex(let id) = summary.meter.id,
                          observation.windowID == id, observation.accountID == summary.meter.accountID,
                          observation.coverage == .dated, let duration = observation.durationSeconds,
                          let reset = observation.resetsAt,
                          CodexWindowObservationClassifier.anchorsMatch(reset, end),
                          CodexWindowObservationClassifier.anchorsMatch(reset.addingTimeInterval(-duration), summary.start)
                    else { return nil }
                    return reset
                }.first
            }
            return period(summary.meter, start: summary.start, end: verifiedEnd, raw: raw)
        }
        for (meter, raw) in Dictionary(grouping: samples, by: Meter.init) {
            guard let last = raw.last else { continue }
            periods.removeAll { $0.meterId == meter.id && $0.accountID == meter.accountID && $0.start == last.periodStart }
            periods.append(period(meter, start: last.periodStart, end: last.periodEnd, raw: raw))
        }
        return periods
    }

    /// Full-resolution evidence only. Compact chart cells never feed Codex estimates.
    public func weeklySeries(for week: CodexWeeklyHistoryPeriod, accountID: String? = nil) -> [PaceHistorySample] {
        lock.lock()
        defer { lock.unlock() }
        let meter = PaceHistoryMeterId.codex(week.windowID)
        func matches(_ sample: PaceHistorySample) -> Bool {
            sample.meterId == meter && (sample.accountID == accountID || sample.accountID == nil)
                && CodexWindowObservationClassifier.anchorsMatch(sample.periodStart, week.start)
        }
        let current = samples.filter(matches)
        if !current.isEmpty { return current }
        return archive.previous.first { $0.first.map(matches) == true } ?? []
    }

    /// Adopt pre-upgrade Codex readings for the currently validated account.
    public func adoptLegacyCodexHistory(accountID: String) throws {
        lock.lock()
        defer { lock.unlock() }
        guard !didAdoptLegacyCodexHistory else { return }
        func owned(_ sample: PaceHistorySample) -> PaceHistorySample {
            guard case .codex = sample.meterId, sample.accountID == nil else { return sample }
            var updated = sample
            updated.accountID = accountID
            return updated
        }
        var updated = archive
        let updatedSamples = samples.map(owned)
        let previous = archive.previous.map { $0.map(owned) }
        if updatedSamples != samples {
            try Self.save(updatedSamples, to: fileURL)
            samples = updatedSamples
        }
        let unowned = updated.summaries.contains { summary in
            if case .codex = summary.meter.id { return summary.meter.accountID == nil }
            return false
        }
        if unowned || previous != archive.previous {
            updated.previous = previous
            updated.summaries = updated.summaries.map { summary in
                guard case .codex = summary.meter.id, summary.meter.accountID == nil else { return summary }
                var adopted = summary
                adopted.meter = Meter(summary.meter.id, accountID: accountID)
                return adopted
            }
            try saveArchive(updated)
        }
        didAdoptLegacyCodexHistory = true
    }

    public func archivedMeters(accountID: String?) -> [PaceHistoryMeterId] {
        lock.lock()
        defer { lock.unlock() }
        return Set(archive.summaries.map(\.meter).filter {
            $0 == Meter($0.id, accountID: accountID)
        }.map(\.id)).sorted { $0.rawValue < $1.rawValue }
    }

    public func archivedPeriods(for id: PaceHistoryMeterId, accountID: String? = nil) -> [ArchivedPeriod] {
        lock.lock()
        defer { lock.unlock() }
        let meter = Meter(id, accountID: accountID)
        let previous = archive.previous.first { $0.first.map(Meter.init) == meter }
        let currentStart = samples.last { Meter($0) == meter }?.periodStart
        return archive.summaries.filter { $0.meter == meter && $0.start != currentStart }
            .map { summary in
                let full = previous.map {
                    $0.first?.periodStart == summary.start && summary.readingsOutside($0).isEmpty
                } ?? false
                return ArchivedPeriod(start: summary.start, end: summary.end, fullResolution: full)
            }
            .sorted { $0.start > $1.start }
    }

    public func archivedSeries(for id: PaceHistoryMeterId, startingAt start: Date, accountID: String? = nil) -> [PaceHistorySample] {
        lock.lock()
        defer { lock.unlock() }
        let meter = Meter(id, accountID: accountID)
        if let raw = archive.previous.first(where: { $0.first.map { Meter($0) == meter && $0.periodStart == start } == true }) {
            let summary = archive.summaries.first { $0.meter == meter && $0.start == start }
            let compact = summary?.readingsOutside(raw) ?? []
            return (raw + compact).sorted { $0.elapsedPct < $1.elapsedPct }
        }
        return archive.summaries.first { $0.meter == meter && $0.start == start }?.readings ?? []
    }

    public func archivedGrokPeriodStarts() -> [Date] { archivedPeriods(for: .grok).map(\.start) }

    public func archivedGrokSeries(startingAt start: Date) -> [PaceHistorySample] {
        archivedSeries(for: .grok, startingAt: start)
    }

    public var storedBytes: Int64 {
        lock.lock()
        defer { lock.unlock() }
        let legacy = legacyFolders.flatMap {
            (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)) ?? []
        }
        return ([fileURL, archiveURL] + legacy).reduce(0) { total, url in
            total + Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
    }

    public func deleteHistory() throws {
        lock.lock()
        defer { lock.unlock() }
        for folder in legacyFolders where FileManager.default.fileExists(atPath: folder.path) {
            try FileManager.default.removeItem(at: folder)
        }
        try saveArchive(Archive())
        try Self.save([], to: fileURL)
        samples = []
    }

    /// Clear active readings when credentials change. Completed records stay scoped to their account.
    public func removeCodexHistory() throws {
        lock.lock()
        defer { lock.unlock() }
        let kept = samples.filter { if case .codex = $0.meterId { return false }; return true }
        try Self.save(kept, to: fileURL)
        samples = kept
        // Legacy records for an unverified account must never be adopted by a replacement account.
        var updated = archive
        updated.previous.removeAll { $0.first.map { isUnownedCodex(Meter($0)) } == true }
        updated.summaries.removeAll { isUnownedCodex($0.meter) }
        if updated.previous.count != archive.previous.count || updated.summaries.count != archive.summaries.count {
            try saveArchive(updated)
        }
    }

    private func isUnownedCodex(_ meter: Meter) -> Bool {
        if case .codex = meter.id { return meter.accountID == nil }
        return false
    }

    public func trimCodexWeeklyHistory(before cutoff: Date, accountID: String? = nil) throws {
        lock.lock()
        defer { lock.unlock() }
        func eligible(_ meter: Meter) -> Bool {
            if case .codex = meter.id { return meter.accountID == accountID }
            return false
        }
        func expired(start: Date, end: Date?) -> Bool {
            guard start < cutoff else { return false }
            guard let end else { return true }
            let week = CodexFiveHourWeeklyRatioWindows.longTarget
            let duration = end.timeIntervalSince(start)
            let isWeekly = abs(duration - week) / week <= CodexFiveHourWeeklyRatioWindows.durationTolerance
            return end <= cutoff || (isWeekly && CodexWindowObservationClassifier.anchorsMatch(end, cutoff))
        }
        var updated = archive
        updated.previous.removeAll { readings in
            guard let first = readings.first, eligible(Meter(first)) else { return false }
            return expired(start: first.periodStart, end: Summary(readings, first: first).end)
        }
        updated.summaries.removeAll { eligible($0.meter) && expired(start: $0.start, end: $0.end) }
        try saveArchive(updated)
        let kept = samples.filter { !eligible(Meter($0)) || !expired(start: $0.periodStart, end: $0.periodEnd ?? $0.timestamp) }
        try Self.save(kept, to: fileURL)
        samples = kept
    }

    public func append(_ sample: PaceHistorySample) throws {
        try append(contentsOf: [sample])
    }

    public func append(contentsOf batch: [PaceHistorySample], keepPreviousFullResolution: Bool = true) throws {
        guard !batch.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        var revised = samples
        var completed: [[PaceHistorySample]] = []
        for var sample in batch {
            let meter = Meter(sample)
            if let existing = revised.last(where: { Meter($0) == meter }), existing.periodStart != sample.periodStart {
                if abs(existing.periodStart.timeIntervalSince(sample.periodStart)) <= Self.tolerance(for: meter.id) {
                    sample.periodStart = existing.periodStart
                } else {
                    completed.append(revised.filter { Meter($0) == meter })
                    revised.removeAll { Meter($0) == meter }
                }
            }
            revised.append(sample)
        }
        if !completed.isEmpty {
            var updated = archive
            for readings in completed {
                guard let first = readings.first else { continue }
                let summary = Summary(readings, first: first)
                // A legacy idle point may still be the active series on upgrade.
                if readings.count == 1 && summary.isEmptyWeeklyFragment { continue }
                updated.close(readings, keepPreviousFullResolution: keepPreviousFullResolution)
            }
            _ = updated.removeFloatingWeeks(current: revised)
            try saveArchive(updated)
        }
        try Self.save(revised, to: fileURL)
        samples = revised
    }

    private static func tolerance(for id: PaceHistoryMeterId) -> TimeInterval {
        if case .codex = id { return CodexWindowObservationClassifier.anchorJitter }
        return 1
    }

    private func saveArchive(_ updated: Archive) throws {
        let data = try JSONEncoder().encode(updated)
        try FileManager.default.createDirectory(at: archiveURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: archiveURL, options: .atomic)
        archive = updated
    }

    private struct DiskPayload: Codable {
        var samples: [PaceHistorySample]
    }

    private static func load(from url: URL) -> [PaceHistorySample] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        guard let payload = try? JSONDecoder().decode(DiskPayload.self, from: data) else { return [] }
        return payload.samples
    }

    private static func save(_ samples: [PaceHistorySample], to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(DiskPayload(samples: samples))
        try data.write(to: url, options: .atomic)
    }
}
