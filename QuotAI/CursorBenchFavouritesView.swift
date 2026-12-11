import SwiftUI
import QuotAICore

/// Cursor card body: favourited CursorBench models with score / cost stats.
struct CursorBenchFavouritesView: View {
    @Environment(\.colorScheme) private var colorScheme

    @AppStorage(CursorBenchFavoritesStore.storageKey) private var favoriteModelsRaw = ""
    @AppStorage(CursorBenchPreferences.maxCostPerTaskKey)
    private var maxCostPerTask = CursorBenchPreferences.defaultMaxCostPerTask
    @AppStorage(CursorBenchPreferences.modelCountKey)
    private var modelCount = CursorBenchPreferences.defaultModelCount
    @AppStorage(CursorBenchPreferences.refreshIntervalDaysKey)
    private var refreshIntervalDays = CursorBenchPreferences.defaultRefreshIntervalDays

    @State private var fixture: CursorBenchFixture?
    @State private var loadFailed = false
    @State private var expandedID: String?
    @State private var isListEditing = false
    @AppStorage(CursorBenchPreferences.showBestOverallKey) private var showBestOverall = true
    @AppStorage(CursorBenchPreferences.showCursorModelDealsKey) private var showDealsSection = true

    /// Active Cursor picker deals (empty when detection is off); drives the
    /// Deals block and the green badge on matching favourite rows.
    var deals: [CursorModelDeal] = []
    /// Bright Deals button first click: outline + expand the Deals block here.
    var highlightDeals: Bool = false

    private static let tertiary = Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)

    private var secondaryText: Color {
        colorScheme == .dark
            ? Color(red: 0x8e / 255, green: 0x8e / 255, blue: 0x93 / 255)
            : Color(red: 0x6e / 255, green: 0x6e / 255, blue: 0x73 / 255)
    }

    private var catalogTaskID: String {
        "\(CursorBenchPreferences.clampMaxCost(maxCostPerTask))|\(CursorBenchPreferences.clampModelCount(modelCount))|\(CursorBenchPreferences.clampRefreshIntervalDays(refreshIntervalDays))"
    }

    var body: some View {
        Group {
            if let fixture {
                favouritesContent(fixture)
            } else if loadFailed {
                Text("CursorBench list unavailable. Check network or run Scripts/fetch-cursorbench.py.")
                    .font(.system(size: 10))
                    .foregroundStyle(secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, minHeight: 80)
            }
        }
        .task(id: catalogTaskID) {
            await reloadCatalog()
        }
        .onChange(of: favoriteModelsRaw) { _, newValue in
            // Migrate legacy CSV → JSON once when still comma-only.
            let encoded = CursorBenchFavoritesStore.encode(CursorBenchFavoritesStore.decode(newValue))
            if encoded != newValue {
                favoriteModelsRaw = encoded
            }
        }
    }

    private func favouritesContent(_ fixture: CursorBenchFixture) -> some View {
        let favorites = favoriteModels(from: fixture)
        return VStack(alignment: .leading, spacing: 5) {
            if let best = CursorBenchBestOverall.best(in: fixture) {
                CursorBenchBestReferenceRow(
                    model: best,
                    isExpanded: showBestOverall,
                    onToggle: { showBestOverall.toggle() }
                ) {
                    benchmarkMeta(fixture)
                }
            }
            if !deals.isEmpty {
                CursorBenchDealsReferenceRow(
                    deals: deals,
                    scoreRanges: CursorModelDealMatcher.scoreRanges(for: deals, in: fixture.models),
                    isExpanded: showDealsSection,
                    isHighlighted: highlightDeals,
                    onToggle: { showDealsSection.toggle() }
                )
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Favourite models")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(secondaryText)
                Spacer(minLength: 8)
                if !favorites.isEmpty {
                    QuotaSubtleToggle(
                        title: isListEditing ? "Done" : "Edit list",
                        isOn: isListEditing,
                        fontSize: 9
                    ) {
                        isListEditing.toggle()
                    }
                }
            }

            if favorites.isEmpty {
                Text("Star a model in Rankings to pin it here.")
                    .font(.system(size: 10))
                    .foregroundStyle(Self.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
            } else {
                ForEach(favorites, id: \.model.id) { item in
                    CursorBenchFavoriteRow(
                        model: item.model,
                        note: item.note,
                        isExpanded: expandedID == item.model.id,
                        isListEditing: isListEditing,
                        dealBadgeLabel: CursorModelDealMatcher.deal(
                            forFixtureModelName: item.model.model, in: deals
                        )?.badgeLabel,
                        onToggleExpand: {
                            expandedID = (expandedID == item.model.id) ? nil : item.model.id
                        },
                        onRemove: {
                            favoriteModelsRaw = CursorBenchFavoritesStore.remove(
                                model: item.model.model,
                                in: favoriteModelsRaw
                            )
                            if expandedID == item.model.id {
                                expandedID = nil
                            }
                        },
                        onNoteChange: { note in
                            favoriteModelsRaw = CursorBenchFavoritesStore.setNote(
                                model: item.model.model,
                                note: note,
                                in: favoriteModelsRaw
                            )
                        }
                    )
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Favourite models")
    }

    /// Benchmark name (opens the original ranking) and as-of date, shown on the Best overall row.
    private func benchmarkMeta(_ fixture: CursorBenchFixture) -> some View {
        CursorBenchRankingLink.metaText(
            benchmark: fixture.benchmark,
            rest: " · as of \(fixture.asOf)",
            tint: Self.tertiary
        )
        .font(.system(size: 9))
        .foregroundStyle(Self.tertiary)
        .lineLimit(1)
    }

    private func favoriteModels(from fixture: CursorBenchFixture) -> [(model: CursorBenchModel, note: String)] {
        let entries = CursorBenchFavoritesStore.decode(favoriteModelsRaw)
        guard !entries.isEmpty else { return [] }
        let notes = Dictionary(uniqueKeysWithValues: entries.map { ($0.model, $0.note) })
        return fixture.models
            .filter { notes[$0.model] != nil }
            .sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.model.localizedCaseInsensitiveCompare(rhs.model) == .orderedAscending
            }
            .map { (model: $0, note: notes[$0.model] ?? "") }
    }

    private func reloadCatalog() async {
        loadFailed = false
        let resolved = await CursorBenchCatalogLoader.resolve(
            maxCostPerTask: maxCostPerTask,
            modelCount: modelCount,
            refreshIntervalDays: refreshIntervalDays
        )
        guard let resolved else {
            fixture = nil
            loadFailed = true
            return
        }
        // Favourites resolve against the full cached list so stars outside the
        // current Rankings filter still keep their stats.
        fixture = resolved.full
        let encoded = CursorBenchFavoritesStore.encode(
            CursorBenchFavoritesStore.decode(favoriteModelsRaw)
        )
        if encoded != favoriteModelsRaw {
            favoriteModelsRaw = encoded
        }
    }
}
