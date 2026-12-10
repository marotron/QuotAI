import Foundation

/// One `modelPickerBadges` entry from `AvailableModelsResponse.AvailableModel`.
/// `variant` is the numeric `ModelPickerBadge.Variant` (1 accent, 3 success, …);
/// `nil` means the wire spelling was missing or unrecognised.
public struct CursorModelPickerBadge: Codable, Equatable, Sendable {
    public var label: String
    public var variant: Int?
    public var dismissOnSelection: Bool

    public init(label: String, variant: Int?, dismissOnSelection: Bool) {
        self.label = label
        self.variant = variant
        self.dismissOnSelection = dismissOnSelection
    }

    /// Success-variant badges are deal promos (for example "Free until Dec 15");
    /// the label check also catches a promo whose variant spelling changes.
    public var isDeal: Bool {
        variant == 3 || label.lowercased().contains("free")
    }
}

/// One visible model from the Cursor catalog (`AvailableModels`), trimmed to
/// what deal detection needs. This is picker metadata, not a Lab/Quota/Meter.
public struct CursorCatalogModel: Equatable, Sendable {
    public var name: String
    public var displayName: String
    public var isHidden: Bool
    public var badges: [CursorModelPickerBadge]

    public init(name: String, displayName: String, isHidden: Bool, badges: [CursorModelPickerBadge]) {
        self.name = name
        self.displayName = displayName
        self.isHidden = isHidden
        self.badges = badges
    }

    public var dealBadges: [CursorModelPickerBadge] { badges.filter(\.isDeal) }
}

/// A currently active deal badge on one catalog model.
public struct CursorModelDeal: Codable, Equatable, Sendable {
    public var modelName: String
    public var displayName: String
    public var badgeLabel: String

    public init(modelName: String, displayName: String, badgeLabel: String) {
        self.modelName = modelName
        self.displayName = displayName
        self.badgeLabel = badgeLabel
    }

    public var signature: String {
        "\(modelName)|\(badgeLabel.lowercased())"
    }
}

/// A catalog change worth surfacing. A deal that ends produces no change:
/// the Live notice simply stops listing it after the next successful check.
public struct CursorCatalogChange: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case newModel
        case dealStarted
    }

    public var kind: Kind
    public var modelName: String
    public var displayName: String
    public var badgeLabel: String?

    public init(kind: Kind, modelName: String, displayName: String, badgeLabel: String? = nil) {
        self.kind = kind
        self.modelName = modelName
        self.displayName = displayName
        self.badgeLabel = badgeLabel
    }

    public var signature: String {
        switch kind {
        case .newModel: return "new|\(modelName)"
        case .dealStarted: return "deal|\(modelName)|\(badgeLabel?.lowercased() ?? "")"
        }
    }
}

/// The last successful catalog read, persisted so checks stay hourly and the
/// panel can keep showing active deals between checks.
public struct CursorCatalogSnapshot: Codable, Equatable, Sendable {
    public struct Entry: Codable, Equatable, Sendable {
        public var name: String
        public var displayName: String
        public var badges: [CursorModelPickerBadge]

        public init(name: String, displayName: String, badges: [CursorModelPickerBadge]) {
            self.name = name
            self.displayName = displayName
            self.badges = badges
        }
    }

    public var fetchedAt: Date
    public var models: [Entry]

    public init(fetchedAt: Date, models: [Entry]) {
        self.fetchedAt = fetchedAt
        self.models = models
    }

    /// Snapshot from a live read: hidden models and duplicate names dropped.
    public static func make(models: [CursorCatalogModel], fetchedAt: Date) -> Self {
        var seen = Set<String>()
        var entries: [Entry] = []
        for model in models.sorted(by: { $0.name < $1.name }) where !model.isHidden {
            guard seen.insert(model.name).inserted else { continue }
            entries.append(Entry(name: model.name, displayName: model.displayName, badges: model.badges))
        }
        return Self(fetchedAt: fetchedAt, models: entries)
    }

    public var modelNames: Set<String> { Set(models.map(\.name)) }

    public var activeDeals: [CursorModelDeal] {
        models.flatMap { entry in
            entry.badges.filter(\.isDeal).map {
                CursorModelDeal(modelName: entry.name, displayName: entry.displayName, badgeLabel: $0.label)
            }
        }
        .sorted { $0.signature < $1.signature }
    }
}

public enum CursorAvailableModels {
    public static let minimumCheckInterval: TimeInterval = 60 * 60
    public static let maxPayloadBytes = 4_194_304

    public static func needsCheck(lastCheckAt: Date?, now: Date) -> Bool {
        guard let lastCheckAt else { return true }
        return now.timeIntervalSince(lastCheckAt) >= minimumCheckInterval
    }

    /// Tolerant parse of `AvailableModelsResponse` JSON. The cached picker copy
    /// stores `variant` numerically while Connect JSON may spell enums as
    /// strings, so both forms are accepted. Entries without a name are skipped;
    /// a payload with no usable models is corrupt.
    public static func parse(_ data: Data) throws -> [CursorCatalogModel] {
        guard data.count <= maxPayloadBytes,
              let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rows = object["models"] as? [[String: Any]], !rows.isEmpty
        else { throw CocoaError(.coderReadCorrupt) }

        let models = rows.compactMap { row -> CursorCatalogModel? in
            guard let name = (row["name"] as? String)?.trimmingCharacters(in: .whitespaces),
                  !name.isEmpty
            else { return nil }
            let displayName = (row["clientDisplayName"] as? String)
                .flatMap { $0.isEmpty ? nil : $0 }
                ?? (row["serverModelName"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                ?? name
            let badgeRows = row["modelPickerBadges"] as? [[String: Any]] ?? []
            let badges = badgeRows.compactMap { badge -> CursorModelPickerBadge? in
                guard let label = (badge["label"] as? String)?
                    .trimmingCharacters(in: .whitespaces), !label.isEmpty
                else { return nil }
                return CursorModelPickerBadge(
                    label: label,
                    variant: parseVariant(badge["variant"]),
                    dismissOnSelection: (badge["dismissOnSelection"] as? NSNumber)?.boolValue ?? false
                )
            }
            return CursorCatalogModel(
                name: name,
                displayName: displayName,
                isHidden: (row["isHidden"] as? NSNumber)?.boolValue ?? false,
                badges: badges
            )
        }
        guard !models.isEmpty else { throw CocoaError(.coderReadCorrupt) }
        return models.sorted { $0.name < $1.name }
    }

    private static func parseVariant(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        guard let text = value as? String else { return nil }
        let normalized = text.trimmingCharacters(in: .whitespaces).uppercased()
        if let direct = Int(normalized) { return direct }
        switch normalized {
        case "VARIANT_UNSPECIFIED", "UNSPECIFIED": return 0
        case "VARIANT_ACCENT", "ACCENT": return 1
        case "VARIANT_NEUTRAL", "NEUTRAL": return 2
        case "VARIANT_SUCCESS", "SUCCESS": return 3
        case "VARIANT_WARN", "WARN": return 4
        case "VARIANT_DANGER", "DANGER": return 5
        default: return nil
        }
    }

    /// New deals always surface. New models only surface against a previous
    /// snapshot, so the first read baselines the catalog instead of reporting
    /// every known model as new.
    public static func changes(
        previous: CursorCatalogSnapshot?,
        current models: [CursorCatalogModel]
    ) -> [CursorCatalogChange] {
        let visible = CursorCatalogSnapshot.make(models: models, fetchedAt: .distantPast).models
        let previousDealSignatures = Set(previous?.activeDeals.map(\.signature) ?? [])
        let previousNames = previous?.modelNames

        var dealChanges: [CursorCatalogChange] = []
        var seenDeals = Set<String>()
        for entry in visible {
            for badge in entry.badges where badge.isDeal {
                let deal = CursorModelDeal(modelName: entry.name, displayName: entry.displayName, badgeLabel: badge.label)
                guard seenDeals.insert(deal.signature).inserted,
                      !previousDealSignatures.contains(deal.signature)
                else { continue }
                dealChanges.append(CursorCatalogChange(
                    kind: .dealStarted, modelName: entry.name,
                    displayName: entry.displayName, badgeLabel: badge.label
                ))
            }
        }

        var newModels: [CursorCatalogChange] = []
        if let previousNames {
            newModels = visible
                .filter { !previousNames.contains($0.name) }
                .map {
                    CursorCatalogChange(kind: .newModel, modelName: $0.name, displayName: $0.displayName)
                }
        }
        return dealChanges.sorted { $0.signature < $1.signature }
            + newModels.sorted { $0.signature < $1.signature }
    }

    public static func notificationBody(for changes: [CursorCatalogChange]) -> String {
        changes.map { change in
            switch change.kind {
            case .dealStarted:
                return "\(change.displayName): \(change.badgeLabel ?? "deal")"
            case .newModel:
                return "\(change.displayName) is now in the Cursor model picker"
            }
        }
        .joined(separator: ". ")
    }
}

/// On-disk last catalog snapshot (`cursor-models-snapshot.json`), mirroring
/// `CursorBenchCatalogStore`. A missing or unreadable file reads as no
/// snapshot, never as an error worth surfacing.
public struct CursorCatalogSnapshotStore {
    public static let cacheFileName = "cursor-models-snapshot.json"

    public var directoryURL: URL

    public init(directoryURL: URL) {
        self.directoryURL = directoryURL
    }

    public static func applicationSupportStore(
        fileManager: FileManager = .default
    ) -> CursorCatalogSnapshotStore {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return CursorCatalogSnapshotStore(
            directoryURL: support.appendingPathComponent("QuotAI", isDirectory: true)
        )
    }

    public var cacheURL: URL {
        directoryURL.appendingPathComponent(Self.cacheFileName, isDirectory: false)
    }

    public func loadSnapshot() -> CursorCatalogSnapshot? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(CursorCatalogSnapshot.self, from: data)
    }

    public func saveSnapshot(_ snapshot: CursorCatalogSnapshot) throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let data = try encoder.encode(snapshot)
        try data.write(to: cacheURL, options: .atomic)
    }
}
