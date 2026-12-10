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
            CursorModelDeal(modelName: "muse-ember-1.1", displayName: "Muse Ember 1.1", badgeLabel: "Free until Dec 15"),
        ])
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
