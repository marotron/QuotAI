import Foundation
import QuotAICore

/// Shared resolve for Rankings / Favourites: weekly full refresh + settings-filtered cache.
enum CursorBenchCatalogLoader {
    static func resolve(
        maxCostPerTask: Double,
        modelCount: Int,
        refreshIntervalDays: Int
    ) async -> (filtered: CursorBenchFixture, full: CursorBenchFixture)? {
        let store = CursorBenchCatalogStore.applicationSupportStore()
        let bundled = CursorBenchFixture.load(from: .main)
        let result = await store.resolve(
            maxCostPerTask: maxCostPerTask,
            modelCount: modelCount,
            refreshIntervalDays: refreshIntervalDays,
            bundled: bundled,
            fetchFull: {
                try await CursorBenchRemote.fetchFullFixture()
            }
        )
        if result.filtered.models.isEmpty, result.full.models.isEmpty {
            return nil
        }
        return (result.filtered, result.full)
    }
}
