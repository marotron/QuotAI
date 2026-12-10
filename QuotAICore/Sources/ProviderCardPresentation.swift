import Foundation

/// Pace color role for provider-card usage fills.
public enum ProviderCardUsageStatus: String, Equatable, Sendable {
    case under
    case over
    case exhausted
    case on
    case unknown
}

/// Pure helpers for Cards layout usage / elapsed presentation.
public enum ProviderCardPresentation {
    /// Whole used percent for the bar labels (same rounding as list meters).
    public static func displayedUsed(_ percentUsed: Double) -> Int {
        QuotaPercent.display(percentUsed)
    }

    /// Remaining label so used + left sum to 100 when used ≤ 100; clamps at 0 above that.
    public static func displayedLeft(usedDisplay: Int) -> Int {
        max(0, 100 - usedDisplay)
    }

    /// Fill width 0…1 for the usage track (values above 100 clamp to full).
    public static func usageFillFraction(_ percentUsed: Double) -> Double {
        min(max(percentUsed / 100, 0), 1)
    }

    /// How much status hue to mix into the unused usage track (nil = keep neutral track).
    /// Blue punches harder than orange at equal mix, so under is lighter than over.
    public static func usageTrackWashMix(for status: ProviderCardUsageStatus) -> Double? {
        switch status {
        case .under: return 0.20
        case .on: return 0.25
        case .over: return 0.29
        case .exhausted: return 0.26
        case .unknown: return nil
        }
    }

    /// Map corridor kind + reading into a card status. Exhaustion wins; missing timing → unknown.
    public static func status(
        percentUsed: Double?,
        alertKind: PaceAlertKind?,
        hasValidTiming: Bool
    ) -> ProviderCardUsageStatus {
        if let percentUsed, percentUsed >= 100 { return .exhausted }
        if alertKind == .exhausted { return .exhausted }
        guard percentUsed != nil else { return .unknown }
        guard hasValidTiming else { return .unknown }
        switch alertKind {
        case .under: return .under
        case .over: return .over
        case .quiet, .none: return .on
        case .exhausted: return .exhausted
        }
    }

    /// Equal-segment fill for index `i`: `clamp(elapsed × n − i, 0, 1)`.
    public static func segmentFill(
        elapsedFraction: Double,
        segmentIndex: Int,
        segmentCount: Int
    ) -> Double {
        guard segmentCount > 0, segmentIndex >= 0, segmentIndex < segmentCount else { return 0 }
        let clampedElapsed = min(max(elapsedFraction, 0), 1)
        return min(max(clampedElapsed * Double(segmentCount) - Double(segmentIndex), 0), 1)
    }

    /// Elapsed and exhausted-remaining fills can coexist within the same segment.
    public static func shouldDrawElapsedFill(
        fraction: Double,
        highlightTimeLeft: Bool,
        blinkOn: Bool
    ) -> Bool {
        !highlightTimeLeft && (fraction >= 1 || (fraction > 0 && blinkOn))
    }

    /// Window is past its scheduled reset while still showing the last reading.
    public static func isResetPending(resetsAt: Date?, now: Date) -> Bool {
        guard let resetsAt else { return false }
        return resetsAt <= now
    }
}
