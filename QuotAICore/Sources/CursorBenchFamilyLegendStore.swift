import Foundation

/// Non-default legend state for a Rankings vendor. A vendor with no entry is Show (dots only).
public enum CursorBenchLegendMode: String, Codable, Sendable, Equatable {
    case connect
    case hide
    case off
}

/// Persisted Rankings legend pill states (AppStorage JSON, e.g. `{"claude":"connect","meta":"off"}`).
public enum CursorBenchFamilyLegendStore: Sendable {
    public static let storageKey = "cursorBenchFamilyLegendStates"

    /// Unknown family names and malformed payloads are dropped, so the pill falls back to Show.
    public static func decode(_ raw: String) -> [CursorBenchModelFamily: CursorBenchLegendMode] {
        guard let data = raw.data(using: .utf8),
              let stored = try? JSONDecoder().decode([String: CursorBenchLegendMode].self, from: data)
        else { return [:] }
        var modes: [CursorBenchModelFamily: CursorBenchLegendMode] = [:]
        for (key, mode) in stored {
            guard let family = CursorBenchModelFamily(rawValue: key) else { continue }
            modes[family] = mode
        }
        return modes
    }

    public static func encode(_ modes: [CursorBenchModelFamily: CursorBenchLegendMode]) -> String {
        guard !modes.isEmpty else { return "" }
        let stored = Dictionary(uniqueKeysWithValues: modes.map { ($0.key.rawValue, $0.value) })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(stored),
              let string = String(data: data, encoding: .utf8)
        else { return "" }
        return string
    }
}
