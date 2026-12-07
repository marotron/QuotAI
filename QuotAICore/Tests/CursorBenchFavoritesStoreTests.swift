import XCTest
@testable import QuotAICore

final class CursorBenchFavoritesStoreTests: XCTestCase {
    func testLegacyCSVRoundTripMigratesToJSON() {
        let raw = "Haiku 5.5 High,GPT-6.1 Terra High"
        let decoded = CursorBenchFavoritesStore.decode(raw)
        XCTAssertEqual(decoded.map(\.model), ["Haiku 5.5 High", "GPT-6.1 Terra High"])
        XCTAssertTrue(decoded.allSatisfy(\.note.isEmpty))

        let encoded = CursorBenchFavoritesStore.encode(decoded)
        XCTAssertTrue(encoded.contains("\"model\""))
        XCTAssertEqual(
            CursorBenchFavoritesStore.decode(encoded).map(\.model),
            ["Haiku 5.5 High", "GPT-6.1 Terra High"]
        )
    }

    func testNoteClampAndSet() {
        XCTAssertEqual(CursorBenchFavoritesStore.clampNote("  short  "), "short")
        XCTAssertEqual(
            CursorBenchFavoritesStore.clampNote(
                String(repeating: "a", count: CursorBenchFavoritesStore.maxNoteLength + 8)
            ).count,
            CursorBenchFavoritesStore.maxNoteLength
        )

        var raw = CursorBenchFavoritesStore.toggle(model: "Haiku 5.5 High", in: "")
        raw = CursorBenchFavoritesStore.setNote(
            model: "Haiku 5.5 High",
            note: " for planning ",
            in: raw
        )
        XCTAssertEqual(CursorBenchFavoritesStore.note(for: "Haiku 5.5 High", in: raw), "for planning")
    }

    func testToggleRemove() {
        var raw = CursorBenchFavoritesStore.toggle(model: "A", in: "")
        raw = CursorBenchFavoritesStore.toggle(model: "B", in: raw)
        XCTAssertTrue(CursorBenchFavoritesStore.contains(model: "A", in: raw))
        raw = CursorBenchFavoritesStore.toggle(model: "A", in: raw)
        XCTAssertFalse(CursorBenchFavoritesStore.contains(model: "A", in: raw))
        raw = CursorBenchFavoritesStore.remove(model: "B", in: raw)
        XCTAssertEqual(CursorBenchFavoritesStore.decode(raw), [])
    }
}
