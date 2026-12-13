import XCTest
@testable import QuotAICore

final class CursorAvailableModelsTests: XCTestCase {
    private func data(_ object: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object)
    }

    /// Redacted shape of the live picker payload, including the Dec 15 promo badge.
    private func pickerPayload(variant: Any) throws -> Data {
        try data(["models": [
            ["name": "default", "clientDisplayName": "Auto", "serverModelName": "default"],
            ["name": "grok-4.7", "clientDisplayName": "Grok 4.7",
             "modelPickerBadges": [["label": "New", "variant": 1, "dismissOnSelection": true]]],
            ["name": "muse-ember-1.1", "clientDisplayName": "Muse Ember 1.1",
             "modelPickerBadges": [["label": "Free until Dec 15", "variant": variant, "dismissOnSelection": false]]],
        ]])
    }

    private func model(_ name: String, display: String = "", badges: [CursorModelPickerBadge] = [], hidden: Bool = false) -> CursorCatalogModel {
        CursorCatalogModel(
            name: name,
            displayName: display.isEmpty ? name : display,
            isHidden: hidden,
            badges: badges
        )
    }

    private func dealBadge(_ label: String = "Free until Dec 15") -> CursorModelPickerBadge {
        CursorModelPickerBadge(label: label, variant: 3, dismissOnSelection: false)
    }

    func testParseNumericVariantFromPickerCacheShape() throws {
        let models = try CursorAvailableModels.parse(pickerPayload(variant: 3))
        XCTAssertEqual(models.map(\.name), ["default", "grok-4.7", "muse-ember-1.1"])

        let grok = try XCTUnwrap(models.first { $0.name == "grok-4.7" })
        XCTAssertEqual(grok.badges, [CursorModelPickerBadge(label: "New", variant: 1, dismissOnSelection: true)])
        XCTAssertTrue(grok.dealBadges.isEmpty)

        let muse = try XCTUnwrap(models.first { $0.name == "muse-ember-1.1" })
        XCTAssertEqual(muse.displayName, "Muse Ember 1.1")
        XCTAssertEqual(muse.dealBadges.map(\.label), ["Free until Dec 15"])

        let snapshot = CursorCatalogSnapshot.make(models: models, fetchedAt: Date(timeIntervalSince1970: 100))
        XCTAssertEqual(snapshot.activeDeals, [
            CursorModelDeal(modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15", observedAt: snapshot.fetchedAt),
        ])
    }

    func testObservedDealDoesNotRollForwardAfterExpiry() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let observed = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11))!
        let expired = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16))!
        let deal = CursorModelDeal(modelName: "model", displayName: "Model",
                                   badgeLabel: "Free until Dec 15", observedAt: observed)
        XCTAssertTrue(CursorModelDealMatcher.isActiveFreeDeal(deal, now: observed, calendar: calendar))
        XCTAssertFalse(CursorModelDealMatcher.isActiveFreeDeal(deal, now: expired, calendar: calendar))
        XCTAssertNil(CursorModelDealMatcher.earliestFreeDeadlineSeconds(in: [deal], now: expired, calendar: calendar))
    }

    func testParseStringVariantSpellings() throws {
        for spelling in ["VARIANT_SUCCESS", "SUCCESS", "3"] {
            let models = try CursorAvailableModels.parse(pickerPayload(variant: spelling))
            let muse = try XCTUnwrap(models.first { $0.name == "muse-ember-1.1" })
            XCTAssertEqual(muse.badges.first?.variant, 3, spelling)
            XCTAssertEqual(muse.dealBadges.count, 1, spelling)
        }
    }

    func testUnknownVariantStillDetectsFreeLabelAndMalformedPayloadsThrow() throws {
        let models = try CursorAvailableModels.parse(pickerPayload(variant: "VARIANT_FUTURE"))
        let muse = try XCTUnwrap(models.first { $0.name == "muse-ember-1.1" })
        XCTAssertNil(muse.badges.first?.variant)
        XCTAssertEqual(muse.dealBadges.map(\.label), ["Free until Dec 15"])

        XCTAssertThrowsError(try CursorAvailableModels.parse(data([:])))
        XCTAssertThrowsError(try CursorAvailableModels.parse(data(["models": []])))
        XCTAssertThrowsError(try CursorAvailableModels.parse(data(["models": [["clientDisplayName": "No name"]]])))
        XCTAssertThrowsError(try CursorAvailableModels.parse(Data(count: CursorAvailableModels.maxPayloadBytes + 1)))
    }

    func testFirstReadBaselinesModelsButSurfacesActiveDeal() {
        let current = [
            model("auto"),
            model("muse-ember-1.1", display: "Muse Ember 1.1", badges: [dealBadge()]),
        ]
        XCTAssertEqual(
            CursorAvailableModels.changes(previous: nil, current: current),
            [CursorCatalogChange(kind: .dealStarted, modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15")]
        )
    }

    func testChangesAgainstPreviousSnapshot() {
        let previous = CursorCatalogSnapshot.make(
            models: [model("auto"), model("muse-ember-1.1", display: "Muse Ember 1.1")],
            fetchedAt: Date(timeIntervalSince1970: 100)
        )
        let current = [
            model("auto"),
            model("muse-ember-1.1", display: "Muse Ember 1.1", badges: [dealBadge()]),
            model("new-model-1", display: "New Model 1"),
            model("hidden-one", badges: [dealBadge()], hidden: true),
        ]
        XCTAssertEqual(
            CursorAvailableModels.changes(previous: previous, current: current),
            [
                CursorCatalogChange(kind: .dealStarted, modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15"),
                CursorCatalogChange(kind: .newModel, modelName: "new-model-1", displayName: "New Model 1"),
            ]
        )
    }

    func testNoChangesWhenDealAndCatalogUnchangedOrDealEnds() {
        let withDeal = [model("muse-ember-1.1", badges: [dealBadge()])]
        let previous = CursorCatalogSnapshot.make(
            models: withDeal, fetchedAt: Date(timeIntervalSince1970: 100)
        )
        XCTAssertTrue(CursorAvailableModels.changes(previous: previous, current: withDeal).isEmpty)
        XCTAssertTrue(
            CursorAvailableModels.changes(previous: previous, current: [model("muse-ember-1.1")]).isEmpty
        )
    }

    func testNotificationBodyAndCheckInterval() {
        let changes = [
            CursorCatalogChange(kind: .dealStarted, modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15"),
            CursorCatalogChange(kind: .newModel, modelName: "new-model-1", displayName: "New Model 1"),
        ]
        XCTAssertEqual(
            CursorAvailableModels.notificationBody(for: changes),
            "Muse Ember 1.1: Free until Dec 15. New Model 1 is now in the Cursor model picker"
        )

        let now = Date(timeIntervalSince1970: 10_000)
        XCTAssertTrue(CursorAvailableModels.needsCheck(lastCheckAt: nil, now: now))
        XCTAssertFalse(CursorAvailableModels.needsCheck(
            lastCheckAt: now.addingTimeInterval(-3_599), now: now
        ))
        XCTAssertTrue(CursorAvailableModels.needsCheck(
            lastCheckAt: now.addingTimeInterval(-3_600), now: now
        ))
    }

    func testDealMatcherStripsVariantsAndAvoidsLookalikes() {
        let emberDeal = CursorModelDeal(modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15")
        let grokDeal = CursorModelDeal(modelName: "grok-4.7", displayName: "Grok 4.7", badgeLabel: "Free weekend")
        let deals = [emberDeal, grokDeal]

        XCTAssertEqual(CursorModelDealMatcher.deal(forFixtureModelName: "Grok 4.7 Extra High", in: deals), grokDeal)
        XCTAssertEqual(CursorModelDealMatcher.deal(forFixtureModelName: "Grok 4.7 Low", in: deals), grokDeal)
        XCTAssertEqual(CursorModelDealMatcher.deal(forFixtureModelName: "Muse Ember 1.1 Minimal", in: deals), emberDeal)
        XCTAssertNil(CursorModelDealMatcher.deal(forFixtureModelName: "Muse Spark 1.3 Max", in: deals))
        XCTAssertNil(CursorModelDealMatcher.deal(forFixtureModelName: "Claude Sonnet 5.5 High", in: deals))
        XCTAssertNil(CursorModelDealMatcher.deal(forFixtureModelName: "Grok 4.7 High", in: []))
    }

    func testDealScoreRangeSpansEffortVariants() {
        let grokDeal = CursorModelDeal(modelName: "grok-4.7", displayName: "Grok 4.7", badgeLabel: "Free weekend")
        let emberDeal = CursorModelDeal(modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15")
        let models = [
            CursorBenchModel(model: "Grok 4.7 Low", score: 31.5, costPerTask: 1),
            CursorBenchModel(model: "Grok 4.7 Medium", score: 38.0, costPerTask: 2),
            CursorBenchModel(model: "Grok 4.7 Extra High", score: 48.6, costPerTask: 3),
            CursorBenchModel(model: "Grok 4.6 Extra High", score: 44.3, costPerTask: 2),
            CursorBenchModel(model: "Muse Spark 1.3 Max", score: 41.9, costPerTask: 2.89),
            CursorBenchModel(model: "Muse Spark 1.3 Minimal", score: 21.3, costPerTask: 0.69),
        ]

        // Lowest effort → highest effort score for the deal's model line.
        XCTAssertEqual(
            CursorModelDealMatcher.scoreRange(for: grokDeal, in: models),
            31.5...48.6
        )
        // Ember has no benchmark variants: no range borrowed from Spark.
        XCTAssertNil(CursorModelDealMatcher.scoreRange(for: emberDeal, in: models))
        // Single matching variant collapses to a one-point range.
        XCTAssertEqual(
            CursorModelDealMatcher.scoreRange(for: grokDeal, in: [models[1]]),
            38.0...38.0
        )
        XCTAssertEqual(
            CursorModelDealMatcher.scoreRanges(for: [grokDeal, emberDeal], in: models),
            [grokDeal.signature: 31.5...48.6]
        )
    }

    func testFreeDurationTextParsesBadgeUntilDate() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 10) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
        }
        let now = date(2026, 12, 10)
        // More than 24h to the deadline: days + hours only. Day-only
        // labels end at local end-of-day (Dec 16, 00:00 for "Dec 15").
        XCTAssertEqual(
            CursorModelDealMatcher.freeDurationText(badgeLabel: "Free until Dec 15", now: now, calendar: calendar),
            "5d 14h left"
        )
        // Below 24h: hours + minutes, then minutes alone under an hour.
        XCTAssertEqual(
            CursorModelDealMatcher.freeDurationText(badgeLabel: "Free until Dec 11", now: now, calendar: calendar),
            "1d 14h left"
        )
        XCTAssertEqual(
            CursorModelDealMatcher.freeDurationText(badgeLabel: "Free until Dec 10", now: now, calendar: calendar),
            "14h left"
        )
        XCTAssertEqual(
            CursorModelDealMatcher.freeDurationText(badgeLabel: "Free until Dec 10 at 10:45 AM", now: now, calendar: calendar),
            "45m left"
        )
        // Day/month already past rolls to next year: Dec 28 → Jan 5 end-of-day.
        XCTAssertEqual(
            CursorModelDealMatcher.freeDurationText(badgeLabel: "Free until Jan 5", now: date(2026, 12, 28), calendar: calendar),
            "8d 14h left"
        )
        // Explicit year is honoured; an explicit past year gives no duration.
        XCTAssertEqual(
            CursorModelDealMatcher.freeDurationText(badgeLabel: "Free until Dec 25, 2026", now: now, calendar: calendar),
            "15d 14h left"
        )
        XCTAssertNil(
            CursorModelDealMatcher.freeDurationText(badgeLabel: "Free until Dec 9, 2026", now: now, calendar: calendar)
        )
        // Time-aware label counts down to its own time; once that time
        // has passed today there is no countdown left to show.
        XCTAssertEqual(
            CursorModelDealMatcher.freeDurationText(badgeLabel: "Free until Dec 10 at 5:00 PM", now: now, calendar: calendar),
            "7h left"
        )
        XCTAssertNil(
            CursorModelDealMatcher.freeDurationText(badgeLabel: "Free until Dec 10 at 9:00 AM", now: now, calendar: calendar)
        )
        // No recognisable date: the verbatim badge text stands alone.
        XCTAssertNil(
            CursorModelDealMatcher.freeDurationText(badgeLabel: "Free weekend", now: now, calendar: calendar)
        )
    }

    func testEarliestFreeDeadlineSecondsPicksEarliestFutureDeadline() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 10) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
        }
        let now = date(2026, 12, 10)
        func deal(_ badge: String) -> CursorModelDeal {
            CursorModelDeal(modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: badge)
        }
        // Earliest wins (Dec 12, 17:00 = 2d 7h from Dec 10, 10:00); undated and
        // explicit-past badges are ignored.
        let seconds = CursorModelDealMatcher.earliestFreeDeadlineSeconds(
            in: [
                deal("Free until Dec 15"),
                deal("Free weekend"),
                deal("Free until Dec 9, 2026"),
                deal("Free until Dec 12 at 5:00 PM"),
            ],
            now: now, calendar: calendar)
        XCTAssertEqual(seconds ?? -1, 2 * 86_400 + 7 * 3_600, accuracy: 0.001)
        // Nothing parseable in the future → no deal column.
        XCTAssertNil(CursorModelDealMatcher.earliestFreeDeadlineSeconds(
            in: [deal("Free weekend"), deal("Free until Dec 9, 2026")], now: now, calendar: calendar))
        XCTAssertNil(CursorModelDealMatcher.earliestFreeDeadlineSeconds(in: [], now: now, calendar: calendar))
    }

    func testFreeDeadlineTextNamesPreciseLocalDeadline() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 10) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
        }
        let now = date(2026, 12, 10)
        // Day-only: local end-of-day, year omitted while it matches now's.
        XCTAssertEqual(
            CursorModelDealMatcher.freeDeadlineText(badgeLabel: "Free until Dec 15", now: now, calendar: calendar),
            "Free until 15 Dec, 23:59"
        )
        XCTAssertEqual(
            CursorModelDealMatcher.freeDeadlineText(badgeLabel: "Free until Dec 25, 2026", now: now, calendar: calendar),
            "Free until 25 Dec, 23:59"
        )
        // Time-aware: the badge's own time, in 24-hour form.
        XCTAssertEqual(
            CursorModelDealMatcher.freeDeadlineText(badgeLabel: "Free until Dec 10 at 5:00 PM", now: now, calendar: calendar),
            "Free until 10 Dec, 17:00"
        )
        // Rolled into next year: the year appears.
        XCTAssertEqual(
            CursorModelDealMatcher.freeDeadlineText(badgeLabel: "Free until Jan 5", now: date(2026, 12, 28), calendar: calendar),
            "Free until 5 Jan 2027, 23:59"
        )
        // Past dates and undated badges have no precise deadline to name.
        XCTAssertNil(
            CursorModelDealMatcher.freeDeadlineText(badgeLabel: "Free until Dec 9, 2026", now: now, calendar: calendar)
        )
        XCTAssertNil(
            CursorModelDealMatcher.freeDeadlineText(badgeLabel: "Free weekend", now: now, calendar: calendar)
        )
    }

    func testFreeDealActivityHonoursBadgeExpiry() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 10) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
        }
        let dayOnly = CursorModelDeal(modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15")
        XCTAssertTrue(CursorModelDealMatcher.isActiveFreeDeal(dayOnly, now: date(2026, 12, 11), calendar: calendar))
        XCTAssertTrue(CursorModelDealMatcher.isActiveFreeDeal(dayOnly, now: date(2026, 12, 15, 23), calendar: calendar))

        let explicit = CursorModelDeal(modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15, 2026 at 5:00 PM")
        XCTAssertTrue(CursorModelDealMatcher.isActiveFreeDeal(explicit, now: date(2026, 12, 11), calendar: calendar))
        XCTAssertFalse(CursorModelDealMatcher.isActiveFreeDeal(explicit, now: date(2026, 12, 16), calendar: calendar))

        // No recognisable date: presence in the latest catalog snapshot stands.
        let undated = CursorModelDeal(modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free weekend")
        XCTAssertTrue(CursorModelDealMatcher.isActiveFreeDeal(undated, now: date(2026, 12, 11), calendar: calendar))
    }

    func testFreeDealMatchesLocalModelIDsWithoutLookalikes() {
        let ember = CursorModelDeal(modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15")
        let now = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 10))!
        XCTAssertEqual(CursorModelDealMatcher.deal(forModelID: "muse-ember-1.1", in: [ember], now: now), ember)
        XCTAssertEqual(CursorModelDealMatcher.deal(forModelID: "muse-ember-1.1-high", in: [ember], now: now), ember)
        XCTAssertNil(CursorModelDealMatcher.deal(forModelID: "muse-spark-1.3", in: [ember], now: now))
        XCTAssertNil(CursorModelDealMatcher.deal(forModelID: "gpt-5.6-terra", in: [ember], now: now))
    }

    func testPendingDealsRetryUntilNotifiedAndForgetEndedDeals() {
        let deal = CursorModelDeal(modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15")

        // Failed first delivery: still pending on the next check.
        XCTAssertEqual(
            CursorAvailableModels.pendingDeals(active: [deal], notifiedSignatures: []),
            [deal]
        )
        // Accepted delivery: no longer pending.
        XCTAssertEqual(
            CursorAvailableModels.pendingDeals(active: [deal], notifiedSignatures: [deal.signature]),
            []
        )
        // Ended deal is pruned from the notified set, so a return re-notifies.
        XCTAssertEqual(
            CursorAvailableModels.retainedNotifiedSignatures(active: [], notifiedSignatures: [deal.signature]),
            []
        )
        XCTAssertEqual(
            CursorAvailableModels.retainedNotifiedSignatures(active: [deal], notifiedSignatures: [deal.signature, "stale|gone"]),
            [deal.signature]
        )
    }

    func testUnseenDealsStayBrightUntilSeenAndForgetEndedDeals() {
        let emberDeal = CursorModelDeal(modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15")
        let grokDeal = CursorModelDeal(modelName: "grok-4.7", displayName: "Grok 4.7", badgeLabel: "Free weekend")

        // Nothing seen yet: every active deal keeps the button bright.
        XCTAssertEqual(
            CursorAvailableModels.unseenDeals(active: [emberDeal, grokDeal], seenSignatures: []),
            [emberDeal, grokDeal]
        )
        // First click marks the then-active deals seen; a later deal is unseen.
        XCTAssertEqual(
            CursorAvailableModels.unseenDeals(
                active: [emberDeal, grokDeal], seenSignatures: [emberDeal.signature]),
            [grokDeal]
        )
        XCTAssertEqual(
            CursorAvailableModels.unseenDeals(
                active: [emberDeal], seenSignatures: [emberDeal.signature]),
            []
        )
        // Ended deals are pruned, so a returning deal turns bright again.
        XCTAssertEqual(
            CursorAvailableModels.retainedSeenSignatures(active: [], seenSignatures: [emberDeal.signature]),
            []
        )
        XCTAssertEqual(
            CursorAvailableModels.retainedSeenSignatures(
                active: [emberDeal], seenSignatures: [emberDeal.signature, "stale|gone"]),
            [emberDeal.signature]
        )
    }

    func testSnapshotStoreRoundTrip() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("QuotAI-catalog-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CursorCatalogSnapshotStore(directoryURL: directory)
        XCTAssertNil(store.loadSnapshot())

        let snapshot = CursorCatalogSnapshot.make(
            models: [model("muse-ember-1.1", display: "Muse Ember 1.1", badges: [dealBadge()])],
            fetchedAt: Date(timeIntervalSince1970: 1_800_000_000)
        )
        try store.saveSnapshot(snapshot)
        XCTAssertEqual(store.loadSnapshot(), snapshot)
    }
}
