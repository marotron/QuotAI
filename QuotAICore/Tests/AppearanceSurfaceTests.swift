import AppKit
import SwiftUI
import XCTest

@MainActor
final class AppearanceSurfaceTests: XCTestCase {
    func testSolidSurfacesHideTheBackdropInBothAppearances() throws {
        let suite = "AppearanceSurfaceTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertFalse(defaults.bool(forKey: AppearancePreferences.reduceTransparencyKey))
        defaults.set(true, forKey: AppearancePreferences.reduceTransparencyKey)
        XCTAssertTrue(try XCTUnwrap(UserDefaults(suiteName: suite))
            .bool(forKey: AppearancePreferences.reduceTransparencyKey))

        for scheme in [ColorScheme.light, .dark] {
            for surface in [Surface.window, .menu, .tip, .glassTip] {
                let red = try pixel(surface, scheme: scheme, backdrop: .red, defaults: defaults)
                let blue = try pixel(surface, scheme: scheme, backdrop: .blue, defaults: defaults)
                XCTAssertEqual(red.redComponent, blue.redComponent, accuracy: 0.01)
                XCTAssertEqual(red.greenComponent, blue.greenComponent, accuracy: 0.01)
                XCTAssertEqual(red.blueComponent, blue.blueComponent, accuracy: 0.01)
                XCTAssertEqual(red.alphaComponent, 1, accuracy: 0.01)
            }
        }

        let light = try pixel(.menu, scheme: .light, backdrop: .red, defaults: defaults)
        let dark = try pixel(.menu, scheme: .dark, backdrop: .red, defaults: defaults)
        XCTAssertGreaterThan(light.redComponent - dark.redComponent, 0.5)

        defaults.set(false, forKey: AppearancePreferences.reduceTransparencyKey)
        let red = try pixel(.window, scheme: .light, backdrop: .red, defaults: defaults)
        let blue = try pixel(.window, scheme: .light, backdrop: .blue, defaults: defaults)
        XCTAssertGreaterThan(abs(red.redComponent - blue.redComponent), 0.5)
    }

    private enum Surface: CaseIterable {
        case window, menu, tip, glassTip
    }

    private func pixel(
        _ surface: Surface, scheme: ColorScheme, backdrop: Color, defaults: UserDefaults
    ) throws -> NSColor {
        let content = Color.clear.frame(width: 40, height: 40)
        let view: AnyView
        switch surface {
        case .window:
            view = AnyView(content.modifier(QuotAIWindowSurface()))
        case .menu:
            view = AnyView(content.modifier(QuotAIMenuSurface(cornerRadius: 12)))
        case .tip:
            view = AnyView(content.modifier(QuotAITipSurface()))
        case .glassTip:
            view = AnyView(content.modifier(QuotAITipSurface(usesGlass: true)))
        }
        let renderer = ImageRenderer(content: view.background(backdrop)
            .environment(\.colorScheme, scheme)
            .defaultAppStorage(defaults))
        let image = try XCTUnwrap(renderer.nsImage)
        let data = try XCTUnwrap(image.tiffRepresentation)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: data))
        return try XCTUnwrap(bitmap.colorAt(x: bitmap.pixelsWide / 2, y: bitmap.pixelsHigh / 2)?
            .usingColorSpace(.deviceRGB))
    }
}
