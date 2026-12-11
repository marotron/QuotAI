import XCTest
@testable import QuotAICore

final class PanelNoticeDismissalsTests: XCTestCase {
    private func discrepancy(modelIDs: [String] = ["muse-ember-1.1"]) -> CursorDiscrepancyEvent {
        CursorDiscrepancyEvent(
            kind: .unbilledActivity,
            meter: .otherModels,
            timestamp: Date(timeIntervalSince1970: 1_700_000_000),
            generationUUIDs: ["generation-1"],
            modelIDs: modelIDs
        )
    }

    func testDiscrepancySignatureIsStableAndSpecific() {
        let event = discrepancy()
        let signature = PanelNoticeDismissals.discrepancy(event)

        XCTAssertEqual(signature, PanelNoticeDismissals.discrepancy(event))
        XCTAssertNotEqual(signature, PanelNoticeDismissals.discrepancy(discrepancy(modelIDs: ["other-model"])))
        XCTAssertTrue(PanelNoticeDismissals.isDismissed(signature, dismissed: [signature]))
        XCTAssertFalse(PanelNoticeDismissals.isDismissed(signature, dismissed: []))
    }

    func testModelDealSignatureIgnoresOrderButChangesWhenADealArrives() {
        let twoDeals = PanelNoticeDismissals.modelDeals(signatures: ["b", "a"])
        XCTAssertEqual(twoDeals, PanelNoticeDismissals.modelDeals(signatures: ["a", "b"]))
        XCTAssertNotEqual(twoDeals, PanelNoticeDismissals.modelDeals(signatures: ["a"]))
    }

    func testTextNoticeFlattensNewlinesAndSeparatesKinds() {
        let blocked = PanelNoticeDismissals.textNotice(
            kind: "blocked", title: "Included usage blocked", body: "First line\nSecond line"
        )
        XCTAssertFalse(blocked.contains("\n"))
        XCTAssertNotEqual(
            blocked,
            PanelNoticeDismissals.textNotice(
                kind: "auth", title: "Included usage blocked", body: "First line Second line"
            )
        )
        XCTAssertEqual(
            PanelNoticeDismissals.midWindowReset(eventID: "reset-1"),
            PanelNoticeDismissals.midWindowReset(eventID: "reset-1")
        )
    }

    func testAddingIsIdempotent() {
        let once = PanelNoticeDismissals.adding("a", to: [])
        XCTAssertEqual(PanelNoticeDismissals.adding("a", to: once), once)
        XCTAssertEqual(PanelNoticeDismissals.adding("b", to: once), ["a", "b"])
    }
}
