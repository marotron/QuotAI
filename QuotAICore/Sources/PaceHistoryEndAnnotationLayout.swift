import Foundation

/// Vertical offsets for pace-chart end Icons/Labels so nearby tips do not stack,
/// and so markers near the plot floor/ceiling stay fully inside the clipped plot.
/// Tip dots stay on true data; only annotation chrome moves (SwiftUI Y: + down).
public enum PaceHistoryEndAnnotationLayout {
    public struct End: Equatable, Sendable {
        public var id: PaceHistoryMeterId
        public var elapsedPct: Double
        public var usedPct: Double

        public init(id: PaceHistoryMeterId, elapsedPct: Double, usedPct: Double) {
            self.id = id
            self.elapsedPct = elapsedPct
            self.usedPct = usedPct
        }
    }

    /// Default gap between annotation centers in plot points (~10pt icon + breathing room).
    public static let defaultMinSeparation: Double = 16

    /// Keep annotation centers at least this far from the plot top/bottom so a ~10pt
    /// trailing icon is not clipped by Swift Charts' plot box.
    public static let defaultEdgeInset: Double = 6

    /// Prefer the trailing side, switching to the leading side if the annotation
    /// would run off the plot. Width is the measured icon and/or text width.
    public static func placeLeading(
        elapsedPct: Double,
        xDomain: ClosedRange<Double>,
        plotWidth: Double,
        annotationWidth: Double,
        gap: Double
    ) -> Bool {
        guard plotWidth > 0, xDomain.upperBound > xDomain.lowerBound else { return false }
        let fraction = (elapsedPct - xDomain.lowerBound) / (xDomain.upperBound - xDomain.lowerBound)
        let x = min(max(fraction * plotWidth, 0), plotWidth)
        return plotWidth - x < annotationWidth + gap && x > plotWidth - x
    }

    /// Returns per-meter Y offsets. Empty when there is nothing to place.
    public static func offsetsY(
        ends: [End],
        plotWidth: Double,
        plotHeight: Double,
        xDomain: ClosedRange<Double> = 0...100,
        yDomain: ClosedRange<Double> = 0...100,
        minSeparation: Double = defaultMinSeparation,
        edgeInset: Double = defaultEdgeInset
    ) -> [PaceHistoryMeterId: Double] {
        guard !ends.isEmpty, plotWidth > 0, plotHeight > 0, minSeparation > 0 else {
            return [:]
        }
        let xSpan = max(xDomain.upperBound - xDomain.lowerBound, 1e-9)
        let ySpan = max(yDomain.upperBound - yDomain.lowerBound, 1e-9)
        let lo = edgeInset > 0 ? edgeInset : 0
        let hi = edgeInset > 0 ? max(lo, plotHeight - edgeInset) : plotHeight

        struct Pt {
            var id: PaceHistoryMeterId
            var x: Double
            var y: Double
        }

        var pts = ends.map { end in
            let xFrac = (end.elapsedPct - xDomain.lowerBound) / xSpan
            let yFrac = (end.usedPct - yDomain.lowerBound) / ySpan
            return Pt(
                id: end.id,
                x: xFrac * plotWidth,
                // SVG / SwiftUI plot: used 100% at top → smaller Y.
                y: plotHeight - yFrac * plotHeight
            )
        }
        pts.sort { a, b in
            if a.y != b.y { return a.y < b.y }
            return a.id.rawValue < b.id.rawValue
        }

        // Seed inward from the clipped plot edges, then stagger.
        var offsets: [PaceHistoryMeterId: Double] = [:]
        for p in pts {
            offsets[p.id] = min(max(p.y, lo), hi) - p.y
        }

        for i in 0..<pts.count {
            for j in 0..<i {
                let dx = pts[i].x - pts[j].x
                let yi = pts[i].y + (offsets[pts[i].id] ?? 0)
                let yj = pts[j].y + (offsets[pts[j].id] ?? 0)
                let dy = yi - yj
                if hypot(dx, dy) >= minSeparation { continue }
                let need = sqrt(max(0, minSeparation * minSeparation - dx * dx))
                let pushDown = yj + need - pts[i].y
                if pts[i].y + pushDown <= hi + 1e-9 {
                    offsets[pts[i].id] = max(offsets[pts[i].id] ?? 0, pushDown)
                    continue
                }
                // Lower tip has no room — pull the upper annotation up instead.
                let pullUp = yi - need - pts[j].y
                if pts[j].y + pullUp >= lo - 1e-9 {
                    offsets[pts[j].id] = min(offsets[pts[j].id] ?? 0, pullUp)
                }
                offsets[pts[i].id] = hi - pts[i].y
            }
        }

        for p in pts {
            let center = p.y + (offsets[p.id] ?? 0)
            offsets[p.id] = min(max(center, lo), hi) - p.y
        }

        return offsets
    }
}
