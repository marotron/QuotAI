import Foundation

/// On-disk CursorBench full list + filtered projection.
public struct CursorBenchCacheDocument: Codable, Equatable, Sendable {
    public var full: CursorBenchFixture
    public var lastFullRefreshAt: Date
    public var filtered: CursorBenchFixture
    public var filterMaxCost: Double
    public var filterLimit: Int

    public init(
        full: CursorBenchFixture,
        lastFullRefreshAt: Date,
        filtered: CursorBenchFixture,
        filterMaxCost: Double,
        filterLimit: Int
    ) {
        self.full = full
        self.lastFullRefreshAt = lastFullRefreshAt
        self.filtered = filtered
        self.filterMaxCost = filterMaxCost
        self.filterLimit = filterLimit
    }
}

/// Loads / refreshes the full top-80 list and keeps a settings-derived filtered cache.
public struct CursorBenchCatalogStore {
    public static let bundledResourceName = "cursorbench-top80"
    public static let cacheFileName = "cursorbench-cache.json"

    private static let writeLock = NSLock()

    public var directoryURL: URL

    public init(directoryURL: URL) {
        self.directoryURL = directoryURL
    }

    public static func applicationSupportStore(
        fileManager: FileManager = .default
    ) -> CursorBenchCatalogStore {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let dir = support.appendingPathComponent("QuotAI", isDirectory: true)
        return CursorBenchCatalogStore(directoryURL: dir)
    }

    public var cacheURL: URL {
        directoryURL.appendingPathComponent(Self.cacheFileName, isDirectory: false)
    }

    public static func needsFullRefresh(
        lastFullRefreshAt: Date?,
        intervalDays: Int,
        now: Date = Date()
    ) -> Bool {
        guard let lastFullRefreshAt else { return true }
        let days = CursorBenchPreferences.clampRefreshIntervalDays(intervalDays)
        return now.timeIntervalSince(lastFullRefreshAt) >= Double(days) * 86_400
    }

    /// When the next automatic full refresh becomes due; nil when the cached
    /// list was never downloaded (bundled fallback carries `.distantPast`).
    public static func nextFullRefreshAt(
        lastFullRefreshAt: Date?,
        intervalDays: Int
    ) -> Date? {
        guard let lastFullRefreshAt, lastFullRefreshAt != .distantPast else { return nil }
        let days = CursorBenchPreferences.clampRefreshIntervalDays(intervalDays)
        return lastFullRefreshAt.addingTimeInterval(Double(days) * 86_400)
    }

    public func loadDocument() -> CursorBenchCacheDocument? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(CursorBenchCacheDocument.self, from: data)
    }

    public func saveDocument(_ document: CursorBenchCacheDocument) throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let data = try encoder.encode(document)
        try data.write(to: cacheURL, options: .atomic)
    }

    private func saveUnlessNewer(_ document: CursorBenchCacheDocument) {
        Self.writeLock.lock()
        defer { Self.writeLock.unlock() }
        if let current = loadDocument(), current.lastFullRefreshAt > document.lastFullRefreshAt { return }
        try? saveDocument(document)
    }

    /// Ensures filtered cache matches preferences; refreshes the full list when due
    /// (or immediately when `forceRefresh` is set — a failed forced fetch keeps
    /// the previous cache and its refresh timestamp).
    public func resolve(
        maxCostPerTask: Double,
        modelCount: Int,
        refreshIntervalDays: Int,
        now: Date = Date(),
        forceRefresh: Bool = false,
        bundled: CursorBenchFixture?,
        fetchFull: () async throws -> CursorBenchFixture
    ) async -> (filtered: CursorBenchFixture, full: CursorBenchFixture, refreshed: Bool, lastFullRefreshAt: Date?, changes: CursorBenchCatalogChanges?) {
        let cost = CursorBenchPreferences.clampMaxCost(maxCostPerTask)
        let limit = CursorBenchPreferences.clampModelCount(modelCount)
        let interval = CursorBenchPreferences.clampRefreshIntervalDays(refreshIntervalDays)

        var document = loadDocument()
        var refreshed = false
        var changes: CursorBenchCatalogChanges?

        let shouldRefresh = forceRefresh || Self.needsFullRefresh(
            lastFullRefreshAt: document?.lastFullRefreshAt,
            intervalDays: interval,
            now: now
        )

        if document == nil || shouldRefresh {
            do {
                let fetched = try await fetchFull()
                let full = CursorBenchHTMLParser.makeFullFixture(
                    models: fetched.models,
                    top: CursorBenchPreferences.fullListLimit,
                    asOf: fetched.asOf,
                    source: fetched.source,
                    benchmark: fetched.benchmark
                )
                let filtered = CursorBenchSelection.makeFilteredFixture(
                    from: full,
                    maxCostPerTask: cost,
                    limit: limit
                )
                if let previous = document?.full.models {
                    changes = CursorBenchCatalogChanges.diff(previous: previous, current: full.models)
                }
                document = CursorBenchCacheDocument(
                    full: full,
                    lastFullRefreshAt: now,
                    filtered: filtered,
                    filterMaxCost: cost,
                    filterLimit: limit
                )
                saveUnlessNewer(document!)
                refreshed = true
            } catch {
                document = loadDocument() ?? document
                if document == nil, let bundled {
                    let filtered = CursorBenchSelection.makeFilteredFixture(
                        from: bundled,
                        maxCostPerTask: cost,
                        limit: limit
                    )
                    document = CursorBenchCacheDocument(
                        full: bundled,
                        lastFullRefreshAt: .distantPast,
                        filtered: filtered,
                        filterMaxCost: cost,
                        filterLimit: limit
                    )
                    saveUnlessNewer(document!)
                }
            }
        }

        guard var doc = document else {
            let empty = CursorBenchFixture(
                source: "https://cursor.com/cursorbench",
                benchmark: "CursorBench 4.1",
                asOf: "unknown",
                maxCostPerTask: cost,
                models: []
            )
            return (empty, empty, false, nil, nil)
        }

        if abs(doc.filterMaxCost - cost) > 1e-9 || doc.filterLimit != limit {
            doc.filtered = CursorBenchSelection.makeFilteredFixture(
                from: doc.full,
                maxCostPerTask: cost,
                limit: limit
            )
            doc.filterMaxCost = cost
            doc.filterLimit = limit
            saveUnlessNewer(doc)
        }

        return (
            doc.filtered,
            doc.full,
            refreshed,
            doc.lastFullRefreshAt == .distantPast ? nil : doc.lastFullRefreshAt,
            changes
        )
    }
}

/// Network fetch of the public CursorBench page.
public enum CursorBenchRemote: Sendable {
    public static let sourceURL = URL(string: "https://cursor.com/cursorbench")!
    private static let maximumResponseBytes = 8 * 1024 * 1024

    public static func fetchFullFixture(
        session: URLSession = .shared,
        top: Int = CursorBenchPreferences.fullListLimit,
        now: Date = Date(),
        calendar: Calendar = .current
    ) async throws -> CursorBenchFixture {
        var request = URLRequest(url: sourceURL)
        request.setValue(
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 60

        let (bytes, response) = try await session.bytes(for: request)
        defer { bytes.task.cancel() }
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        guard response.expectedContentLength <= Int64(maximumResponseBytes) else {
            throw URLError(.dataLengthExceedsMaximum)
        }
        var data = Data()
        if response.expectedContentLength > 0 {
            data.reserveCapacity(Int(response.expectedContentLength))
        }
        for try await byte in bytes {
            guard data.count < maximumResponseBytes else {
                throw URLError(.dataLengthExceedsMaximum)
            }
            data.append(byte)
        }
        let html = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1)
            ?? ""
        let models = CursorBenchHTMLParser.parseModels(from: html)
        guard !models.isEmpty else {
            throw URLError(.cannotParseResponse)
        }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return CursorBenchHTMLParser.makeFullFixture(
            models: models,
            top: top,
            asOf: formatter.string(from: now),
            source: sourceURL.absoluteString
        )
    }
}
