import Foundation

/// Pure X-domain math for CursorBench Rankings scatter zoom (cost / task).
public enum CursorBenchChartZoom {
    public static let maxZoom: Double = 10
    /// Default cost ceiling when settings are unset ($10).
    public static let fullCost: Double = CursorBenchPreferences.defaultMaxCostPerTask
    /// Minimum visible cost span at ×`maxZoom` for the default ceiling.
    public static let minSpan: Double = fullCost / maxZoom
    public static let fullDomain: ClosedRange<Double> = 0...fullCost

    public static func fullDomain(fullCost: Double) -> ClosedRange<Double> {
        0...max(fullCost, 0.01)
    }

    public static func minSpan(fullCost: Double, maxZoom: Double = maxZoom) -> Double {
        max(fullCost, 0.01) / max(maxZoom, 1)
    }

    public static func fullAxisTickValues(fullCost: Double) -> [Double] {
        let cost = max(fullCost, 0.01)
        return [0, cost * 0.25, cost * 0.5, cost * 0.75, cost]
    }

    public static let fullAxisTickValues: [Double] = fullAxisTickValues(fullCost: fullCost)

    public static func isValidSelection(span: Double) -> Bool {
        isValidSelection(span: span, fullCost: fullCost)
    }

    public static func isValidSelection(span: Double, fullCost: Double, maxZoom: Double = maxZoom) -> Bool {
        span >= minSpan(fullCost: fullCost, maxZoom: maxZoom) - 1e-9
    }

    public static func isValidSelection(span: Double, maxZoom: Double) -> Bool {
        isValidSelection(span: span, fullCost: fullCost, maxZoom: maxZoom)
    }

    public static func zoomFactor(_ range: ClosedRange<Double>) -> Double {
        zoomFactor(range, fullCost: fullCost)
    }

    public static func zoomFactor(_ range: ClosedRange<Double>, fullCost: Double) -> Double {
        let span = max(range.upperBound - range.lowerBound, 1e-9)
        return max(fullCost, 0.01) / span
    }

    /// True when the domain is meaningfully tighter than the full cost plane.
    public static func isZoomed(_ range: ClosedRange<Double>) -> Bool {
        isZoomed(range, fullCost: fullCost)
    }

    public static func isZoomed(_ range: ClosedRange<Double>, fullCost: Double) -> Bool {
        let cost = max(fullCost, 0.01)
        return range.lowerBound > 0.05 || range.upperBound < cost - 0.05
    }

    public static func clamp(_ range: ClosedRange<Double>) -> ClosedRange<Double> {
        clamp(range, fullCost: fullCost, maxZoom: maxZoom)
    }

    public static func clamp(_ range: ClosedRange<Double>, maxZoom: Double) -> ClosedRange<Double> {
        clamp(range, fullCost: fullCost, maxZoom: maxZoom)
    }

    public static func clamp(
        _ range: ClosedRange<Double>,
        fullCost: Double,
        maxZoom: Double = maxZoom
    ) -> ClosedRange<Double> {
        let cost = max(fullCost, 0.01)
        var x0 = range.lowerBound
        var x1 = range.upperBound
        if x1 < x0 { swap(&x0, &x1) }

        let minSpan = minSpan(fullCost: cost, maxZoom: maxZoom)
        var span = x1 - x0
        if span < minSpan {
            let mid = (x0 + x1) / 2
            x0 = mid - minSpan / 2
            x1 = mid + minSpan / 2
            span = minSpan
        }

        if x0 < 0 {
            x1 -= x0
            x0 = 0
        }
        if x1 > cost {
            x0 -= x1 - cost
            x1 = cost
        }

        x0 = max(0, x0)
        x1 = min(cost, x1)

        if x1 - x0 < minSpan {
            if x0 <= 0 {
                return 0...minSpan
            }
            return (cost - minSpan)...cost
        }
        return x0...x1
    }

    /// Full domain → quartile money ticks; zoomed → nice numeric steps (0.25 / 0.5 / 1 / 2.5).
    public static func xAxisTickValues(domain: ClosedRange<Double>) -> [Double] {
        xAxisTickValues(domain: domain, fullCost: fullCost)
    }

    public static func xAxisTickValues(domain: ClosedRange<Double>, fullCost: Double) -> [Double] {
        if !isZoomed(domain, fullCost: fullCost) {
            return fullAxisTickValues(fullCost: fullCost)
        }

        let span = domain.upperBound - domain.lowerBound
        let step: Double
        if span <= 1.25 {
            step = 0.25
        } else if span <= 2.5 {
            step = 0.5
        } else if span <= 5 {
            step = 1
        } else {
            step = 2.5
        }

        let start = (domain.lowerBound / step).rounded(.up) * step
        var ticks: [Double] = []
        var t = start
        while t <= domain.upperBound + 1e-9 {
            ticks.append((t * 1_000).rounded() / 1_000)
            t += step
        }
        return ticks
    }

    /// Score-axis ticks for a padded Y domain (2 / 5 / 10).
    public static func yAxisTickValues(domain: ClosedRange<Double>) -> [Double] {
        let span = domain.upperBound - domain.lowerBound
        let step: Double
        if span <= 8 {
            step = 2
        } else if span <= 16 {
            step = 5
        } else {
            step = 10
        }

        let start = (domain.lowerBound / step).rounded(.up) * step
        var ticks: [Double] = []
        var t = start
        while t <= domain.upperBound + 1e-9 {
            ticks.append((t * 10).rounded() / 10)
            t += step
        }
        return ticks.isEmpty ? [domain.lowerBound, domain.upperBound] : ticks
    }

    public static func moneyTickLabel(_ value: Double) -> String {
        String(format: "$%.2f", value)
    }

    public static func scoreTickLabel(_ value: Double) -> String {
        String(format: "%.0f%%", value)
    }

    /// Padded score domain from plotted points (8% pad; 2 when all scores equal).
    public static func scoreDomain(scores: [Double]) -> ClosedRange<Double> {
        guard let minScore = scores.min(), let maxScore = scores.max() else {
            return 40...70
        }
        let span = maxScore - minScore
        let pad = span > 0 ? span * 0.08 : 2
        return (minScore - pad)...(maxScore + pad)
    }
}
