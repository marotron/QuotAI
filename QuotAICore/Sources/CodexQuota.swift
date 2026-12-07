import Foundation

public struct CodexQuotaWindow: Equatable, Identifiable, Sendable {
    public var id: String
    public var bucketName: String
    public var slot: String
    public var usedPercent: Double?
    public var duration: TimeInterval?
    public var resetsAt: Date?

    public var durationLabel: String {
        guard let duration else { return slot.capitalized }
        if duration.truncatingRemainder(dividingBy: 86400) == 0 { return "\(Int(duration / 86400))d" }
        if duration.truncatingRemainder(dividingBy: 3600) == 0 { return "\(Int(duration / 3600))h" }
        return "\(Int(duration / 60))m"
    }

    public var title: String { "\(bucketName) · \(durationLabel)" }

    /// Before a new ordinary week starts, Codex may report 0% with a new
    /// seven-day countdown anchored to this poll.
    public func hasFloatingWeeklyReset(at stamp: Date) -> Bool {
        guard usedPercent == 0,
              let week = CodexWeeklyHistoryPeriod(windowID: id, duration: duration, resetsAt: resetsAt)
        else { return false }
        return CodexWindowObservationClassifier.anchorsMatch(week.start, stamp)
    }

    /// A successful reading produces a chart point only while its known period is active.
    public func paceHistorySample(at stamp: Date) -> PaceHistorySample? {
        guard !hasFloatingWeeklyReset(at: stamp),
              let usedPercent, let duration, duration > 0, duration.isFinite,
              usedPercent.isFinite, (0...100).contains(usedPercent),
              let resetsAt, resetsAt > stamp else { return nil }
        let start = resetsAt.addingTimeInterval(-duration)
        let elapsed = min(max(stamp.timeIntervalSince(start) / duration, 0), 1) * 100
        return PaceHistorySample(meterId: .codex(id), usedPct: usedPercent,
            elapsedPct: elapsed, timestamp: stamp, periodStart: start, periodEnd: resetsAt)
    }
}

public struct CodexQuotaSnapshot: Equatable, Sendable {
    public var accountID: String?
    public var ordinaryUsageAllowed: Bool?
    public var windows: [CodexQuotaWindow]

    /// The ordinary-usage block is redundant when an ordinary Codex window is exhausted.
    public static func shouldShowBlockedNotice(allowed: Bool?, windows: [CodexQuotaWindow]) -> Bool {
        allowed == false && !windows.contains { $0.id.hasPrefix("codex.") && ($0.usedPercent ?? 0) >= 100 }
    }

    public static func parse(_ data: Data, expectedAccount: String) throws -> Self {
        struct Window: Decodable {
            var used_percent: Double?
            var limit_window_seconds: Double?
            var reset_at: Double?
        }
        struct Limit: Decodable {
            var allowed: Bool?
            var primary_window: Window?
            var secondary_window: Window?
        }
        struct Additional: Decodable {
            var metered_feature: String
            var limit_name: String?
            var rate_limit: Limit?
        }
        struct Payload: Decodable {
            var account_id: String?
            var rate_limit: Limit?
            var additional_rate_limits: [Additional]?
        }
        let payload = try JSONDecoder().decode(Payload.self, from: data)
        if let account = payload.account_id, account != expectedAccount { throw ParseError.accountMismatch }
        var windows: [CodexQuotaWindow] = []
        func append(_ limit: Limit?, bucket: String, title: String) {
            for (slot, raw) in [("primary", limit?.primary_window), ("secondary", limit?.secondary_window)] {
                guard let raw else { continue }
                let used = raw.used_percent.flatMap { $0.isFinite && (0...100).contains($0) ? $0 : nil }
                let duration = raw.limit_window_seconds.flatMap { $0.isFinite && $0 >= 60 && $0 <= 315360000 ? $0 : nil }
                let end = raw.reset_at.flatMap { $0.isFinite && $0 > 0 && $0 < 253402300800 ? Date(timeIntervalSince1970: $0) : nil }
                windows.append(CodexQuotaWindow(id: "\(bucket).\(slot)", bucketName: title,
                    slot: slot, usedPercent: used, duration: duration, resetsAt: end))
            }
        }
        append(payload.rate_limit, bucket: "codex", title: "Codex")
        for additional in payload.additional_rate_limits ?? [] {
            guard !additional.metered_feature.isEmpty else { throw ParseError.invalidBucket }
            append(additional.rate_limit, bucket: additional.metered_feature,
                title: additional.limit_name.flatMap { $0.isEmpty ? nil : $0 } ?? additional.metered_feature)
        }
        guard Set(windows.map(\.id)).count == windows.count else { throw ParseError.invalidBucket }
        return Self(accountID: payload.account_id, ordinaryUsageAllowed: payload.rate_limit?.allowed, windows: windows)
    }

    public enum ParseError: Error { case accountMismatch, invalidBucket }
}

/// Ordinary Codex windows that still show remaining allowance while a sibling is exhausted
/// (e.g. Weekly while ≈5h is at 100%) — usage is blocked until that sibling resets.
public enum CodexSiblingQuotaBlock {
    public static func isBlocked(window: CodexQuotaWindow, windows: [CodexQuotaWindow], now: Date) -> Bool {
        blockingWindow(for: window, windows: windows, now: now) != nil
    }

    /// First exhausted ordinary sibling that is blocking `window`, if any.
    public static func blockingWindow(
        for window: CodexQuotaWindow,
        windows: [CodexQuotaWindow],
        now: Date
    ) -> CodexQuotaWindow? {
        guard window.id.hasPrefix("codex.") else { return nil }
        if ExhaustedQuotaRefresh.isWaiting(
            percentUsed: window.usedPercent, periodEnd: window.resetsAt, now: now
        ) {
            return nil
        }
        return windows.first { other in
            other.id.hasPrefix("codex.")
                && other.id != window.id
                && ExhaustedQuotaRefresh.isWaiting(
                    percentUsed: other.usedPercent, periodEnd: other.resetsAt, now: now
                )
        }
    }
}

public struct CodexRefreshRule: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var percent: Int
    public var minutes: Int

    public init(enabled: Bool = false, percent: Int = 90, minutes: Int = 1) {
        self.enabled = enabled
        self.percent = min(max(percent, 0), 99)
        self.minutes = min(max(minutes, 1), 60)
    }

    public var normalized: Self { Self(enabled: enabled, percent: percent, minutes: minutes) }
}

/// One request serves every Codex bucket/window. Active triggers latch until that window resets.
public struct CodexRefreshState: Codable, Equatable, Sendable {
    public var activeEnds: [String: Date] = [:]
    public init() {}

    public mutating func update(windows: [CodexQuotaWindow], rules: [String: CodexRefreshRule],
                                fetchedAt: Date?, now: Date) {
        activeEnds = activeEnds.filter { rules[$0.key]?.enabled == true && $0.value > now }
        for window in windows {
            if let end = window.resetsAt, let active = activeEnds[window.id], end != active {
                activeEnds.removeValue(forKey: window.id)
            }
            guard let rule = rules[window.id]?.normalized, rule.enabled,
                  let fetchedAt, now.timeIntervalSince(fetchedAt) >= 0,
                  now.timeIntervalSince(fetchedAt) <= 3600,
                  let used = window.usedPercent, used >= Double(rule.percent),
                  let reset = window.resetsAt, reset > now else { continue }
            activeEnds[window.id] = reset
        }
    }

    public func interval(normal: TimeInterval, rules: [String: CodexRefreshRule], now: Date) -> TimeInterval {
        activeEnds.reduce(normal) { interval, entry in
            guard entry.value > now, let rule = rules[entry.key]?.normalized, rule.enabled else { return interval }
            return min(interval, TimeInterval(rule.minutes * 60))
        }
    }
}

/// Pull Codex forward shortly after a started ≈5-hour window's scheduled reset.
public enum CodexFiveHourResetRefresh {
    public static let graceAfterReset: TimeInterval = 30

    /// Soonest wall time to read again for an elapsed (or imminent) short window, or `nil` if none pending.
    /// Skips idle unstarted windows and windows already refreshed at or after their `resetsAt`.
    /// Startedness uses the last successful read stamp so local clock drift on a floating idle
    /// `resetsAt` cannot schedule a post-reset pull.
    public static func anticipatedFire(
        windows: [CodexQuotaWindow],
        lastSuccessfulRefresh: Date?,
        now: Date,
        grace: TimeInterval = graceAfterReset
    ) -> Date? {
        var soonest: Date?
        let startedAt = lastSuccessfulRefresh ?? now
        for window in windows {
            guard CodexFiveHourWeeklyRatioWindows.isApproximateShortWindow(window),
                  !CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(window, at: startedAt),
                  let reset = window.resetsAt,
                  reset.timeIntervalSinceReferenceDate.isFinite
            else { continue }
            if let lastSuccessfulRefresh, lastSuccessfulRefresh >= reset { continue }
            let due = reset.addingTimeInterval(max(0, grace))
            let fire = due > now ? due : now
            soonest = soonest.map { min($0, fire) } ?? fire
        }
        return soonest
    }
}

/// Local-clock recovery arc while an ordinary ≈5-hour Codex window is exhausted (used ≥ 100).
/// Full circle = remaining time observed at exhaustion; no network ticks drive the reveal.
public enum CodexFiveHourLockoutReveal {
    public static let seedDefaultsKey = "codexFiveHourLockoutSeed"

    /// Persisted span so relaunch keeps the same full-arc duration.
    public struct Seed: Codable, Equatable, Sendable {
        public var windowID: String
        public var resetsAt: Date
        public var exhaustedAt: Date
        public var lockoutDuration: TimeInterval

        public init(windowID: String, resetsAt: Date, exhaustedAt: Date, lockoutDuration: TimeInterval) {
            self.windowID = windowID
            self.resetsAt = resetsAt
            self.exhaustedAt = exhaustedAt
            self.lockoutDuration = lockoutDuration
        }
    }

    /// True when this window should show lockout recovery instead of ordinary quota fill.
    public static func isActive(_ window: CodexQuotaWindow, now: Date = Date()) -> Bool {
        guard CodexFiveHourWeeklyRatioWindows.isApproximateShortWindow(window),
              !CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow(window, at: now),
              let used = window.usedPercent, used >= 100,
              let reset = window.resetsAt, reset > now,
              reset.timeIntervalSinceReferenceDate.isFinite
        else { return false }
        return true
    }

    /// 0…1 clockwise reveal from 12 o’clock. `exhaustedAt` + `lockoutDuration` span the full arc.
    public static func revealFraction(
        exhaustedAt: Date,
        lockoutDuration: TimeInterval,
        now: Date,
        speed: Double = 1
    ) -> Double {
        guard lockoutDuration > 0, lockoutDuration.isFinite else { return 1 }
        let rate = max(speed, 0)
        let elapsed = now.timeIntervalSince(exhaustedAt) * rate
        guard elapsed.isFinite else { return 0 }
        return min(max(elapsed / lockoutDuration, 0), 1)
    }

    public static func revealFraction(seed: Seed, now: Date, speed: Double = 1) -> Double {
        revealFraction(
            exhaustedAt: seed.exhaustedAt,
            lockoutDuration: seed.lockoutDuration,
            now: now,
            speed: speed
        )
    }

    /// Lockout span when exhaustion is first observed with a future reset.
    public static func durationRemaining(until reset: Date, at now: Date) -> TimeInterval? {
        let span = reset.timeIntervalSince(now)
        guard span > 0, span.isFinite else { return nil }
        return span
    }

    public static func loadSeed(defaults: UserDefaults = .standard) -> Seed? {
        guard let data = defaults.data(forKey: seedDefaultsKey) else { return nil }
        return try? JSONDecoder().decode(Seed.self, from: data)
    }

    public static func saveSeed(_ seed: Seed?, defaults: UserDefaults = .standard) {
        if let seed, let data = try? JSONEncoder().encode(seed) {
            defaults.set(data, forKey: seedDefaultsKey)
        } else {
            defaults.removeObject(forKey: seedDefaultsKey)
        }
    }

    /// Earliest pace-history timestamp where this short window already reported used ≥ 100.
    public static func firstExhaustionTimestamp(
        in samples: [PaceHistorySample],
        window: CodexQuotaWindow
    ) -> Date? {
        guard let reset = window.resetsAt else { return nil }
        let meter = PaceHistoryMeterId.codex(window.id)
        let periodStart = window.duration.map { reset.addingTimeInterval(-$0) }
        let hits = samples
            .filter { sample in
                guard sample.meterId == meter,
                      sample.usedPct.isFinite,
                      sample.usedPct >= 100,
                      sample.timestamp <= reset
                else { return false }
                if let periodStart {
                    // Codex pace series tolerate small provider anchor jitter (~60s).
                    if abs(sample.periodStart.timeIntervalSince(periodStart)) > 60 { return false }
                }
                if let end = sample.periodEnd,
                   abs(end.timeIntervalSince(reset)) > 60 { return false }
                return true
            }
            .sorted { $0.timestamp < $1.timestamp }
        return hits.first?.timestamp
    }

    /// Keep or open a seed while `window` is lockout-active; clear when not.
    /// `exhaustedAtHint` should be when used first hit 100% (pace history), not “first noticed.”
    public static func sync(
        window: CodexQuotaWindow?,
        now: Date = Date(),
        exhaustedAtHint: Date? = nil,
        defaults: UserDefaults = .standard
    ) -> Seed? {
        guard let window, isActive(window, now: now), let reset = window.resetsAt
        else {
            if loadSeed(defaults: defaults) != nil { saveSeed(nil, defaults: defaults) }
            return nil
        }
        let exhaustedAt = resolvedExhaustedAt(hint: exhaustedAtHint, reset: reset, now: now)
        guard let duration = durationRemaining(until: reset, at: exhaustedAt) else { return nil }

        if let stored = loadSeed(defaults: defaults),
           stored.windowID == window.id,
           abs(stored.resetsAt.timeIntervalSince(reset)) < 2,
           stored.lockoutDuration > 0,
           stored.lockoutDuration.isFinite
        {
            // Upgrade a late seed when history shows exhaustion began earlier.
            if exhaustedAt < stored.exhaustedAt - 5,
               duration > stored.lockoutDuration + 5
            {
                let improved = Seed(
                    windowID: window.id,
                    resetsAt: reset,
                    exhaustedAt: exhaustedAt,
                    lockoutDuration: duration
                )
                saveSeed(improved, defaults: defaults)
                return improved
            }
            return stored
        }
        let seed = Seed(
            windowID: window.id,
            resetsAt: reset,
            exhaustedAt: exhaustedAt,
            lockoutDuration: duration
        )
        saveSeed(seed, defaults: defaults)
        return seed
    }

    private static func resolvedExhaustedAt(hint: Date?, reset: Date, now: Date) -> Date {
        guard let hint,
              hint.timeIntervalSinceReferenceDate.isFinite,
              hint < reset,
              hint <= now
        else { return now }
        return hint
    }
}
