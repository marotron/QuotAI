import Foundation

/// UserDefaults / `@AppStorage` keys and clamps for CursorBench Rankings.
public enum CursorBenchPreferences: Sendable {
    public static let maxCostPerTaskKey = "cursorBenchMaxCostPerTask"
    public static let modelCountKey = "cursorBenchModelCount"
    public static let refreshIntervalDaysKey = "cursorBenchRefreshIntervalDays"
    /// Expanded state of the Best overall reference row (shared by Rankings and the Favourites card).
    public static let showBestOverallKey = "cursorBenchShowBestOverall"
    /// Expanded state of the Rankings favourites list.
    public static let showFavouritesListKey = "cursorBenchShowFavouritesList"
    /// Expanded state of the Rankings model-deals reference block.
    public static let showCursorModelDealsKey = "cursorBenchShowCursorModelDeals"
    /// Deal signatures the user already expanded via the bright Deals button
    /// (newline-joined in `@AppStorage`); pruned when a deal ends.
    public static let seenCursorModelDealsKey = "cursorBenchSeenCursorModelDeals"

    public static let defaultMaxCostPerTask: Double = 10
    public static let defaultModelCount: Int = 50
    public static let defaultRefreshIntervalDays: Int = 7

    /// Bundled / fetched full-list size (score-ranked, no cost ceiling).
    public static let fullListLimit: Int = 80

    public static let maxCostRange: ClosedRange<Double> = 1...50
    public static let modelCountRange: ClosedRange<Int> = 1...80
    public static let refreshIntervalDayChoices: [Int] = [1, 3, 7, 14, 30]

    public static func clampMaxCost(_ value: Double) -> Double {
        min(max(value, maxCostRange.lowerBound), maxCostRange.upperBound)
    }

    public static func clampModelCount(_ value: Int) -> Int {
        min(max(value, modelCountRange.lowerBound), modelCountRange.upperBound)
    }

    public static func clampRefreshIntervalDays(_ value: Int) -> Int {
        if refreshIntervalDayChoices.contains(value) { return value }
        return refreshIntervalDayChoices.min(by: { abs($0 - value) < abs($1 - value) })
            ?? defaultRefreshIntervalDays
    }
}

/// Pure selection: cost ceiling → best N by score.
public enum CursorBenchSelection: Sendable {
    public static func filter(
        _ models: [CursorBenchModel],
        maxCostPerTask: Double,
        limit: Int
    ) -> [CursorBenchModel] {
        let ceiling = CursorBenchPreferences.clampMaxCost(maxCostPerTask)
        let cap = max(1, CursorBenchPreferences.clampModelCount(limit))
        return models
            .filter { $0.costPerTask <= ceiling }
            .sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                if lhs.costPerTask != rhs.costPerTask { return lhs.costPerTask < rhs.costPerTask }
                return lhs.model.localizedCaseInsensitiveCompare(rhs.model) == .orderedAscending
            }
            .prefix(cap)
            .map { $0 }
    }

    public static func makeFilteredFixture(
        from full: CursorBenchFixture,
        maxCostPerTask: Double,
        limit: Int
    ) -> CursorBenchFixture {
        let ceiling = CursorBenchPreferences.clampMaxCost(maxCostPerTask)
        return CursorBenchFixture(
            source: full.source,
            benchmark: full.benchmark,
            asOf: full.asOf,
            maxCostPerTask: ceiling,
            models: filter(full.models, maxCostPerTask: ceiling, limit: limit)
        )
    }
}
