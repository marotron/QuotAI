import Foundation
import QuotAICore

/// Shared resolve for Rankings / Favourites: interval full refresh + settings-filtered cache.
enum CursorBenchCatalogLoader {
    static func resolve(
        maxCostPerTask: Double,
        modelCount: Int,
        refreshIntervalDays: Int,
        forceRefresh: Bool = false
    ) async -> (filtered: CursorBenchFixture, full: CursorBenchFixture, lastFullRefreshAt: Date?, changes: CursorBenchCatalogChanges?)? {
        let bundled = CursorBenchFixture.load(from: .main)
        #if PANEL_PREVIEW
        let preview = true
        #else
        let preview = PreviewEnvironment.isRunningForPreviews
        #endif
        if preview, let bundled {
            let filtered = CursorBenchSelection.makeFilteredFixture(
                from: bundled, maxCostPerTask: maxCostPerTask, limit: modelCount
            )
            return (filtered, bundled, nil, nil)
        }
        guard !preview else { return nil }
        let store = CursorBenchCatalogStore.applicationSupportStore()
        let result = await store.resolve(
            maxCostPerTask: maxCostPerTask,
            modelCount: modelCount,
            refreshIntervalDays: refreshIntervalDays,
            forceRefresh: forceRefresh,
            bundled: bundled,
            fetchFull: {
                try await CursorBenchRemote.fetchFullFixture()
            }
        )
        if result.filtered.models.isEmpty, result.full.models.isEmpty {
            return nil
        }
        return (
            result.filtered,
            result.full,
            result.lastFullRefreshAt,
            // Change summaries are a forced-refresh courtesy only; automatic
            // due refreshes stay silent.
            forceRefresh ? result.changes : nil
        )
    }
}
