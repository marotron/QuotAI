import XCTest
@testable import QuotAICore

final class PaceHistoryChartModelTests: XCTestCase {
    func testHoverMarksValuesBetweenReadingsAsEstimatedEvenAcrossLongGaps() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        func point(_ x: Double, _ y: Double, minutes: Double) -> PaceHistorySample {
            PaceHistorySample(meterId: .grok, usedPct: y, elapsedPct: x,
                              timestamp: start.addingTimeInterval(minutes * 60), periodStart: start)
        }
        let a = point(55, 44, minutes: 0)
        let b = point(57, 48, minutes: 60)
        let c = point(72, 0, minutes: 1_468)
        let readings = [a, b, c]
        XCTAssertEqual(PaceHistoryReadingPresentation.reading(readings, at: 57.1, snap: 0.2), .saved(b))
        XCTAssertEqual(PaceHistoryReadingPresentation.reading(readings, at: 56, snap: 0.2), .estimated(46))
        XCTAssertEqual(PaceHistoryReadingPresentation.reading(readings, at: 64.5, snap: 0.2), .estimated(24))
        XCTAssertNil(PaceHistoryReadingPresentation.reading(readings, at: 80, snap: 0.2))
    }

    func testZoomClipsContinuousTraceAtVisibleEdges() {
        let trace = [
            PaceHistoryChartPoint(elapsedPct: 20, usedPct: 45),
            PaceHistoryChartPoint(elapsedPct: 80, usedPct: 15)
        ]
        XCTAssertEqual(PaceHistoryChartModel.clippedPoints(trace, to: 40...60), [
            PaceHistoryChartPoint(elapsedPct: 40, usedPct: 35),
            PaceHistoryChartPoint(elapsedPct: 60, usedPct: 25)
        ])
        XCTAssertEqual(PaceHistoryChartModel.clippedPoints(trace, to: 0...20), [trace[0]])
        XCTAssertTrue(PaceHistoryChartModel.clippedPoints(trace, to: 90...100).isEmpty)
    }

    func testMarkableElapsedKeepsEveryInDomainSampleWhenSpacingIsZero() {
        let samples = [38.0, 40.0, 41.5, 43.0, 45.0, 52.0]
        XCTAssertEqual(
            PaceHistoryChartModel.markableElapsedPercents(
                samples: samples, domain: 40...45, spacing: 0
            ),
            [40.0, 41.5, 43.0, 45.0]
        )
    }

    func testMarkableElapsedHonorsSpacingAndAlwaysKeepsDomainEnds() {
        let samples = Array(stride(from: 0.0, through: 100.0, by: 0.5))
        let marked = PaceHistoryChartModel.markableElapsedPercents(
            samples: samples, domain: 0...100, spacing: 5
        )
        XCTAssertTrue(marked.contains(0))
        XCTAssertTrue(marked.contains(100))
        XCTAssertFalse(marked.contains(0.5))
        XCTAssertTrue(marked.contains(5))
        XCTAssertEqual(marked.count, 21)
    }

    func testReadingMarkSpacingMatchesFivePlotPoints() {
        XCTAssertEqual(
            PaceHistoryChartModel.readingMarkSpacing(domain: 0...100, plotWidth: 414),
            100 * 5 / 414,
            accuracy: 1e-9
        )
        XCTAssertEqual(
            PaceHistoryChartModel.readingMarkSpacing(domain: 20...45, plotWidth: 414),
            25 * 5 / 414,
            accuracy: 1e-9
        )
    }

    func testDenseZoomWindowDoesNotMarkEverySampleAtPlotSpacing() {
        // Live Cursor history can put hundreds of readings in a ×3 window; marking
        // each one (×4 PointMarks historically) beach-balled brush select.
        let samples = Array(stride(from: 15.0, through: 46.0, by: 0.04))
        let domain = 15.0...46.0
        let spacing = PaceHistoryChartModel.readingMarkSpacing(domain: domain, plotWidth: 414)
        let marked = PaceHistoryChartModel.markableElapsedPercents(
            samples: samples, domain: domain, spacing: spacing
        )
        XCTAssertGreaterThan(samples.count, 700)
        XCTAssertLessThan(marked.count, 100)
        XCTAssertTrue(marked.contains(15))
        XCTAssertTrue(marked.contains(46))
    }

    func testMarkablePointsKeepLocalExtremaEvenWhenSpacingWouldSkipThem() {
        // Spaced picks would keep 0, 40, 80 — omitting the peak at 20 and valley at 60
        // that give the polyline its shape (overview discs then floated under the hump).
        let points: [(elapsed: Double, used: Double)] = [
            (0, 10), (20, 50), (40, 12), (60, 5), (80, 18)
        ]
        let marked = PaceHistoryChartModel.markableElapsedPercents(
            points: points, domain: 0...80, spacing: 40, includeExtrema: true
        )
        XCTAssertEqual(marked, [0, 20, 40, 60, 80])
        let spacedOnly = PaceHistoryChartModel.markableElapsedPercents(
            points: points, domain: 0...80, spacing: 40, includeExtrema: false
        )
        XCTAssertEqual(spacedOnly, [0, 40, 80])
    }

    func testOverBoundaryUsesPaceAlertBands() {
        let thresholds = PaceAlertThresholds.default
        let points = PaceHistoryChartModel.overBoundary(thresholds: thresholds)
        XCTAssertFalse(points.isEmpty)
        XCTAssertEqual(points.first?.elapsedPct ?? -1, 0, accuracy: 0.001)

        let mid = points.first { abs($0.elapsedPct - 10) < 0.5 }
        XCTAssertNotNil(mid)
        let expected = PaceAlertBands.overUsed(atElapsed: 0.10, thresholds: thresholds) * 100
        XCTAssertEqual(mid!.usedPct, expected, accuracy: 0.05)
    }

    func testUnderBoundaryStartsAtUnderAfter() {
        let thresholds = PaceAlertThresholds.default
        let points = PaceHistoryChartModel.underBoundary(thresholds: thresholds)
        XCTAssertFalse(points.isEmpty)
        XCTAssertEqual(points.first?.elapsedPct ?? -1, thresholds.underAfterPct, accuracy: 0.001)
        XCTAssertEqual(points.first?.usedPct ?? -1, 0, accuracy: 0.05)
    }

    func testVisibleLayersPassesFilterSet() {
        let filters: Set<PaceHistoryChartLayer> = [.names, .even]
        XCTAssertEqual(PaceHistoryChartModel.visibleLayers(from: filters), filters)
    }

    func testLayerCasesIncludeBothAdvancedGroups() {
        XCTAssertEqual(
            Set(PaceHistoryChartLayer.allCases),
            [.over, .under, .even, .names, .icons, .readings, .disc, .codexWindows, .quotaResets]
        )
        XCTAssertEqual(PaceHistoryChartLayer.readings.rawValue, "readings")
        XCTAssertEqual(PaceHistoryChartLayer.defaultHiddenLayersRaw, "readings")
        XCTAssertEqual(PaceHistoryChartLayer.disc.rawValue, "disc")
        XCTAssertEqual(PaceHistoryChartLayer.codexWindows.rawValue, "codexWindows")
        XCTAssertEqual(PaceHistoryChartLayer.quotaResets.rawValue, "quotaResets")
    }
}

final class PaceHistoryChartZoomTests: XCTestCase {
    func testConstants() {
        XCTAssertEqual(PaceHistoryChartZoom.maxZoom, 10, accuracy: 0.001)
        XCTAssertEqual(PaceHistoryChartZoom.minSpan, 10, accuracy: 0.001)
        XCTAssertEqual(PaceHistoryChartZoom.fullDomain, 0...100)
    }

    func testValidSelectionRequiresMinSpan() {
        XCTAssertTrue(PaceHistoryChartZoom.isValidSelection(span: 10))
        XCTAssertTrue(PaceHistoryChartZoom.isValidSelection(span: 25))
        XCTAssertFalse(PaceHistoryChartZoom.isValidSelection(span: 9.9))
        XCTAssertFalse(PaceHistoryChartZoom.isValidSelection(span: 0))
    }

    func testZoomFactorIsHundredOverSpan() {
        XCTAssertEqual(PaceHistoryChartZoom.zoomFactor(0...100), 1, accuracy: 0.001)
        XCTAssertEqual(PaceHistoryChartZoom.zoomFactor(40...50), 10, accuracy: 0.001)
        XCTAssertEqual(PaceHistoryChartZoom.zoomFactor(20...70), 2, accuracy: 0.001)
    }

    func testClampShiftsOverhangWhilePreservingSpan() {
        // Prototype clampDomain: shift into 0…100 without shrinking a valid span.
        XCTAssertEqual(PaceHistoryChartZoom.clamp((-5)...40), 0...45)
        XCTAssertEqual(PaceHistoryChartZoom.clamp(70...110), 60...100)
    }

    func testClampExpandsTightSpanToMinSpanAtMidpoint() {
        let clamped = PaceHistoryChartZoom.clamp(48...52)
        XCTAssertEqual(clamped.lowerBound, 45, accuracy: 0.001)
        XCTAssertEqual(clamped.upperBound, 55, accuracy: 0.001)
    }

    func testClampNestedCapPinsAtLeftEdge() {
        let clamped = PaceHistoryChartZoom.clamp((-2)...5)
        XCTAssertEqual(clamped, 0...10)
    }

    func testClampNestedCapPinsAtRightEdge() {
        let clamped = PaceHistoryChartZoom.clamp(96...105)
        XCTAssertEqual(clamped, 90...100)
    }

    func testIsZoomed() {
        XCTAssertFalse(PaceHistoryChartZoom.isZoomed(0...100))
        XCTAssertTrue(PaceHistoryChartZoom.isZoomed(10...90))
        XCTAssertTrue(PaceHistoryChartZoom.isZoomed(0...50))
    }

    func testFullDomainAxisTicksUseLabelHacks() {
        XCTAssertEqual(
            PaceHistoryChartZoom.xAxisTickValues(domain: 0...100),
            [0, 25, 50, 75, 83.5, 87.5]
        )
    }

    func testZoomedAxisTicksUseNiceSteps() {
        XCTAssertEqual(
            PaceHistoryChartZoom.xAxisTickValues(domain: 40...50),
            [40, 42, 44, 46, 48, 50]
        )
        XCTAssertEqual(
            PaceHistoryChartZoom.xAxisTickValues(domain: 20...40),
            [20, 25, 30, 35, 40]
        )
        XCTAssertEqual(
            PaceHistoryChartZoom.xAxisTickValues(domain: 10...50),
            [10, 20, 30, 40, 50]
        )
        XCTAssertEqual(
            PaceHistoryChartZoom.xAxisTickValues(domain: 0...60),
            [0, 25, 50]
        )
    }
}

final class PaceHistoryInterpolationTests: XCTestCase {
    func testInterpolatesBetweenPoints() {
        let samples = [
            PaceHistoryChartPoint(elapsedPct: 10, usedPct: 20),
            PaceHistoryChartPoint(elapsedPct: 30, usedPct: 40),
        ]
        let mid = PaceHistoryInterpolation.usedPct(samples: samples, atElapsed: 20)
        XCTAssertEqual(mid ?? -1, 30, accuracy: 0.001)
    }

    func testNilOutsideSpan() {
        let samples = [
            PaceHistoryChartPoint(elapsedPct: 10, usedPct: 20),
            PaceHistoryChartPoint(elapsedPct: 30, usedPct: 40),
        ]
        XCTAssertNil(PaceHistoryInterpolation.usedPct(samples: samples, atElapsed: 5))
        XCTAssertNil(PaceHistoryInterpolation.usedPct(samples: samples, atElapsed: 35))
    }

    func testEmptySeries() {
        XCTAssertNil(PaceHistoryInterpolation.usedPct(samples: [], atElapsed: 10))
    }

    func testExactVertex() {
        let samples = [
            PaceHistoryChartPoint(elapsedPct: 10, usedPct: 20),
            PaceHistoryChartPoint(elapsedPct: 30, usedPct: 40),
        ]
        XCTAssertEqual(
            PaceHistoryInterpolation.usedPct(samples: samples, atElapsed: 10) ?? -1,
            20,
            accuracy: 0.001
        )
    }
}
