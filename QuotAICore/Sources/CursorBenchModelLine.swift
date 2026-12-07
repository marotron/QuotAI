import Foundation

/// Model line for the Rankings connect-lines toggle: the name without its trailing effort level.
///
/// `Haiku 5.5 High` / `Haiku 5.5 Medium` / `Haiku 5.5 Low` → line `Haiku 5.5`, efforts 4 / 3 / 2.
public enum CursorBenchModelLine {
    private static let efforts: [(suffix: String, rank: Int)] = [
        ("extra high", 5), ("none", 0), ("minimal", 1), ("low", 2), ("medium", 3), ("high", 4), ("max", 6)
    ]

    /// Returns nil when the name has no recognised trailing effort level.
    public static func parse(_ name: String) -> (line: String, effort: Int)? {
        let lowered = name.lowercased()
        for (suffix, rank) in efforts where lowered.hasSuffix(" " + suffix) {
            return (String(name.dropLast(suffix.count + 1)), rank)
        }
        return nil
    }
}
