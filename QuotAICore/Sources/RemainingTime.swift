import Foundation

/// Formats time until reset / exhaustion: `Nd` ≥ 1 day, `Nh` ≥ 1 hour, otherwise `Nm`.
public enum RemainingTime {
    public static let day: TimeInterval = 86_400
    public static let hour: TimeInterval = 3_600
    public static let minute: TimeInterval = 60

    /// Compact time to reset. Partial units round down (`45.6m` → `45m`).
    public static func format(seconds: TimeInterval) -> String {
        labeled(max(0, seconds), roundingUp: false)
    }

    /// Expanded menu: `29d 14h`, `5h 12m`, `4m`.
    public static func formatDetailed(seconds: TimeInterval) -> String {
        let remaining = max(0, seconds)
        let days = Int(remaining / day)
        let hours = Int(remaining.truncatingRemainder(dividingBy: day) / hour)
        let mins = Int(remaining.truncatingRemainder(dividingBy: hour) / minute)
        if days > 0 {
            return hours > 0 ? "\(days)d \(hours)h" : "\(days)d"
        }
        if hours > 0 {
            return mins > 0 ? "\(hours)h \(mins)m" : "\(hours)h"
        }
        return "\(mins)m"
    }

    /// Pace early-depletion uses fractional days. A partial unit still counts.
    public static func format(days: Double) -> String {
        labeled(max(0, days) * day, roundingUp: true)
    }

    /// Stacked menu-bar lockout countdown beside the wait-motif dial.
    /// Printed like the deal tag: uppercase units, values zero-padded to
    /// two digits — unless both values are single-digit, when the zeros
    /// align nothing and each line prints one digit (`1D` / `4H` instead
    /// of `01D` / `04H`; one mixed value ≥ 10 keeps padding for both).
    /// ≥1 day → `["02D", "13H"]` or `["2D", "3H"]`; ≥1 hour →
    /// `["01H", "49M"]`; otherwise → `["42M", "10S"]`; done → `["↻"]`.
    /// Values ≥ 100 keep all digits.
    public static func lockoutStack(seconds: TimeInterval) -> [String] {
        let remaining = max(0, seconds)
        if remaining < 1 { return ["↻"] }
        let total = Int(remaining.rounded(.down))
        let days = total / Int(day)
        let hours = (total % Int(day)) / Int(hour)
        let mins = (total % Int(hour)) / Int(minute)
        let secs = total % Int(minute)
        func pair(_ a: Int, _ b: Int, _ unitA: String, _ unitB: String) -> [String] {
            let pad = a >= 10 || b >= 10
            func fmt(_ value: Int) -> String { pad && value < 10 ? "0\(value)" : "\(value)" }
            return ["\(fmt(a))\(unitA)", "\(fmt(b))\(unitB)"]
        }
        if days > 0 {
            return pair(days, hours, "D", "H")
        }
        if hours > 0 {
            return pair(hours, mins, "H", "M")
        }
        return pair(mins, secs, "M", "S")
    }

    /// Remainder fraction within the floored unit of `dealTimeoutStack`:
    /// 3d 20h → 20/24 (3 days shown, the extra 20h in the level), 3h 20m →
    /// 20/60. In minutes mode the fraction quantizes to 6-second steps
    /// (10% resolution), so a level fed by it updates every 6s.
    public static func dealTimeoutRemainderFraction(seconds: TimeInterval) -> Double {
        let remaining = max(0, seconds)
        if remaining >= day {
            return remaining.truncatingRemainder(dividingBy: day) / day
        }
        if remaining >= hour {
            return remaining.truncatingRemainder(dividingBy: hour) / hour
        }
        let withinMinute = remaining.truncatingRemainder(dividingBy: minute)
        return floor(withinMinute / 6) * 6 / minute
    }

    /// Two floored components for the menu-bar motif deal countdown:
    /// ≥1 day → `["8d", "13h"]`; ≥1 hour → `["13h", "45m"]`; under an
    /// hour → `["45m"]` (minutes alone, like `dealTimeoutStack`).
    public static func dealTimeoutColumns(seconds: TimeInterval) -> [String] {
        let remaining = max(0, seconds)
        let days = Int(remaining / day)
        let hours = Int(remaining.truncatingRemainder(dividingBy: day) / hour)
        let mins = Int(remaining.truncatingRemainder(dividingBy: hour) / minute)
        if days > 0 { return ["\(days)d", "\(hours)h"] }
        if hours > 0 { return ["\(hours)h", "\(mins)m"] }
        return ["\(mins)m"]
    }

    /// One combined floored column for the tag + one-value motif
    /// countdown: `["8d"]` at ≥1 day, `["13h"]` at ≥1 hour, `["45m"]`
    /// below that (the `dealTimeoutStack` pair joined).
    public static func dealTimeoutColumn(seconds: TimeInterval) -> [String] {
        [dealTimeoutStack(seconds: seconds).joined()]
    }

    /// One floored value and its unit, for the menu-bar deal countdown.
    public static func dealTimeoutStack(seconds: TimeInterval) -> [String] {
        let remaining = max(0, seconds)
        if remaining >= day { return ["\(Int(remaining / day))", "d"] }
        if remaining >= hour { return ["\(Int(remaining / hour))", "h"] }
        return ["\(Int(remaining / minute))", "m"]
    }

    /// Menu-bar beside label: the trailing time unit prints capital,
    /// deal-print style (`5d` → `5D`, Codex window `5h` → `5H`, a lone
    /// deal unit `d` → `D`). `RingIcon` adds the small digit–unit gap,
    /// matching `01D`. Anything else (percents, placeholders, detailed
    /// multi-part labels) passes through untouched, so panel strings
    /// keep the lowercase `format` output.
    public static func menuBarLabel(_ label: String) -> String {
        guard let unit = label.last, "dhmsDHMS".contains(unit) else { return label }
        let prefix = label.dropLast()
        guard prefix.isEmpty || prefix.allSatisfy(\.isNumber) else { return label }
        return String(prefix) + unit.uppercased()
    }

    private static func labeled(_ remaining: TimeInterval, roundingUp: Bool) -> String {
        func count(_ span: TimeInterval) -> Int {
            let units = remaining / span
            return roundingUp ? Int(ceil(units)) : Int(units)
        }
        if remaining >= day { return "\(count(day))d" }
        if remaining >= hour { return "\(count(hour))h" }
        return "\(count(minute))m"
    }
}
