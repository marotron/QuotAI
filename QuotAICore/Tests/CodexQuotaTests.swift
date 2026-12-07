import XCTest
@testable import QuotAICore

final class CodexQuotaTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 2_000_000_000)

    func testBlockedNoticeOnlyWhenOrdinaryBlockIsNotAlreadyShownByAnExhaustedWindow() {
        let available = window("primary", used: 99.9, reset: 300)
        let exhausted = window("secondary", used: 100, reset: 300)
        var otherBucket = exhausted
        otherBucket.id = "other.primary"
        XCTAssertFalse(CodexQuotaSnapshot.shouldShowBlockedNotice(allowed: nil, windows: []))
        XCTAssertFalse(CodexQuotaSnapshot.shouldShowBlockedNotice(allowed: true, windows: [exhausted]))
        XCTAssertTrue(CodexQuotaSnapshot.shouldShowBlockedNotice(allowed: false, windows: []))
        XCTAssertTrue(CodexQuotaSnapshot.shouldShowBlockedNotice(allowed: false, windows: [available, otherBucket]))
        XCTAssertFalse(CodexQuotaSnapshot.shouldShowBlockedNotice(allowed: false, windows: [available, exhausted]))
    }

    func testIndependentWindowsAndAdditionalBucketsKeepZeroAndUnknownDistinct() throws {
        let data = Data("""
        {"account_id":"account","rate_limit":{"allowed":false,
          "primary_window":{"used_percent":0,"limit_window_seconds":18000,"reset_at":2000000300},
          "secondary_window":{"used_percent":72,"limit_window_seconds":604800,"reset_at":2000100000}},
         "additional_rate_limits":[{"metered_feature":"another","limit_name":"Another allowance",
          "rate_limit":{"primary_window":{"used_percent":null,"limit_window_seconds":null,"reset_at":null}}}]}
        """.utf8)
        let snapshot = try CodexQuotaSnapshot.parse(data, expectedAccount: "account")
        XCTAssertEqual(snapshot.windows.map(\.id), ["codex.primary", "codex.secondary", "another.primary"])
        XCTAssertEqual(snapshot.windows[0].usedPercent, 0)
        XCTAssertEqual(snapshot.windows[0].durationLabel, "5h")
        XCTAssertEqual(snapshot.windows[1].durationLabel, "7d")
        XCTAssertNil(snapshot.windows[2].usedPercent)
        XCTAssertNil(snapshot.windows[2].resetsAt)
        XCTAssertEqual(snapshot.ordinaryUsageAllowed, false)
    }

    func testWrongAccountAndDuplicateBucketAreRejected() throws {
        XCTAssertThrowsError(try CodexQuotaSnapshot.parse(Data("{\"account_id\":\"other\"}".utf8), expectedAccount: "account"))
        let duplicate = Data("""
        {"rate_limit":{"primary_window":{"used_percent":30}},
         "additional_rate_limits":[{"metered_feature":"codex","rate_limit":{"primary_window":{"used_percent":40}}}]}
        """.utf8)
        XCTAssertThrowsError(try CodexQuotaSnapshot.parse(duplicate, expectedAccount: "account"))
    }

    func testAbsentWindowsAndInvalidReadingsNeverBecomeZeroOrNewPeriods() throws {
        let empty = try CodexQuotaSnapshot.parse(Data("{}".utf8), expectedAccount: "account")
        XCTAssertTrue(empty.windows.isEmpty)
        XCTAssertNil(empty.ordinaryUsageAllowed)
        let invalid = try CodexQuotaSnapshot.parse(Data("""
        {"rate_limit":{"primary_window":{"used_percent":-1,"limit_window_seconds":-300,"reset_at":0},"secondary_window":null}}
        """.utf8), expectedAccount: "account")
        XCTAssertEqual(invalid.windows.count, 1)
        XCTAssertNil(invalid.windows[0].usedPercent)
        XCTAssertNil(invalid.windows[0].duration)
        XCTAssertNil(invalid.windows[0].resetsAt)
    }

    func testWindowRulesShareFastestRateAndStayLatchedThroughCorrections() {
        var state = CodexRefreshState()
        let rules = [
            "codex.primary": CodexRefreshRule(enabled: true, percent: 90, minutes: 5),
            "codex.secondary": CodexRefreshRule(enabled: true, percent: 50, minutes: 1),
        ]
        var windows = [window("primary", used: 95, reset: 600), window("secondary", used: 60, reset: 3600)]
        state.update(windows: windows, rules: rules, fetchedAt: now, now: now)
        XCTAssertEqual(state.activeEnds.count, 2)
        XCTAssertEqual(state.interval(normal: 600, rules: rules, now: now), 60)
        XCTAssertEqual(state.interval(normal: 30, rules: rules, now: now), 30)
        windows[0].usedPercent = 2
        windows[1].usedPercent = 3
        state.update(windows: windows, rules: rules, fetchedAt: now.addingTimeInterval(60), now: now.addingTimeInterval(60))
        XCTAssertEqual(state.activeEnds.count, 2)
        let restored = try? JSONDecoder().decode(CodexRefreshState.self, from: JSONEncoder().encode(state))
        XCTAssertEqual(restored?.interval(normal: 600, rules: rules, now: now), 60)
    }

    func testChangedAndExpiredResetsReleaseTriggersIndependently() {
        var state = CodexRefreshState()
        let rules = ["codex.primary": CodexRefreshRule(enabled: true, minutes: 1),
                     "codex.secondary": CodexRefreshRule(enabled: true, minutes: 5)]
        state.update(windows: [window("primary", used: 95, reset: 300), window("secondary", used: 95, reset: 900)],
            rules: rules, fetchedAt: now, now: now)
        state.update(windows: [window("primary", used: 2, reset: 600)], rules: rules, fetchedAt: now, now: now)
        XCTAssertNil(state.activeEnds["codex.primary"])
        XCTAssertEqual(state.interval(normal: 600, rules: rules, now: now), 300)
        XCTAssertEqual(state.interval(normal: 600, rules: rules, now: now.addingTimeInterval(901)), 600)
    }

    func testStaleMissingAndExpiredDataCannotActivateRules() {
        let rules = ["codex.primary": CodexRefreshRule(enabled: true)]
        for (fetched, used, reset) in [(now.addingTimeInterval(-3601), 99.0 as Double?, 300.0 as Double?),
                                       (now, nil, 300), (now, 99, nil), (now, 99, -1)] {
            var state = CodexRefreshState()
            state.update(windows: [window("primary", used: used, reset: reset)], rules: rules, fetchedAt: fetched, now: now)
            XCTAssertTrue(state.activeEnds.isEmpty)
        }
    }

    func testFiveHourResetAnticipatesRefreshThirtySecondsAfterBoundary() {
        let reset = now.addingTimeInterval(120)
        let started = window("primary", used: 40, reset: 120)
        let weekly = CodexQuotaWindow(
            id: "codex.secondary", bucketName: "Codex", slot: "secondary", usedPercent: 28,
            duration: 604_800, resetsAt: now.addingTimeInterval(3 * 86_400)
        )
        let fire = CodexFiveHourResetRefresh.anticipatedFire(
            windows: [started, weekly], lastSuccessfulRefresh: now.addingTimeInterval(-60), now: now
        )
        XCTAssertEqual(fire, reset.addingTimeInterval(30))
    }

    func testSiblingWindowBlockedWhenOtherOrdinaryWindowIsExhausted() {
        let short = window("primary", used: 100, reset: 7200)
        let weekly = CodexQuotaWindow(
            id: "codex.secondary", bucketName: "Codex", slot: "secondary", usedPercent: 64,
            duration: 604_800, resetsAt: now.addingTimeInterval(4 * 86_400)
        )
        let extra = CodexQuotaWindow(
            id: "other.primary", bucketName: "Other", slot: "primary", usedPercent: 10,
            duration: 3600, resetsAt: now.addingTimeInterval(1800)
        )
        XCTAssertTrue(CodexSiblingQuotaBlock.isBlocked(window: weekly, windows: [short, weekly], now: now))
        XCTAssertEqual(
            CodexSiblingQuotaBlock.blockingWindow(for: weekly, windows: [short, weekly], now: now)?.id,
            short.id
        )
        XCTAssertFalse(CodexSiblingQuotaBlock.isBlocked(window: short, windows: [short, weekly], now: now))
        XCTAssertNil(CodexSiblingQuotaBlock.blockingWindow(for: short, windows: [short, weekly], now: now))
        XCTAssertFalse(CodexSiblingQuotaBlock.isBlocked(window: weekly, windows: [weekly], now: now))
        XCTAssertFalse(CodexSiblingQuotaBlock.isBlocked(window: extra, windows: [short, weekly, extra], now: now))
    }

    func testExhaustedWindowForcesFifteenMinuteCadenceUntilReset() {
        var state = CodexRefreshState()
        let rules = ["codex.primary": CodexRefreshRule(enabled: true, percent: 90, minutes: 1)]
        let exhausted = window("primary", used: 100, reset: 7200)
        let weekly = CodexQuotaWindow(
            id: "codex.secondary", bucketName: "Codex", slot: "secondary", usedPercent: 64,
            duration: 604_800, resetsAt: now.addingTimeInterval(4 * 86_400)
        )
        state.update(windows: [exhausted, weekly], rules: rules, fetchedAt: now, now: now)
        let base = state.interval(normal: 600, rules: rules, now: now)
        XCTAssertEqual(base, 60, "high-usage rule alone would poll every minute")
        XCTAssertEqual(
            ExhaustedQuotaRefresh.interval(
                base: base,
                waiting: ExhaustedQuotaRefresh.isWaiting(windows: [exhausted, weekly], now: now)
            ),
            ExhaustedQuotaRefresh.intervalWhileExhausted
        )
        XCTAssertFalse(
            ExhaustedQuotaRefresh.isWaiting(windows: [weekly], now: now),
            "weekly alone below 100% does not force the exhausted cadence"
        )
    }

    func testFiveHourResetPastGraceFiresImmediatelyUntilSuccessfulRefresh() {
        let started = window("primary", used: 100, reset: -180)
        XCTAssertEqual(
            CodexFiveHourResetRefresh.anticipatedFire(
                windows: [started], lastSuccessfulRefresh: now.addingTimeInterval(-240), now: now
            ),
            now
        )
        XCTAssertNil(
            CodexFiveHourResetRefresh.anticipatedFire(
                windows: [started], lastSuccessfulRefresh: now.addingTimeInterval(-10), now: now
            ),
            "a successful read after the scheduled reset clears the pull-forward"
        )
    }

    func testIdleFiveHourWindowDoesNotAnticipateResetRefresh() {
        // Full-length floating countdown (not a shortened started window).
        let idle = window("primary", used: 0, reset: 18_000)
        XCTAssertNil(
            CodexFiveHourResetRefresh.anticipatedFire(
                windows: [idle], lastSuccessfulRefresh: now.addingTimeInterval(-30), now: now
            )
        )
    }

    func testIdleFiveHourLocalDriftDoesNotAnticipateResetRefresh() {
        // Last read saw a full-length floating resetsAt; wall clock has since advanced 3 minutes.
        let lastRead = now.addingTimeInterval(-180)
        let idle = CodexQuotaWindow(
            id: "codex.primary",
            bucketName: "Codex",
            slot: "primary",
            usedPercent: 0,
            duration: 18_000,
            resetsAt: lastRead.addingTimeInterval(18_000)
        )
        XCTAssertNil(
            CodexFiveHourResetRefresh.anticipatedFire(
                windows: [idle], lastSuccessfulRefresh: lastRead, now: now
            ),
            "local countdown under ≈5h must not schedule a post-reset pull for an idle floating window"
        )
    }

    func testFiveHourLockoutRevealActiveOnlyWhenExhaustedWithFutureReset() {
        XCTAssertTrue(CodexFiveHourLockoutReveal.isActive(window("primary", used: 100, reset: 3600), now: now))
        XCTAssertFalse(CodexFiveHourLockoutReveal.isActive(window("primary", used: 80, reset: 3600), now: now))
        XCTAssertFalse(CodexFiveHourLockoutReveal.isActive(window("primary", used: 100, reset: -60), now: now))
        XCTAssertFalse(CodexFiveHourLockoutReveal.isActive(window("primary", used: 0, reset: 3600), now: now))
    }

    func testFiveHourLockoutRevealFractionUsesLocalClockAndFullArcDuration() {
        let exhaustedAt = now.addingTimeInterval(-900)
        let fraction = CodexFiveHourLockoutReveal.revealFraction(
            exhaustedAt: exhaustedAt, lockoutDuration: 3600, now: now
        )
        XCTAssertEqual(fraction, 0.25, accuracy: 0.0001)
        XCTAssertEqual(
            CodexFiveHourLockoutReveal.revealFraction(
                exhaustedAt: exhaustedAt, lockoutDuration: 3600, now: now, speed: 2
            ),
            0.5,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            CodexFiveHourLockoutReveal.durationRemaining(until: now.addingTimeInterval(3600), at: now) ?? -1,
            3600,
            accuracy: 0.001
        )
    }

    func testFiveHourLockoutSeedPersistsArcAcrossRelaunch() {
        let suite = "CodexQuotaTests.lockout.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let short = window("primary", used: 100, reset: 3600)
        let first = CodexFiveHourLockoutReveal.sync(window: short, now: now, defaults: defaults)
        XCTAssertEqual(first?.lockoutDuration ?? -1, 3600, accuracy: 0.001)
        let later = now.addingTimeInterval(900)
        let again = CodexFiveHourLockoutReveal.sync(window: short, now: later, defaults: defaults)
        XCTAssertEqual(again?.exhaustedAt, first?.exhaustedAt)
        XCTAssertEqual(again?.lockoutDuration, first?.lockoutDuration)
        XCTAssertEqual(
            CodexFiveHourLockoutReveal.revealFraction(seed: again!, now: later),
            0.25,
            accuracy: 0.0001
        )
        XCTAssertNil(CodexFiveHourLockoutReveal.sync(window: window("primary", used: 10, reset: 3600), now: later, defaults: defaults))
        XCTAssertNil(CodexFiveHourLockoutReveal.loadSeed(defaults: defaults))
    }

    func testFiveHourLockoutSeedUsesHistoryExhaustionNotFirstNotice() {
        let suite = "CodexQuotaTests.lockout.hint.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let short = window("primary", used: 100, reset: 1800) // 30m left now
        let periodStart = now.addingTimeInterval(-4.5 * 3600)
        let exhaustedHourAgo = now.addingTimeInterval(-3600)
        let samples = [
            PaceHistorySample(
                meterId: .codex(short.id), usedPct: 80, elapsedPct: 70,
                timestamp: exhaustedHourAgo.addingTimeInterval(-600),
                periodStart: periodStart, periodEnd: short.resetsAt
            ),
            PaceHistorySample(
                meterId: .codex(short.id), usedPct: 100, elapsedPct: 72,
                timestamp: exhaustedHourAgo,
                periodStart: periodStart, periodEnd: short.resetsAt
            ),
            PaceHistorySample(
                meterId: .codex(short.id), usedPct: 100, elapsedPct: 90,
                timestamp: now,
                periodStart: periodStart, periodEnd: short.resetsAt
            ),
        ]
        let hint = CodexFiveHourLockoutReveal.firstExhaustionTimestamp(in: samples, window: short)
        XCTAssertEqual(hint, exhaustedHourAgo)
        // Late notice first (wrong), then upgrade from history.
        let late = CodexFiveHourLockoutReveal.sync(window: short, now: now, defaults: defaults)
        XCTAssertEqual(late?.lockoutDuration ?? -1, 1800, accuracy: 1)
        let fixed = CodexFiveHourLockoutReveal.sync(
            window: short, now: now, exhaustedAtHint: hint, defaults: defaults
        )
        XCTAssertEqual(fixed?.exhaustedAt, exhaustedHourAgo)
        XCTAssertEqual(fixed?.lockoutDuration ?? -1, 5400, accuracy: 1) // 1h ago + 30m left
        XCTAssertEqual(
            CodexFiveHourLockoutReveal.revealFraction(seed: fixed!, now: now),
            3600 / 5400,
            accuracy: 0.001
        )
    }

    private func window(_ slot: String, used: Double?, reset: Double?) -> CodexQuotaWindow {
        CodexQuotaWindow(id: "codex.\(slot)", bucketName: "Codex", slot: slot, usedPercent: used,
            duration: 18000, resetsAt: reset.map { now.addingTimeInterval($0) })
    }
}
