# Automatic refresh: quiet hours and usage thresholds

Decision date: 2026-11-14. Status: **0.20.0 release; acceptance verification remains incomplete**. Release authorized on 2026-11-14 with the outstanding checks below. This contract covers [#31](https://github.com/marotron/QuotAI/issues/31) and [#55](https://github.com/marotron/QuotAI/issues/55).

Shipped in **0.21.0**. Opt-in rules apply per reported Codex quota window, sharing one provider read and the same quiet-hours, wake, manual, and retry gates. Cursor and Grok retain their own rules. See the [Codex quota contract](codex-quota.md) for the remaining running-app checks.

Decision 2026-11-30: a started ordinary Codex ≈5-hour window also pulls the shared timer to about 30 seconds after its reported `resetsAt`, so Fixed/Dynamic cadence is not required to clear **Reset passed · awaiting refresh**. Detail and gates live in the Codex contract.

Decision 2026-12-03: Cursor and Grok pull the shared timer to about 10 seconds after a known `periodEnd`, even under Fixed polling, so those families do not sit on **Reset passed · awaiting refresh** until the next normal cadence or a manual refresh. A successful read at or after that `periodEnd` clears the pull-forward. Failed automatic reads still wait at least five minutes before another automatic attempt. Quiet hours still suppress this automatic path. Codex keeps its existing ≈30-second post-reset pull for started ordinary ≈5-hour windows.

## Quiet hours

Settings → Refresh offers quiet hours in a separate group from refresh on wake, off by default, with local start and end times (initially 22:00–07:00). The from/until controls use custom 24-hour hour and minute fields with two-digit formatting and explicit side padding. Each component accepts typing and vertical dragging (up increases, down decreases), clamped to 00–23 hours and 00–59 minutes. The interval includes its start and excludes its end, can cross midnight, and equal times mean no quiet window. Timer-driven polling, including discrepancy-driven polling and usage-threshold polling, pauses during the window. Explicit refresh and the panel's stale-on-open refresh remain available. Refresh on wake is a separate switch, on by default; when enabled it also works during quiet hours. App launch also requests an initial refresh during quiet hours. Both settings explain these exceptions even when switched off. Disabling Refresh on wake skips that wake-triggered request; it does not suppress scheduled polling outside quiet hours. A wake refresh does not disable or change quiet hours, so timer-driven polling remains paused for the rest of the window.

## High-usage rules

Settings offers a shared “Cursor Models + Other Models” rule, a separate Grok Bot rule, and, when enabled, a rule for each returned Codex window. Either Cursor meter reaching the shared threshold activates its family; activation is retained separately until each triggering meter resets. A rule chooses a threshold from 0–99% and an interval from 1–60 minutes; the initial values are 90% and one minute, with each rule off. The rule label reads “usage at or above”; percentage fields reserve room for two digits; typing, dragging, and saved settings clamp to 0–99%. The percentage and minute fields can be typed or dragged vertically, matching the Dynamic refresh number fields. These are defaults for the controls, not imposed active policies. A successful reading no more than one hour old, with available usage at or above the threshold and a known future reset, activates its rule until that reset. Active state survives restart. A later lower reading does not stop it; a changed reset replaces the old period, and a missing or expired reset cannot activate a new rule. Codex windows follow the durations and buckets actually returned by its provider; no unsupported windows are assumed.

Confirmed decision, 2026-11-14: the highest applicable refresh rate always wins, meaning the shortest interval between the selected fixed/Dynamic cadence and an active usage rule. A five-minute usage rule plus a one-minute Dynamic cadence refreshes every minute; a one-minute usage rule plus a five-minute Dynamic cadence also refreshes every minute. This is recomputed as reset approaches, so a latched usage rule never prevents Dynamic refresh from accelerating. Dynamic rows retain their existing first-matching-row semantics. Quiet hours and failed-request retry delays remain scheduling gates. Cursor Models and Other Models share one rule and request; either can accelerate that family. Existing separate Cursor rules migrate to one: preserve any enabled rule, or use the lowest threshold and shortest interval if both were enabled; retain Grok independently. Grok is scheduled independently. Normal fixed polling continues to refresh both families together when no threshold rule is active. Quiet hours suppress all timer-driven requests. Manual and menu-open refreshes remain possible. Failed automatic requests wait at least five minutes before another automatic attempt for the affected family, including HTTP rate-limit errors. This is a conservative local retry delay; the client does not currently interpret provider Retry-After headers.

Decision 2026-11-15: Codex window rules appear directly below Grok in “Refresh faster at high usage” and use the same toggle, threshold and interval controls. Manual Codex refresh, status and errors remain in the main Refresh section. Decision 2026-11-15: when Codex is enabled, Refresh Codex appears with Refresh all, Refresh Cursor and Refresh Grok Bot, wrapping to a second row when necessary; its sign-in and in-progress guards remain. Native layout verification is pending. Future supported providers, including Perplexity, place their high-usage rules in this same section after existing providers, matching these controls when their data supports them. This is a placement contract, not an implemented Perplexity integration. Running-app acceptance remains pending.

- [ ] Verify the shared section with Codex disabled, enabled with multiple windows, and with rules toggled and edited; confirm manual Codex refresh and errors remain available.

## Panel failure chrome

Decision 2026-11-17: the dropdown shows at most one refresh-failure notice below the chart, in discrepancy notice chrome, naming the providers that failed. Previous readings stay; failed meters dim; only those providers’ age badges (and Refresh all when any failed) use amber warning chrome. Auth / Codex sign-in errors stay with their controls. Live offline acceptance pending. Detail: [Codex quota](codex-quota.md).

## Settings placement

Decision 2026-11-14: 0.20.0 places refresh status, manual actions, rate and Dynamic schedule, wake, quiet hours, and high-usage rules under Settings → Refresh. Account retains Cursor authentication and activity diagnostics. The split is implemented; running-app layout verification remains pending.

## Acceptance and verification

- [ ] Verify the six tabs and expanded Refresh controls fit and remain usable in the running app; confirm account and refresh errors are visible alongside their respective actions.

- [ ] Configure and persist quiet hours, wake behavior, and family rules; verify controls, typing, and vertical dragging in the app.
- [ ] Test daytime and overnight boundaries, including equal times and local timezone. Automated policy tests cover the boundary arithmetic with a fixed timezone; running-app timezone behavior remains to verify.
- [ ] Verify timer, manual, menu-open, wake and discrepancy-driven paths across quiet hours.
- [x] Verify fastest-rate precedence in the planner: both one-minute/five-minute orderings, Dynamic acceleration while a slower usage rule stays active, and a slower usage rule against fixed polling. Regression coverage: `AutomaticRefreshPolicyTests`.
- [ ] Verify multiple active rules, shared requests, Dynamic and fixed cadences, threshold persistence, corrections, reset rollover and missing or stale data.
- [ ] Verify failed automatic requests respect the retry delay and do not spin; check provider rate-limit behavior.
- [ ] Run `make test` and check the candidate in the running app before marking either issue resolved. `make test` passed on 2026-11-14; running-app checks remain outstanding.

2026-11-14, RC5 interaction verification: the shared native numeric control was exercised in an isolated macOS window using the shipping control source. Upward drag changed 90→94; downward drag returned 94→90; typing and committing 75 preserved both digits; dragging the focused field changed 75→79. Full Settings layout and scheduler acceptance remain separate checks.


Decision 2026-11-15: compact dropdown provider freshness badges replace their age with the refresh icon using the same clipped downward slide on hover or keyboard focus. The icon remains stationary until the provider is refreshing, then rotates only while the request is active. The leading Refresh All button performs the same clipped downward icon transition on hover or focus, stays stationary afterward, and rotates while its coordinated all-provider refresh is active. It remains in its hovered state after the request completes without accepting duplicate refreshes. Both use the same blue/white hover treatment; Reduce Motion suppresses slide and rotation. See the approved prototype `.scratch/quotai/window-prototypes/locked/refresh-badge-motion-2026-11-15/`. Candidate 0.22.0-rc.2 passed `make test`; a seeded native preview with simulated reads showed centered rotation throughout Refresh All and Codex-only refresh. Live-account, hover/focus and Reduce Motion acceptance remain pending.

- [x] On 2026-11-15, `make test` passed and the seeded native preview showed a Cursor refresh in progress and then returned the badge and Refresh All control to their idle accessibility states.
- [ ] Verify the complete slide and rotation visually for Cursor, Grok, Codex and Refresh All, including Reduce Motion and live network refreshes.

Decision 2026-11-15: a refresh arrow spins only while its corresponding request is active. Candidate 0.22.0-rc.3 isolates rotation from the slide transition and stops the rotation timeline on completion or when Reduce Motion is enabled. The reported rc.2 recording showed repeated badge motion after refresh. On 2026-11-15, the seeded native rc.3 preview showed Cursor-only and Refresh All enter the in-progress state, return to idle after the simulated requests, and remain visually still on a later check. `make test` passed. Live network failure and Reduce Motion verification remain pending.

- [x] In the seeded native preview, verify that Cursor-only and Refresh All stop animating after the simulated requests complete and remain idle after the pointer moves away.
- [ ] Verify individual Grok and Codex refreshes, live network failures and Reduce Motion in the running app.

Decision 2026-11-15: revise the earlier stop-at-completion motion. Provider refresh badges rotate steadily during the request and for one second after completion, then settle and transition gently back to age text; a later pointer or keyboard re-entry can reveal the refresh icon again. Refresh All rotates in place for the same period and returns to its original icon without sliding. A new refresh during the finishing period keeps the spin continuous. Reduce Motion suppresses rotation and sliding. On 2026-11-15 the seeded rc.4 native preview showed a provider refresh and Refresh All running, continuing visibly after request completion, and returning to their resting presentation; make test passed. Live failure, repeat-click and Reduce Motion checks remain pending. See the copied experiment `.scratch/quotai/window-prototypes/experiments/refresh-smooth-tail/`.

- [x] Check single-provider and Refresh All busy, finishing and rest states in the seeded native preview.
- [ ] Verify exact timing, retry during the finishing period, live failure and Reduce Motion in the running app.

Investigation 2026-11-15: Cursor credential resolution and post-fetch Keychain saves ran synchronously on MainActor; these are blocking I/O candidates, although live timings were not measured. Candidate rc.5 runs these operations in detached tasks and renders arrow rotation through Core Animation rather than main-thread TimelineView updates. Network reads were already asynchronous. History writes, discrepancy processing and chart updates still include main-actor work; full live performance profiling remains pending. The motion contract is unchanged.

Verification 2026-11-15: rc.5 passed `make test`; seeded native Cursor-only and Refresh All checks showed centered layer rotation and return to age/idle. The preview uses simulated delays and does not establish live Keychain latency or whole-panel responsiveness. No live timing measurement has been claimed.

Decision 2026-11-15: preserve the refresh symbol’s natural aspect ratio within its square 11 pt rotation frame. AppKit measured the selected arrow.clockwise symbol at 10 × 12 pt; filling a square stretched its geometry. Candidate rc.6 uses centered aspect-fit rendering; the animation timing is unchanged. `make test` passed and the corrected icon was checked during a seeded native Refresh All operation on 2026-11-15. User visual acceptance remains pending.

Decision 2026-11-16: use the existing dropdown prototype SVG path for native refresh arrows, preserving its circular arc and 16 × 16 proportions. `make test` passed and the seeded native Refresh All preview showed the circular arrow on 2026-11-16.
