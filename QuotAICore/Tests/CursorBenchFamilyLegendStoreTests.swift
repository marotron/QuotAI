import XCTest
@testable import QuotAICore

final class CursorBenchFamilyLegendStoreTests: XCTestCase {
    func testEncodeDecodeRoundTripKeepsConnectAndOff() {
        let modes: [CursorBenchModelFamily: CursorBenchLegendMode] = [.claude: .connect, .meta: .off]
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
