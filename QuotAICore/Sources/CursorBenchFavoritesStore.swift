import Foundation

/// Persisted favourite model + optional short note (AppStorage JSON, with legacy CSV migration).
public struct CursorBenchFavoriteEntry: Codable, Equatable, Sendable, Identifiable {
    public var model: String
    public var note: String

    public var id: String { model }

    public init(model: String, note: String = "") {
        self.model = model
        self.note = CursorBenchFavoritesStore.clampNote(note)
    }
}

public enum CursorBenchFavoritesStore: Sendable {
    public static let storageKey = "cursorBenchFavoriteModels"
    public static let maxNoteLength = 32

    public static func clampNote(_ note: String) -> String {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxNoteLength else { return trimmed }
        return String(trimmed.prefix(maxNoteLength))
    }

    /// Decode AppStorage payload. Accepts JSON `[{model,note}]` or legacy comma-separated names.
    public static func decode(_ raw: String) -> [CursorBenchFavoriteEntry] {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        if let data = trimmed.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([CursorBenchFavoriteEntry].self, from: data) {
            return normalized(decoded)
        }

        // Legacy: "Model A,Model B"
        let names = trimmed
            .split(separator: ",", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return normalized(names.map { CursorBenchFavoriteEntry(model: $0) })
    }

    public static func encode(_ entries: [CursorBenchFavoriteEntry]) -> String {
        let normalized = normalized(entries)
        guard !normalized.isEmpty else { return "" }
        guard let data = try? JSONEncoder().encode(normalized),
              let string = String(data: data, encoding: .utf8)
        else { return "" }
        return string
    }

    public static func contains(model: String, in raw: String) -> Bool {
        decode(raw).contains { $0.model == model }
    }

    public static func note(for model: String, in raw: String) -> String {
        decode(raw).first(where: { $0.model == model })?.note ?? ""
    }

    public static func toggle(model: String, in raw: String) -> String {
        var entries = decode(raw)
        if let index = entries.firstIndex(where: { $0.model == model }) {
            entries.remove(at: index)
        } else {
            entries.append(CursorBenchFavoriteEntry(model: model))
        }
        return encode(entries)
    }

    public static func remove(model: String, in raw: String) -> String {
        encode(decode(raw).filter { $0.model != model })
    }

    public static func setNote(model: String, note: String, in raw: String) -> String {
        var entries = decode(raw)
        guard let index = entries.firstIndex(where: { $0.model == model }) else {
            return raw
        }
        entries[index].note = clampNote(note)
        return encode(entries)
    }

    private static func normalized(_ entries: [CursorBenchFavoriteEntry]) -> [CursorBenchFavoriteEntry] {
        var seen = Set<String>()
        var result: [CursorBenchFavoriteEntry] = []
        for entry in entries {
            let name = entry.model.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, !seen.contains(name) else { continue }
            seen.insert(name)
            result.append(CursorBenchFavoriteEntry(model: name, note: entry.note))
        }
        return result
    }
}
