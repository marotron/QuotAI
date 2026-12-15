import XCTest
@testable import QuotAICore

final class CursorBenchFamilyLegendStoreTests: XCTestCase {
    func testEncodeDecodeRoundTripKeepsConnectHideAndOff() {
        let modes: [CursorBenchModelFamily: CursorBenchLegendMode] = [.claude: .connect, .gpt: .hide, .meta: .off]
        let raw = CursorBenchFamilyLegendStore.encode(modes)
        XCTAssertEqual(CursorBenchFamilyLegendStore.decode(raw), modes)
    }

    func testEmptyStateEncodesToEmptyAndDecodesToShowForAll() {
        XCTAssertEqual(CursorBenchFamilyLegendStore.encode([:]), "")
        XCTAssertEqual(CursorBenchFamilyLegendStore.decode(""), [:])
    }

    func testUnknownFamilyAndMalformedPayloadFallBackToShow() {
        XCTAssertEqual(
            CursorBenchFamilyLegendStore.decode(#"{"nope":"off","gpt":"connect"}"#),
            [.gpt: .connect]
        )
        XCTAssertEqual(CursorBenchFamilyLegendStore.decode("not json"), [:])
    }
}
