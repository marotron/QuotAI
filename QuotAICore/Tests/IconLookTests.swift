import XCTest
@testable import QuotAICore

final class IconLookTests: XCTestCase {
    func testCasesMatchSettingsPickerOrder() {
        XCTAssertEqual(
            IconLook.allCases.map(\.rawValue),
            ["bars", "rings"]
        )
    }

    func testRawValueRoundTrip() {
        for look in IconLook.allCases {
            XCTAssertEqual(IconLook(rawValue: look.rawValue), look)
        }
    }

    func testRingOnlyMenuBarFeatures() {
        XCTAssertFalse(IconLook.bars.alternatesElapsedAndRemaining)
        XCTAssertTrue(IconLook.rings.alternatesElapsedAndRemaining)
        XCTAssertFalse(IconLook.bars.usesCombinedCodexRing(whenEnabled: true))
        XCTAssertFalse(IconLook.rings.usesCombinedCodexRing(whenEnabled: false))
        XCTAssertTrue(IconLook.rings.usesCombinedCodexRing(whenEnabled: true))
    }

    func testMigrateLegacyRingsAndPreserveCursorLayout() throws {
        let name = "IconLookTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        for (oldValue, nested) in [("ringsPerQuota", false), ("ringsPaired", true), ("ringsPace", true)] {
            defaults.set(oldValue, forKey: IconLook.storageKey)
            defaults.removeObject(forKey: IconLook.nestCursorRingsKey)

            IconLook.migrateStoredPreference(in: defaults)

            XCTAssertEqual(defaults.string(forKey: IconLook.storageKey), "rings", oldValue)
            XCTAssertEqual(defaults.object(forKey: IconLook.nestCursorRingsKey) as? Bool, nested, oldValue)
        }
    }

    func testMigrationPreservesExplicitNestingAndCurrentStyle() throws {
        let name = "IconLookTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        defaults.set("ringsPaired", forKey: IconLook.storageKey)
        defaults.set(false, forKey: IconLook.nestCursorRingsKey)
        IconLook.migrateStoredPreference(in: defaults)
        XCTAssertFalse(defaults.bool(forKey: IconLook.nestCursorRingsKey))

        defaults.set("bars", forKey: IconLook.storageKey)
        defaults.set(true, forKey: IconLook.nestCursorRingsKey)
        IconLook.migrateStoredPreference(in: defaults)
        XCTAssertEqual(defaults.string(forKey: IconLook.storageKey), "bars")
        XCTAssertTrue(defaults.bool(forKey: IconLook.nestCursorRingsKey))
    }

    func testRingCenterContentCasesMatchSettingsPickerOrder() {
        XCTAssertEqual(
            RingCenterContent.allCases.map(\.rawValue),
            ["none", "remaining", "icon"]
        )
    }

    func testRingCenterContentRawValueRoundTrip() {
        for content in RingCenterContent.allCases {
            XCTAssertEqual(RingCenterContent(rawValue: content.rawValue), content)
        }
    }
}
