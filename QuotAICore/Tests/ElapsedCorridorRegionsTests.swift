import XCTest
@testable import QuotAICore

final class ElapsedCorridorRegionsTests: XCTestCase {
    private let thresholds = PaceAlertThresholds.gate0Linear

    func testLateElapsedPutsUnderOnLeft() {
        // Vertical slice at late elapsed: low used % → under (left of bar).
        // At t=0.80, under line ≈ 70% used; quiet sits between under and over.
        let left = ElapsedCorridorRegions.displayKind(
            atBarFraction: 0.05,
            elapsedFraction: 0.80,
            thresholds: thresholds
        )
        let mid = ElapsedCorridorRegions.displayKind(
            atBarFraction: 0.78,
            elapsedFraction: 0.80,
            thresholds: thresholds
        )
        XCTAssertEqual(left, .under)
        XCTAssertEqual(mid, .quiet)
    }

    func testLateElapsedPutsOverOnRight() {
        // Same late slice: high used % → over (right of bar).
        let right = ElapsedCorridorRegions.displayKind(
            atBarFraction: 0.95,
            elapsedFraction: 0.80,
            thresholds: thresholds
        )
        XCTAssertEqual(right, .over)
    }

    func testEarlyElapsedHasNoUnderZone() {
        // Before underAfter, a vertical slice has no under band — left is quiet.
        let left = ElapsedCorridorRegions.displayKind(
            atBarFraction: 0.05,
            elapsedFraction: 0.10,
            thresholds: thresholds
        )
        let right = ElapsedCorridorRegions.displayKind(
            atBarFraction: 0.90,
            elapsedFraction: 0.10,
            thresholds: thresholds
        )
        XCTAssertEqual(left, .quiet)
        XCTAssertEqual(right, .over)
    }

    func testExhaustedOnlyAtFullUsed() {
        let almost = ElapsedCorridorRegions.displayKind(
            atBarFraction: 0.99,
            elapsedFraction: 0.50,
            thresholds: thresholds
        )
        let full = ElapsedCorridorRegions.displayKind(
            atBarFraction: 1.0,
            elapsedFraction: 0.50,
            thresholds: thresholds
        )
        XCTAssertEqual(almost, .over)
        XCTAssertEqual(full, .exhausted)
    }

    func testRunsOrderUnderQuietOverAtLateElapsed() {
        let runs = ElapsedCorridorRegions.runs(
            elapsedFraction: 0.80,
            thresholds: thresholds
        )
        let kinds = runs.map(\.kind)
        XCTAssertTrue(kinds.contains(.under))
        XCTAssertTrue(kinds.contains(.quiet))
        XCTAssertTrue(kinds.contains(.over))
        XCTAssertEqual(runs.first?.kind, .under)
        XCTAssertEqual(runs.last?.kind == .exhausted ? runs.dropLast().last?.kind : runs.last?.kind, .over)
    }

    func testSeverityOrder() {
        XCTAssertLessThan(
            ElapsedCorridorRegions.severity(.quiet),
            ElapsedCorridorRegions.severity(.under)
        )
        XCTAssertLessThan(
            ElapsedCorridorRegions.severity(.under),
            ElapsedCorridorRegions.severity(.over)
        )
        XCTAssertLessThan(
            ElapsedCorridorRegions.severity(.over),
            ElapsedCorridorRegions.severity(.exhausted)
        )
    }

    func testBordersAtLateElapsedIncludeUnderOverExhausted() {
        let borders = ElapsedCorridorRegions.borders(
            elapsedFraction: 0.80,
            thresholds: thresholds
        )
        let kinds = borders.map(\.kind)
        XCTAssertTrue(kinds.contains(.under))
        XCTAssertTrue(kinds.contains(.over))
        XCTAssertEqual(borders.last?.kind, .exhausted)
        XCTAssertEqual(borders.last?.usedFraction ?? 0, 1, accuracy: 1e-9)
        if let under = borders.first(where: { $0.kind == .under }) {
            XCTAssertGreaterThan(under.usedFraction, 0)
            XCTAssertLessThan(under.usedFraction, 1)
        }
        if let over = borders.first(where: { $0.kind == .over }) {
            XCTAssertGreaterThan(over.usedFraction, 0)
            XCTAssertLessThan(over.usedFraction, 1)
        }
    }

    func testBordersEarlyElapsedOmitUnder() {
        let borders = ElapsedCorridorRegions.borders(
            elapsedFraction: 0.10,
            thresholds: thresholds
        )
        XCTAssertFalse(borders.contains { $0.kind == .under })
        XCTAssertTrue(borders.contains { $0.kind == .over })
        XCTAssertEqual(borders.last?.kind, .exhausted)
    }

    func testGradientStopsBlendInsideSegment() {
        let runs = ElapsedCorridorRegions.runs(
            elapsedFraction: 0.80,
            thresholds: thresholds
        )
        guard runs.count >= 2 else {
            XCTFail("expected multiple runs for late elapsed")
            return
        }
        let boundary = runs[0].end
        let start = max(0, boundary - 0.05)
        let end = min(1, boundary + 0.05)
        let stops = ElapsedCorridorRegions.gradientStops(
            segmentStart: start,
            segmentEnd: end,
            runs: runs
        )
        XCTAssertGreaterThanOrEqual(stops.count, 2)
        XCTAssertEqual(stops.first?.location ?? -1, 0, accuracy: 1e-9)
        XCTAssertEqual(stops.last?.location ?? -1, 1, accuracy: 1e-9)
        let kinds = Set(stops.map(\.kind))
        XCTAssertGreaterThanOrEqual(kinds.count, 2)
    }
}
