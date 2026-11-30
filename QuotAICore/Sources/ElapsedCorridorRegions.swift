import Foundation

/// One contiguous corridor kind along the Cards elapsed bar (0…1 display space).
public struct ElapsedCorridorRegionRun: Equatable, Sendable {
    public var kind: PaceAlertKind
    public var start: Double
    public var end: Double

    public init(kind: PaceAlertKind, start: Double, end: Double) {
        self.kind = kind
        self.start = start
        self.end = end
    }
}

/// Gradient stop inside one segment, `location` in 0…1 of that segment.
public struct ElapsedCorridorGradientStop: Equatable, Sendable {
    public var location: Double
    public var kind: PaceAlertKind

    public init(location: Double, kind: PaceAlertKind) {
        self.location = location
        self.kind = kind
    }
}

/// Vertical tick at a corridor used-% border for the current elapsed.
public struct ElapsedCorridorBorder: Equatable, Sendable {
    public var kind: PaceAlertKind
    /// Used fraction 0…1 along the bar (left → right).
    public var usedFraction: Double

    public init(kind: PaceAlertKind, usedFraction: Double) {
        self.kind = kind
        self.usedFraction = usedFraction
    }
}

/// Cards elapsed-bar corridor map: vertical 1D slice of `PaceAlertBands` at the
/// window’s current elapsed. Bar position = used % (left 0% → right 100%).
public enum ElapsedCorridorRegions {
    /// Soft crossfade width as a fraction of one segment.
    public static let blendFractionOfSegment: Double = 0.08

    /// Not-yet-elapsed track mixes this much corridor hue into the empty track (0…1).
    public static let washMix: Double = 0.22

    /// Bar position `s` (0…1 left→right) is used fraction; kind is the corridor
    /// status for that used % at the window’s current elapsed.
    public static func displayKind(
        atBarFraction s: Double,
        elapsedFraction: Double,
        thresholds: PaceAlertThresholds
    ) -> PaceAlertKind {
        let usedPct = min(max(s, 0), 1) * 100
        return PaceAlertBands.evaluate(
            percentUsed: usedPct,
            elapsedFraction: elapsedFraction,
            thresholds: thresholds,
            smart: true
        )
    }

    public static func severity(_ kind: PaceAlertKind) -> Int {
        switch kind {
        case .quiet: return 0
        case .under: return 1
        case .over: return 2
        case .exhausted: return 3
        }
    }

    /// Under / over / exhausted (100%) borders at the current elapsed, as used fractions.
    public static func borders(
        elapsedFraction: Double,
        thresholds: PaceAlertThresholds
    ) -> [ElapsedCorridorBorder] {
        let t = min(max(elapsedFraction, 1e-6), 1)
        var out: [ElapsedCorridorBorder] = []
        if t > thresholds.underAfterPct / 100 {
            let u = min(max(PaceAlertBands.underUsed(atElapsed: t, thresholds: thresholds), 0), 1)
            if u > 0, u < 1 {
                out.append(ElapsedCorridorBorder(kind: .under, usedFraction: u))
            }
        }
        let o = min(max(PaceAlertBands.overUsed(atElapsed: t, thresholds: thresholds), 0), 1)
        if o > 0, o < 1 {
            out.append(ElapsedCorridorBorder(kind: .over, usedFraction: o))
        }
        out.append(ElapsedCorridorBorder(kind: .exhausted, usedFraction: 1))
        return out
    }

    public static func runs(
        elapsedFraction: Double,
        thresholds: PaceAlertThresholds,
        sampleCount: Int = 400
    ) -> [ElapsedCorridorRegionRun] {
        let steps = max(sampleCount, 2)
        var runs: [ElapsedCorridorRegionRun] = []
        for i in 0...steps {
            let s = Double(i) / Double(steps)
            let kind = displayKind(
                atBarFraction: s,
                elapsedFraction: elapsedFraction,
                thresholds: thresholds
            )
            if var last = runs.last, last.kind == kind {
                last.end = s
                runs[runs.count - 1] = last
            } else {
                runs.append(ElapsedCorridorRegionRun(kind: kind, start: s, end: s))
            }
        }
        return runs
    }

    /// Soft-blended gradient stops for segment `[segmentStart, segmentEnd]` in bar space.
    public static func gradientStops(
        segmentStart: Double,
        segmentEnd: Double,
        runs: [ElapsedCorridorRegionRun],
        blendFraction: Double = blendFractionOfSegment
    ) -> [ElapsedCorridorGradientStop] {
        let width = max(segmentEnd - segmentStart, 1e-9)
        let soft = blendFraction * width
        let local = runs.filter { $0.end >= segmentStart && $0.start <= segmentEnd }
        guard let first = local.first, let last = local.last else {
            return [
                ElapsedCorridorGradientStop(location: 0, kind: .quiet),
                ElapsedCorridorGradientStop(location: 1, kind: .quiet)
            ]
        }

        var stops: [ElapsedCorridorGradientStop] = []
        func push(_ tAbs: Double, _ kind: PaceAlertKind) {
            let location = min(1, max(0, (min(segmentEnd, max(segmentStart, tAbs)) - segmentStart) / width))
            if let prev = stops.last, abs(prev.location - location) < 0.0002 {
                stops[stops.count - 1] = ElapsedCorridorGradientStop(location: location, kind: kind)
                return
            }
            stops.append(ElapsedCorridorGradientStop(location: location, kind: kind))
        }

        push(segmentStart, first.kind)
        for (index, run) in local.enumerated() {
            let next = index + 1 < local.count ? local[index + 1] : nil
            let holdEnd = next.map { min(run.end, $0.start) - soft / 2 } ?? segmentEnd
            push(max(run.start, holdEnd), run.kind)
            if let next {
                let boundary = min(run.end, next.start)
                push(max(segmentStart, boundary - soft / 2), run.kind)
                push(min(segmentEnd, boundary + soft / 2), next.kind)
            }
        }
        push(segmentEnd, last.kind)
        return stops
    }
}
