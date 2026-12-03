import Foundation

/// Toggleable corridor / reference layers on the pace history chart.
public enum PaceHistoryChartLayer: String, CaseIterable, Hashable, Sendable {
    case over
    case under
    case even
    case names
    case icons
    /// Saved-reading marks along each quota series (end tips stay separate).
    case readings
    /// Discrepancy, Codex window, and mid-window reset bands are independent legend layers.
    case disc
    case codexWindows
    case quotaResets

    /// `paceHistoryHiddenLayers` AppStorage default: Readings off until the legend chip is turned on.
    public static let defaultHiddenLayersRaw = "readings"
}

/// One point on the used % × elapsed % plane (both 0…100).
public struct PaceHistoryChartPoint: Equatable, Sendable {
    public var elapsedPct: Double
    public var usedPct: Double

    public init(elapsedPct: Double, usedPct: Double) {
        self.elapsedPct = elapsedPct
        self.usedPct = usedPct
    }
}

/// Pure geometry for panel chart corridors (SwiftUI stays dumb).
public enum PaceHistoryChartModel {
    public static let defaultStride: Double = 0.02

    /// Elapsed fraction samples 0…1 inclusive, with optional endpoint inserts for corridor starts.
    public static func elapsedSamples(
        stride step: Double = defaultStride,
        extra: [Double] = []
    ) -> [Double] {
        var pts = Array(stride(from: 0.0, through: 1.0, by: step))
        for t in extra where t >= 0 && t <= 1 {
            if !pts.contains(where: { abs($0 - t) < 1e-9 }) {
                pts.append(t)
            }
        }
        return pts.sorted()
    }

    /// Over-alert boundary (used %) for each elapsed sample ≤ `overEmptyBefore`.
    public static func overBoundary(
        thresholds: PaceAlertThresholds,
        stride step: Double = defaultStride
    ) -> [PaceHistoryChartPoint] {
        let b = thresholds.overEmptyBeforePct / 100
        let samples = elapsedSamples(stride: step, extra: [b]).filter { $0 <= b + 1e-12 }
        return samples.map { t in
            PaceHistoryChartPoint(
                elapsedPct: t * 100,
                usedPct: clampPct(PaceAlertBands.overUsed(atElapsed: t, thresholds: thresholds) * 100)
            )
        }
    }

    /// Under-alert boundary (used %) for each elapsed sample ≥ `underAfter`.
    public static func underBoundary(
        thresholds: PaceAlertThresholds,
        stride step: Double = defaultStride
    ) -> [PaceHistoryChartPoint] {
        let c = thresholds.underAfterPct / 100
        let samples = elapsedSamples(stride: step, extra: [c]).filter { $0 >= c - 1e-12 }
        return samples.map { t in
            let used: Double
            if t < c {
                used = 0
            } else {
                used = clampPct(PaceAlertBands.underUsed(atElapsed: t, thresholds: thresholds) * 100)
            }
            return PaceHistoryChartPoint(elapsedPct: t * 100, usedPct: used)
        }
    }

    public static func evenPaceDiagonal(stride step: Double = defaultStride) -> [PaceHistoryChartPoint] {
        elapsedSamples(stride: step).map { t in
            PaceHistoryChartPoint(elapsedPct: t * 100, usedPct: t * 100)
        }
    }

    /// Keep the portion inside the visible elapsed range, adding intersections at its edges.
    /// Used for tests and callers that need a hard clip; chart drawing leaves Charts to
    /// clip marks to the plot box.
    public static func clippedPoints(
        _ points: [PaceHistoryChartPoint], to domain: ClosedRange<Double>
    ) -> [PaceHistoryChartPoint] {
        var visible = points.filter { domain.contains($0.elapsedPct) }
        func intersection(at x: Double) -> PaceHistoryChartPoint? {
            guard points.first.map({ $0.elapsedPct < x }) == true,
                  points.last.map({ $0.elapsedPct > x }) == true,
                  let used = PaceHistoryInterpolation.usedPct(samples: points, atElapsed: x) else { return nil }
            return PaceHistoryChartPoint(elapsedPct: x, usedPct: used)
        }
        if visible.first?.elapsedPct != domain.lowerBound,
           let first = intersection(at: domain.lowerBound) {
            visible.insert(first, at: 0)
        }
        if visible.last?.elapsedPct != domain.upperBound,
           let last = intersection(at: domain.upperBound) {
            visible.append(last)
        }
        return visible
    }

    /// Elapsed-% spacing that keeps reading marks about `pointsPerMark` apart in plot space.
    ///
    /// Used for both overview and zoom so dense history cannot fan out thousands of
    /// `PointMark`s (that hung Charts / the panel during brush select).
    public static func readingMarkSpacing(
        domain: ClosedRange<Double>,
        plotWidth: Double,
        pointsPerMark: Double = 5
    ) -> Double {
        guard plotWidth > 0, pointsPerMark > 0 else { return 0 }
        return (domain.upperBound - domain.lowerBound) * pointsPerMark / plotWidth
    }

    /// Elapsed % values that should receive a reading mark.
    ///
    /// - Always restricted to `domain` (context samples outside the zoom window stay unmarked).
    /// - `spacing == 0` keeps every in-domain sample.
    /// - `spacing > 0` keeps the first in-domain sample, then samples at least `spacing` apart,
    ///   and always the last in-domain sample.
    public static func markableElapsedPercents(
        samples: [Double],
        domain: ClosedRange<Double>,
        spacing: Double
    ) -> Set<Double> {
        markableElapsedPercents(
            points: samples.map { (elapsed: $0, used: 0) },
            domain: domain,
            spacing: spacing,
            includeExtrema: false
        )
    }

    /// Reading-mark X values from trajectory points.
    ///
    /// Same spacing rules as `markableElapsedPercents(samples:domain:spacing:)`. When
    /// `includeExtrema` is true, every strict local peak/valley stays marked so a spaced
    /// subset cannot hide the vertices that give the polyline its shape (those unmarked
    /// peaks made overview `.monotone` traces look like they floated above the discs).
    public static func markableElapsedPercents(
        points: [(elapsed: Double, used: Double)],
        domain: ClosedRange<Double>,
        spacing: Double,
        includeExtrema: Bool = true
    ) -> Set<Double> {
        let inDomain = points.filter { domain.contains($0.elapsed) }
        guard let first = inDomain.first, let last = inDomain.last else { return [] }
        var kept: Set<Double>
        if spacing <= 0 {
            kept = Set(inDomain.map(\.elapsed))
        } else {
            var spaced: [Double] = [first.elapsed]
            var lastKept = first.elapsed
            for point in inDomain.dropFirst() {
                if point.elapsed - lastKept >= spacing || point.elapsed == last.elapsed {
                    spaced.append(point.elapsed)
                    lastKept = point.elapsed
                }
            }
            if spaced.last != last.elapsed {
                spaced.append(last.elapsed)
            }
            kept = Set(spaced)
        }
        if includeExtrema, inDomain.count >= 3 {
            for index in 1..<(inDomain.count - 1) {
                let prev = inDomain[index - 1].used
                let used = inDomain[index].used
                let next = inDomain[index + 1].used
                if (used > prev && used > next) || (used < prev && used < next) {
                    kept.insert(inDomain[index].elapsed)
                }
            }
        }
        return kept
    }

    /// Layers that should paint given the legend filter set (empty → none).
    public static func visibleLayers(from filters: Set<PaceHistoryChartLayer>) -> Set<PaceHistoryChartLayer> {
        filters
    }

    private static func clampPct(_ value: Double) -> Double {
        min(max(value, 0), 100)
    }
}

/// Hover tip interpolation — matches prototype `interpolateUsed`.
public enum PaceHistoryInterpolation {
    /// Linear interpolate used % at `elapsedPct` along sorted series points.
    /// Returns `nil` when outside the series span or the series is empty.
    public static func usedPct(
        samples: [PaceHistoryChartPoint],
        atElapsed elapsedPct: Double
    ) -> Double? {
        guard !samples.isEmpty else { return nil }
        let first = samples[0].elapsedPct
        let last = samples[samples.count - 1].elapsedPct
        if elapsedPct < first || elapsedPct > last { return nil }
        if samples.count == 1 { return samples[0].usedPct }

        for i in 0..<(samples.count - 1) {
            let e0 = samples[i].elapsedPct
            let u0 = samples[i].usedPct
            let e1 = samples[i + 1].elapsedPct
            let u1 = samples[i + 1].usedPct
            if elapsedPct >= e0 && elapsedPct <= e1 {
                if e1 == e0 { return u0 }
                let t = (elapsedPct - e0) / (e1 - e0)
                return u0 + t * (u1 - u0)
            }
        }
        return samples[samples.count - 1].usedPct
    }
}

/// Classifies a plotted reading or linear estimate at the pointer.
public enum PaceHistoryReadingPresentation {
    public enum Reading: Equatable {
        case saved(PaceHistorySample)
        case estimated(Double)
    }

    public static func reading(
        _ samples: [PaceHistorySample], at elapsed: Double, snap: Double
    ) -> Reading? {
        let right = samples.firstIndex { $0.elapsedPct >= elapsed } ?? samples.endIndex
        let neighbors = [right, right - 1].filter { samples.indices.contains($0) }.map { samples[$0] }
        if let nearest = neighbors.min(by: { abs($0.elapsedPct - elapsed) < abs($1.elapsedPct - elapsed) }),
           abs(nearest.elapsedPct - elapsed) <= snap {
            return .saved(nearest)
        }
        guard right > 0, right < samples.count else { return nil }
        let before = samples[right - 1]
        let after = samples[right]
        let fraction = (elapsed - before.elapsedPct) / (after.elapsedPct - before.elapsedPct)
        return .estimated(before.usedPct + fraction * (after.usedPct - before.usedPct))
    }
}
