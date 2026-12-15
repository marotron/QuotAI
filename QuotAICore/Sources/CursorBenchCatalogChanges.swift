import Foundation

/// What changed between two downloaded CursorBench full lists, matched by
/// model name (rank shifts alone are not changes). `added`/`changed` follow
/// the new list's order, `removed` the previous list's.
public struct CursorBenchCatalogChanges: Equatable, Sendable {
    public struct ChangedModel: Equatable, Sendable {
        public var previous: CursorBenchModel
        public var current: CursorBenchModel

        public var model: String { current.model }
    }

    public var added: [CursorBenchModel]
    public var removed: [CursorBenchModel]
    public var changed: [ChangedModel]

    public init(
        added: [CursorBenchModel] = [],
        removed: [CursorBenchModel] = [],
        changed: [ChangedModel] = []
    ) {
        self.added = added
        self.removed = removed
        self.changed = changed
    }

    public var isEmpty: Bool {
        added.isEmpty && removed.isEmpty && changed.isEmpty
    }

    public static func diff(
        previous: [CursorBenchModel],
        current: [CursorBenchModel]
    ) -> CursorBenchCatalogChanges {
        let previousByName = firstByName(previous)
        let currentByName = firstByName(current)

        var added: [CursorBenchModel] = []
        var changed: [ChangedModel] = []
        var seen: Set<String> = []
        for model in current where seen.insert(model.model).inserted {
            guard let prior = previousByName[model.model] else {
                added.append(model)
                continue
            }
            if prior.score != model.score || prior.costPerTask != model.costPerTask {
                changed.append(ChangedModel(previous: prior, current: model))
            }
        }
        let removed = previous.filter { currentByName[$0.model] == nil }
        return CursorBenchCatalogChanges(added: added, removed: removed, changed: changed)
    }

    /// One-line summary, e.g. `2 new: A, B · 1 removed: C · 4 changed: D, E, F +1 more`.
    /// Names are capped at three per category; `no changes` when empty.
    public var summaryText: String {
        var parts: [String] = []
        if !added.isEmpty {
            parts.append(Self.part(count: added.count, label: "new", names: added.map(\.model)))
        }
        if !removed.isEmpty {
            parts.append(Self.part(count: removed.count, label: "removed", names: removed.map(\.model)))
        }
        if !changed.isEmpty {
            parts.append(Self.part(count: changed.count, label: "changed", names: changed.map(\.model)))
        }
        return parts.isEmpty ? "no changes" : parts.joined(separator: " · ")
    }

    private static func part(count: Int, label: String, names: [String]) -> String {
        let shown = names.prefix(3).joined(separator: ", ")
        let extra = count > 3 ? " +\(count - 3) more" : ""
        return "\(count) \(label): \(shown)\(extra)"
    }

    private static func firstByName(_ models: [CursorBenchModel]) -> [String: CursorBenchModel] {
        var byName: [String: CursorBenchModel] = [:]
        for model in models where byName[model.model] == nil {
            byName[model.model] = model
        }
        return byName
    }
}
