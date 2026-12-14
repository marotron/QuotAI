import XCTest
@testable import QuotAICore

final class MenuBarTextSizeTests: XCTestCase {
    func testCasesMatchSettingsPickerOrder() {
        XCTAssertEqual(
            MenuBarTextSize.allCases.map(\.rawValue),
            ["small", "large"]
        )
    }

    func testPointSizes() {
        XCTAssertEqual(MenuBarTextSize.small.pointSize, 10)
        XCTAssertEqual(MenuBarTextSize.large.pointSize, 12)
    }

    func testRawValueRoundTrip() {
        for size in MenuBarTextSize.allCases {
            XCTAssertEqual(MenuBarTextSize(rawValue: size.rawValue), size)
        }
    }

    func testStorageKey() {
        XCTAssertEqual(MenuBarTextSize.storageKey, "menuBarTextSize")
    }
}
