# Tech specs — QuotAI

Candidate decision 2026-12-10 (0.29.1): `ProviderQuotaCardsView` renders the Deals header control from `store.cursorModelDeals` gated by `cursorModelDealsEnabled`: a bright solid-green tag-icon button while `CursorAvailableModels.unseenDeals` is non-empty against the persisted seen signatures (`CursorBenchPreferences.seenCursorModelDealsKey`, newline-joined `@AppStorage`), then a dim icon-only toggle whose background encodes card visibility (pale shown, none hidden) and flips on hover. One persisted show/hide state (`CursorBenchPreferences.showCursorModelDealsKey`, default shown) drives the meters card and both bench Deals blocks, so the header button and the in-block chevrons stay in sync across views; the meters card additionally waits until its deals are seen. Clicking with an unseen deal marks signatures seen (retained union), shows the cards, and sets a session highlight threaded into `CursorBenchFavouritesView`/`CursorBenchRankingsView` → `CursorBenchDealsReferenceRow.isHighlighted` (forces expanded, green stroke/fill). In the meters view, seen active deals render above the bars by reusing `CursorBenchDealsReferenceRow` highlighted (each row adding `CursorModelDealMatcher.freeDurationText` parsed from the badge label), with score ranges from the resolved full catalog loaded via `CursorBenchCatalogLoader` once a seen deal exists; the seen set prunes whenever the active deal signatures change. Acceptance: with an active deal, the Cursor card header shows the bright button; click → outlined card above the bars in meters (or outlined Deals block in place in Rankings/Favourites) and the icon dims while the card stays toggleable; relaunch keeps the dim icon and the remembered show/hide choice; when the deal ends the control disappears. Running-app verification pending.

Decision 2026-12-10 (0.29.0): `MidWindowQuotaResetStore` retains used-% cliffs and `CodexEarlyWindowReset` records while their old meter/account window remains active or compacted. `CodexEarlyWindowResetDetector` compares consecutive ordinary weekly schedules and uses original readings for observed drops; absent evidence yields a possible reset, not an invented usage reading or timestamp. Legacy compact ends require corroboration from original samples or Codex observations. `HistoryChartWell` marks a short amber band from the last plotted reading of the old window to the first plotted reading of the successor window and shades the superseded remainder gray in the old window, distinguishing its scheduled end from a reset time. Original full-resolution readings can recover missing used-% events on launch. See the [reset contract](../.scratch/mid-window-quota-reset/spec.md). Running-app acceptance is pending.

Decision 2026-12-08 (0.29.0): Rankings draws score gridlines and inset labels at the chart proxy's Y positions, the same coordinate mapping used for points and hover. Acceptance: compare a point just below 30% and one just above it with the 30% gridline; repeat after filtering and X zoom. Running-app verification is pending.

Decision 2026-12-07 (0.28.1): `ProviderQuotaCardsView` adds **Models:** and the selected prototype's 12 pt star and trophy glyphs to the existing Favourites and Rankings `QuotaSubtleToggle` controls. Their storage keys, mutually exclusive selection, hover chrome and accessibility states remain unchanged. Acceptance: in Cards, open each view, switch between them, close the active view, and check light and dark appearance; user reported running-app checks passed.

Decision 2026-12-07 (0.28.1): shared `reduceTransparency` UserDefaults preference drives SwiftUI app-owned window surfaces and chart/dial tips. Solid surfaces use the dynamic macOS window background color; the default preserves the existing materials and glass. System window chrome remains outside this preference. Acceptance: light/dark, toggle, reopen and relaunch checks in the app; user reported running-app checks passed.

Decision 2026-12-05 (0.27.1 candidate). History Events discrepancy cluster rows show the date period from earliest to latest event, right-aligned. A single event shows its timestamp. Reset rows and selected reset captions show the interval between the last reading before the drop and the first reading after it, rather than an exact reset time. Use the shared date rules, including a compact form without “(today)” when needed.


Decision 2026-12-05 (0.27.1 candidate). Quota History window date ranges use local calendar dates and 24-hour time. Same-day windows show the date and both times; when the hour matches, the ending hour is omitted. Longer ranges show day and month only where needed, with the year at the end or at both ends across years. Dates in the current year omit that year, including on either side of a cross-year range. A date occurring today remains visible with an optional “(today)” annotation. History rows omit the annotation if the available width cannot fit it. Periods spanning dates with an endpoint today place each 24-hour time after its date. A missing end shows the start date and time.

Candidate decision 2026-11-15: icons inside menu-bar rings draw at 50% opacity with per-icon insets from the innermost usage-ring opening: Cursor 0.55 pt, Grok 0.6 pt and Codex 0.7 pt (decision updated 2026-11-15 from a shared 0.5 pt), including nested and Codex rings; beside-meter icons and center text retain their existing opacity. Running-app verification is pending.

Candidate decision 2026-11-15: adjacent ring image groups overlap their transparent image padding to preserve the same 3 pt slot-to-slot spacing across Cursor, Grok and Codex; the authentication-symbol and bars layouts retain their own spacing. Running-app verification is pending.

Candidate decision 2026-11-14: menu-bar timeline rings use 1.6 pt elapsed stroke, 3.2 pt single usage stroke, 0.8 pt separation, 10 pt center opening, and a 21 pt slot (21.2 pt visible diameter). Codex windows use matching geometry and an elapsed ring when reset and duration permit; running-app visual verification is pending.
Last updated: 2026-11-14

**0.21.0** adds `CodexNativeClient`, `CodexQuotaStore`, shared matrix presentation and core `CodexQuota` parsing/rules. Native browser OAuth and URLSession quota reads use a separate `codex-oauth` Keychain item; no CLI/helper is required. Codex joins `QuotaStore`'s one-shot timer independently of the two existing Connect families. See [the Codex contract](codex-quota.md) for exact source boundaries, secret handling, behavior and pending acceptance.

Locked target 2026-11-15: optional segmented menu-bar elapsed rings use the wider-gap prototype treatment. See the [segmented elapsed ring contract](segmented-elapsed-ring.md) for scope, open details and pending acceptance; implemented for 0.23.0; the supplied menu-bar appearance was approved, with remaining acceptance checks pending.

Candidate decision 2026-11-29 (extended 2026-12-01). Menu-bar styles are Bars and Rings. App startup migrates all legacy ring styles to Rings and preserves their Cursor nesting choice unless a separate Cursor nesting preference already exists. The combined Codex ring preference and ring readings apply only in Rings mode. Settings → Display → Codex binds the existing visibility preferences directly to the Codex store. Advanced chart lists use ascending record dates and an initial bottom scroll anchor. Codex observations and ratio records join by account and matching reset time. Discrepancy events map to the Cursor billing period. Mid-window quota resets use `MidWindowQuotaResetDetector` / `MidWindowQuotaResetStore` (`mid-window-quota-resets.json`) and map to plotted meters. Count bubbles within the Advanced tabs control `disc`, `codexWindows`, and `quotaResets`. All continue to use `paceHistoryHiddenLayers`. Showing a layer selects its tab. Tab labels independently set the open list, and the open list is optional. Hiding a layer preserves the open list and any selected record. The Advanced disclosure gates those layers, their selection marks, and discrepancy chart hit testing without changing the stored preferences.

Candidate decision 2026-12-04 (0.27.0). Header **History** sits beside the pace-chart toggle. Live pace disclosure lists only current-week Codex 5-hour windows and gates teal `codexWindows` bands via `paceHistoryHiddenLayers`; Live no longer plots discrepancy or mid-window-reset bands. `QuotaHistoryModel.Mode` adds **Events**; `HistoryChartWell` reads full archives from `QuotaStore` and applies select-to-browse + highlight through `QuotaHistoryModel` (deep links re-apply after History `reload`). Live discrepancy / mid-window-reset notices call `openEvents(...)`.

Follow-up 2026-12-04 (0.27.0-rc.17): `LiveQuotaPanelNotices` gates Live below-chart discrepancy / mid-window-reset notices to current live windows (Cursor period timestamp; meter + `periodStart` match with the same jitter as reset detection).

Candidate decision 2026-12-04 (0.27.0-rc.2). While Events browses a Codex weekly curve, `HistoryChartWell` paints soft teal bands for 5-hour rows (Live soft/selected opacities) before the selected-event highlight. The Events 5-hour list groups by weekly chart window with collapsible headers.

Candidate decision 2026-12-04 (0.27.0-rc.3). `QuotaHistoryModel.selectEventsTab` clears Events row/cluster selection, ensures the browsed curve for the tab (`ensureCodexWeeklyBrowsed` / `ensureCursorFamilyBrowsed` / `ensureResetBrowsed`), and publishes an overview caption. Soft bands for the active tab are computed in `HistoryChartWell` (5h teal, discrepancy purple clusters for the browsed Cursor/Other meter only, reset amber for matching `periodStart`). `EventsSelection.discrepancyCluster` highlights a cluster span; the Discrepancies list groups by `windowContaining` then `CursorDiscrepancyClusterer.cluster`.

Candidate decision 2026-12-05 (0.27.3). `ensureResetBrowsed` keeps the browsed window only when `hostsResets` is true; otherwise it browses `windowMatching` for the first (newest) reset event that has a saved curve, then falls back to current/first Cursor Models.

Candidate decision 2026-12-06 (0.27.4). Live `PaceHistoryChart` no longer takes or tips discrepancy clusters. `HistoryChartWell` tip appends discrepancy event lines while Events → Discrepancies is open, using `eventsDiscrepancyClustersForBrowsed` (same clusters as soft purple bands).

Candidate decision 2026-12-04 (0.27.0-rc.4). Expanding a collapsed Events → 5-hour week header calls `browseFiveHourWeek` (browse that curve, clear row highlight). Soft teal bands use the browsed week’s list-group rows, not every archive row that merely intersects the period.

Candidate decision 2026-12-04 (0.27.0-rc.5). Events → Discrepancies: selecting a cluster row does not expand children (chevron-only); the selected badge includes the chevron. Selecting a child event still reveals its cluster.

Candidate decision 2026-12-04 (0.27.0-rc.6). Events soft-plot overview omits the “N events in this window” caption; `eventsCaption` is only for row/cluster selection.

Candidate decision 2026-12-04 (0.27.0-rc.7). Live `PaceHistoryChart.fiveHourOpen` is panel-bound; `MenuBarWindowPanel` omits the notice stack while that disclosure is open.

Candidate decision 2026-11-28. The optional Codex split status item combines eligible visible 5-hour and weekly windows by duration. Independent ring-reading preferences color the remaining suffix of the same clockwise boundary and drive the beside percentages. See the [Codex quota contract](codex-quota.md).

Candidate decision 2026-12-01; wait-motif paint 2026-12-02 (reveal = Codex-only 2026-12-02). Exhausted ordinary ≈5-hour Codex windows drive a local-clock Rings lockout reveal (`CodexFiveHourLockoutReveal` seed in UserDefaults `codexFiveHourLockoutSeed`). `exhaustedAt` prefers the first pace-history sample with used ≥ 100 for that window; late first-notice seeds are upgraded. `RingIcon` paints `.waitMotif` (crown/pushers + `WaitMotifCoffeeV3` cutout on the unrevealed cover only — all vanish with that cover): absolute by-level critical red cover (`#fc8780`), absolute monochrome gray cover (`#c5cad3`); revealed pie is Codex only in beside-countdown grey (`#9aa3b5`) with no face fill. Lockout countdown stacks beside the dial, right-aligned (`hh` / `:mm` when ≥1h, else `mm` / `:ss`). See [codex-quota](codex-quota.md).

## Authority and status

Read with [product requirements](pr.md). The [Cursor discrepancy contract](cursor-discrepancies.md) records the verified 0.19.3 behavior and separately identifies open warning-policy questions.

## Stack

- macOS 14+, Swift 5.10 project settings, SwiftUI/AppKit menu-bar window panel, Swift Charts, XcodeGen
- Bundle id prefix: `dev.marotron.QuotAI`
- `LSUIElement` menu-bar app (no Dock icon)

## Fetch

- Primary: Connect Bearer
  - `POST …/GetCurrentPeriodUsage` → `planUsage.autoPercentUsed` for Cursor Models, `planUsage.apiPercentUsed` for Other Models, `billingCycleStart` / `billingCycleEnd`
  - `POST …/GetSandUsageStatus` → Grok `usagePercent`, reset/start when present
- Refresh: `POST …/oauth/token` with documented Cursor client id
- Scopes: all / Cursor / Grok. Missing Other yields unavailable; missing required Cursor usage is a parse error. Grok eligibility checks can yield unavailable instead of zero.
- Cookie REST fallbacks are not an implemented runtime path.

## Secrets

- Runtime: Keychain only (see `docs/pr.md`)
- Import: read-only SQLite `state.vscdb` ItemTable keys `cursorAuth/accessToken`, `cursorAuth/refreshToken`

## Verification seams

| Seam | Kind | Notes |
|------|------|--------|
| Quota response parsing | pure | Map Connect JSON → domain meters; missing Grok → unavailable |
| Burn-rate / pace | pure | `PaceCalculator` from locked formula |
| Menu presentation model | pure | Map meters + settings → bar title / dropdown rows |
| Menu pin layout | pure | `MenuPinLayout.sections(isOn:)` — pinned rows grouped in `MenuPinGroup` order, empty groups hidden; `MenuPinDensity` columns (Compact 2, Normal 1) ([`MenuPinLayoutTests`](../QuotAICore/Tests/MenuPinLayoutTests.swift)) |
| Smart pace alert bands | pure | `PaceAlertBands` over/under corridors; curve dials linear→parabolic (under mirrors across even pace; clamp to endpoint parallels). Cursor new-install default `40/99/40/99/35/35`; Grok seed `35/85/40/90/20/20`; Gate 0 linear fixture `25/95/25/95/0/0` |
| Alert family | pure | `PaceAlertFamily` — `cursor`/`other` share Cursor profile; `grok` has its own |
| Alert thresholds store | pure | `PaceAlertThresholdStore` — Cursor legacy keys + `grok*` keys |
| Period duration tips | pure | `PeriodDuration` — live `periodEnd − periodStart` for Settings badge / dial / chart tips |
| Alert decision | pure | `PaceAlertDecision` meters + per-family thresholds + channels → blink/notify/email + signature |
| Alert cooldown | pure | `PaceAlertCooldown` edge + cooldown suppress |
| Pace chrome | pure | `PaceChromeResolver` — corridor quiet → green; under/over/exhausted → status tint and optional blink. The AppKit quota palette uses the light Cards swatches, with grey overriding pace on failed or unavailable readings. ([docs/pace-chrome.md](pace-chrome.md)) |
| Alert message builder | pure | `AlertMessageBuilder` subject/body |
| Dynamic refresh schedule | pure | `RefreshSchedule.interval(periodEnds:now:)` — per-family period ends, first step strictly under the threshold; bad or duplicate JSON → default |
| Per-meter refresh planner | pure | `RefreshPlanner` due families + next fire from shared schedule/fixed minutes and dual last-fetch times |
| Automatic refresh policy | pure + app scheduling | 0.20.0 quiet-hours and shared Cursor/separate Grok threshold rules; choose `min(normal interval, active usage interval)` per family, reevaluated as reset approaches; exhausted used ≥ 100% with a future reset forces a 15-minute cadence via `ExhaustedQuotaRefresh` (overrides Fixed/Dynamic/high-usage); see [automatic refresh](automatic-refresh.md) for boundaries and verification |
| Last refresh status line | pure | `LastRefreshStatus.line` — `Last refresh: Cursor {HH:mm} · Grok Bot {HH:mm}` (24-hour; `—` when nil) |
| History / chart model / filtering / downsampling / zoom / tips / end-annotation layout | pure + persistence | Preserve source samples independently of rendering; period rollover, series filtering, session zoom math and hover content; `PaceHistoryEndAnnotationLayout` vertically staggers Live end Icons/Labels by plot proximity and chooses their side based on available plot space (tip dots stay on data). Candidate 2026-12-09; running-app visual acceptance pending. |
| Mid-window quota reset detect / store | pure + persistence | `MidWindowQuotaResetDetector` (≥5.0 used-% drop, same period start + meter jitter); `MidWindowQuotaResetStore` file-backed events with dedup and one-shot history backfill |
| Cursor activity parser | pure | Runtime records → UUID/start/model, conversation/routing evidence and latest observed activity (`endedAt`); evidence survives incremental merges |
| Cursor log reader | filesystem | Test real incremental byte offsets, continuation after relaunch, incomplete lines, and truncation; app reader compiled into core test target |
| Cursor discrepancy reconciler | pure | Five-minute grace, 15-minute plateau lookback and 20-minute unattributed lookback; interval matching, observation coverage, verified billing, active free-deal exclusions and long-turn pending |
| Cursor activity store | persistence | Current-period turns, snapshots, events and billing checks/throttle; period rollover preserves log offsets/backfill flags and clears period-scoped evidence |
| Selective billing planner/parser/correlation/client | pure + network adapter | Bounded windows/pages, cache/throttle/backoff, explicit chargeability, unique associations, full-interval coverage and retry-safe behavior; URLProtocol exercises the adapter |
| Discrepancy snapshots / clustering | pure | Backfill Cursor/Other snapshots from history; cluster warning-eligible results only under the target contract |
| Network + Keychain + SMTP + UserNotifications / app UI | integration/manual | Thin adapters; unit tests do not establish live provider behavior or visual correctness |

## Modules

- `QuotAICore` — pure parse + pace + presentation + alert seams (unit-tested)
- `QuotAI` app — menu-bar window panel, Settings/About, Keychain, `state.vscdb` import, Connect `URLSession`, local log reader, notifications/email adapters, open Spending URL
- Settings groups Cursor authentication and activity diagnostics under Account, and refresh status, actions, and scheduling under Refresh in 0.20.0. The split retains existing settings bindings; running-app layout verification is pending (decision 2026-11-14).
- `QuotAIPanelPreview` — separate target with seeded meters and temporary stores; does not write production history. `.scratch/` prototypes are not production dependencies.
- `project.yml` defines targets/settings. `make project` regenerates the Xcode project; `make test` regenerates then tests the QuotAI scheme.

## Live fetch (app adapters)

- Keychain SoT → if empty, one-time import from Cursor `state.vscdb`
- Connect: `GetCurrentPeriodUsage` + `GetSandUsageStatus`; oauth refresh on 401
- Auth fail → one DB re-import, then quiet menu recovery (Re-auth / Paste / Open Spending)
- History: append every successful meter sample; live `%` / time to reset on each update. JSON history, not a daily UserDefaults sample.
- Manual Refresh all / Cursor / Grok, fixed polling (default 10 min; 5/10/15/30/60 choices), independent per-family dynamic scheduling, wake refresh, and panel-open refresh when stale
- On successful refresh → `PaceAlertOrchestrator` (decision → cooldown → notify/email)
- Optional discrepancy detection reads local `Cursor Agent Host*.log` incrementally off the main actor, using saved offsets and known turns. Recent starts shorten planned Cursor polling to roughly one minute during grace; cadence does not prove billability. Verified Free, active free-deal and outside-billing turns are filtered before warning surfaces are updated.
- Optional Cursor model-deal detection (off by default) reads picker metadata via `AvailableModels` after a successful Cursor refresh, at most hourly. `CursorAvailableModels` (QuotAICore) parses `models[].modelPickerBadges[]` tolerantly (numeric or string enum spellings), diffs against `cursor-models-snapshot.json` in Application Support, and reports started deals plus — against a previous snapshot only — new models. `CursorAvailableModelsClient` is the bounded async adapter mirroring `CursorUsageBillingClient`. Failures keep the prior snapshot and never interrupt meter refresh; no model is ever run and no local Cursor cache (`state.vscdb`) is read for this feature.

## Refresh, history, and pace details

`QuotaStore` coordinates fetch application, history writes, rescheduling, alerts, and background reconciliation. RunLoop timers/wake handling drive polling; clock updates retune schedules without themselves fetching. `RefreshPlanner` tracks Cursor and Grok separately; fixed mode refreshes both.

The header refresh and version button bounds share the 7 pt panel content inset with the card borders. Layout icons, status dividers, and the version chip share one 6 pt gap (bare 1 pt dividers; updated 2026-12-06). Warnings have 14 pt left and right insets, 8 pt top padding above the notice stack, a 6 pt icon gap, and an 8 pt gap between rows in both Cards and List layouts (updated 2026-12-04).

Default dynamic schedule: reset strictly under 1 h → every 1 min; under 3 h → 5 min; under 6 h → 10 min; under 12 h → 15 min; under 24 h → 30 min; otherwise 60 min. Invalid stored schedules revert to defaults.

The 2026-12-01 reset backfill and pruning policy in the historical description below is superseded by the 2026-12-10 candidate decision above.

History/diagnostic files are `~/Library/Application Support/dev.marotron.QuotAI/pace-history.json` and `cursor-activity.json`. Optional experimental Codex closed-period ratios use `codex-5h-weekly-ratio.json` (genuine samples retained, with evidence-backed corrections to understated weekly baselines; idle peak-zero artifacts purged on load; see [codex-quota](codex-quota.md)). Decision 2026-11-25: Codex window observation summaries use `codex-window-observations.json` (account-scoped; retained until manually trimmed; purged on disconnect/disable/new sign-in; appended on successful validated Codex reads; idle unstarted ≈5h windows with used % ≤ 0 are skipped and purged on load; not derived from pace samples or 5h→7d ratio). Candidate decision 2026-12-01: mid-window quota resets use `mid-window-quota-resets.json` (detect after successful `PaceHistorySampleStore.append` when recording is on; one-shot backfill from active + previous full-resolution series; prune with those retained periods; cleared with Settings → Account quota history delete). `PaceHistorySampleStore` stores meter ID, raw used/elapsed %, observation timestamp, and period start. A changed period start rolls that meter's active series. Codex allows up to 60 seconds of anchor jitter and reads the current and previous full-resolution weekly series for split-window accounting. See the [retained weekly readings contract](codex-quota.md#retained-weekly-readings-and-5-hour-rollover-0251-candidate). Quota archive decision 2026-12-01. On rollover, retain the most recently completed period at its original resolution and write a 100×100 chart summary for every completed period. New archives use 1% steps from 0% through 100% on both axes. Each elapsed column stores the last observed value in that column or a missing marker. The compact array uses 101 bytes before JSON encoding. The reader still supports the original 100-position grid. Current periods keep original readings. Charts connect saved readings within a window using linear interpolation. They do not extrapolate outside the saved span. Existing Grok and Codex backups are imported into `pace-history-archive.json`. The pace chart’s Quota history control opens History and Compare. Both use the existing in-memory history store and the signed-in Codex account. Window metadata is loaded for browsing, and each trajectory is decoded and downsampled when selected for the chart. The menu and detached SwiftUI window share session-only selection and curve styles. Detaching returns the menu to Live pace, shows a Dock icon (`.regular` while the Quota Chart is open), and Live pace offers Focus chart when that window is not key; Return to menu reattaches History into the panel. Hover readouts use the saved samples or explicitly approximate interpolation; outside the recorded span the readout is unavailable. Codex chart summaries do not feed weekly estimates, and completed Codex readings stay scoped to the validated account. Settings → Account shows the total bytes of quota-reading files and can delete current and completed readings with explicit confirmation. The same section has default-on switches for recording quota history and retaining each previous window at full resolution. Turning recording off pauses chart writes, Codex window observations and ratio tracking, and Cursor discrepancy tracking while live meters keep refreshing. Cursor reconciliation starts a fresh baseline when recording resumes and keeps older results. Turning full-resolution retention off leaves the saved copy intact until the next completed window for that meter, at which point its compact history remains. Re-enabling the switch applies to subsequent completed windows. Activity state retains only the active Cursor period; log offsets and completed format migrations survive rollover. Credentials remain in Keychain and settings in UserDefaults.

`PaceCalculator` computes `(used / 100) / t`; elapsed duration has an early clamp of `periodDuration / (24 × 30)` and the fraction is capped at 1. Used ≥100 is exhausted; invalid period data yields unavailable pace. Panel ratio text is neutral. Corridor geometry separately drives significance; Cursor/Other share one profile and Grok another.

Chart downsampling/zoom do not rewrite stored samples. X zoom is session-only, capped at ×10, retained across history remounts and cleared on panel close. Each family's corridor is drawn separately. See [pace chrome](pace-chrome.md) for colors/blink.

## Discrepancy reliability

The normative [detail contract](cursor-discrepancies.md) requires per-turn routing evidence, separate quota eligibility, interval matching, observation coverage and persistence/presentation migration. RC5 extends the runtime boundary, with user approval, to selective `GetFilteredUsageEvents` requests for unmatched activity. No CSV import is added. `CursorUsageBilling` provides pure planning/parsing/correlation, and `CursorUsageBillingClient` is the bounded async adapter. The store persists per-turn evidence and a lookup throttle; local conversation IDs are backfilled once. The detector serializes passes and filters explicitly non-chargeable turns before chart/notification results are published. Resource limits, retry/cache rules and ambiguity behavior are normative in the detail contract.

Follow-up ground truth: 6 November / cluster 1 is user-confirmed genuine. Replay validation must preserve that positive case while removing known later false positives. Blanket suppression of adequately observed no-increase results is withdrawn; their automatic warning eligibility remains unresolved in the detail contract. Do not encode dataset dates/UUIDs as runtime exceptions.

Parser/store types retain optional `routingReason`; exact `byok-connect-routed` sets `isOutsideCursorBilling` except for the stored `auto`/`default` pool, which stays Cursor-billed via Connect fallback (2026-12-11). Parser, reader and store merges retain that evidence and preserve longer activity intervals. Normalization retains routing metadata. Reconciliation filters external turns in both directions; recent-turn polling acceleration also ignores them. Legacy caches decode with unknown reasons and trigger one retained-log rescan through `didBackfillBillingRouting`. The flag is saved only after successful enumeration/reads and persistence; failed scans/saves remain retryable. Replacing reconciled events removes stale BYOK warnings. This behavior is included in 0.19.3.

Active-interval overlap is used in both matching directions. Missing-increase eligibility requires valid same-meter readings at/before the start and at/after latest observed activity plus grace, and elapsed wall-clock grace. `endedAt` remains latest observed activity, not verified completion. Verified non-chargeable usage is excluded; broader warning wording remains open. Cancellation/action type alone is not a safe billing classifier. Hover used-% readings and corridor thresholds use fixed two-decimal formatting; source data is unchanged.

The reader processes complete lines and saves activity before offsets. Migration associates metadata with retained UUIDs, preserves longer activity intervals, and recomputes replaceable events to remove obsolete warnings.

## Release and specification maintenance

Zoom geometry uses `PaceHistoryChartDownsample.zoomSamples` to crop source readings with context on either side and remove only exactly collinear middle points for the line. No LTTB limit or Y quantization applies while zoomed. Quota series `LineMark`s always use `.linear` to match `PaceHistoryInterpolation` and keep reading discs on the stroke (overview previously used `.monotone`, which overshot between vertices). Overview still LTTB-reduces for mark count; reading marks come from those line vertices. Zoomed reading marks still choose candidates from the full in-domain series (so plateau points the line thins remain eligible) but keep the same ~5 pt plot spacing as overview — marking every stored sample hung Charts during brush select on dense history. Spaced selection always retains local peaks/valleys. Each reading uses one composite `PointMark`. Swift Charts clips drawing to the plot box, so there is no side-pad spill veil — an empty-pad wash previously read as white strips over the quota line and inset Y labels. As of 0.20.0 (2026-11-14), hover PointMarks use 0.25 color opacity. Regression checks compare zoom geometry to raw values, including between samples and beyond the former 200-point budget.

The shared `release-versioning` skill defines the RC-first lifecycle; [the local adapter](../.cursor/rules/versioning.mdc) maps it to QuotAI. `project.yml` holds numeric marketing version, build, and `INFOPLIST_KEY_QuotAIReleaseCandidate`. `ReleaseVersion.label` formats the RC suffix for About/panel, leaving Apple's bundle short version numeric. The changelog parser renders Unreleased alongside historical dated entries. Tagged packaging requires candidate 0 and a matching plain `vX.Y.Z`; release CI skips prerelease tags. Candidate adoption is working-tree code, not a release.

PR/main run `make test`; signed `v*` tags run test → DMG → release. See [CI/CD](agents/ci-cd.md) and repository versioning rules.

Update product/technical/detail contracts in the same change set as behavior changes. Keep agreed targets marked pending until acceptance checks pass. Research supports the contract; it is not an alternate specification. Documentation-only changes need no app version bump.


Decision 2026-11-15: the dropdown renders Codex windows in the shared meter matrix and routes header refresh controls through existing provider stores; see [Codex quota contract](codex-quota.md). Seeded native light/dark previews were checked; live refresh and edge-state acceptance remains pending.

Decision 2026-11-15: provider-specific high-usage rule bindings share the Settings → Refresh section and control layout; Codex retains its per-window state and scheduling. See [automatic refresh](automatic-refresh.md).

Decision 2026-11-15: Codex window IDs extend the pace-history sample store and chart filter while preserving existing serialized Cursor/Grok IDs. New sign-in and disconnect clear Codex history; see [Codex quota contract](codex-quota.md). Candidate 0.22.0 passed core tests and a seeded native chart preview; live acceptance remains pending.

Decision 2026-11-15: compact freshness and Refresh All animation reflect the corresponding refresh state, honor Reduce Motion, and do not spin solely on hover; see [automatic refresh](automatic-refresh.md).

Decision 2026-11-15: refresh-button rotation is limited to the corresponding active request and must stop at completion, without repeating its slide transition; see [automatic refresh](automatic-refresh.md). Candidate rc.3 passed Cursor-only and Refresh All seeded native preview checks; live failure and Reduce Motion acceptance remain pending.

Decision 2026-11-15: refresh indicators continue rotating for one second after completion and settle; provider badges return gently to age text and Refresh All rotates in place. This revises the earlier immediate-stop decision; see [automatic refresh](automatic-refresh.md). Seeded native busy, finishing and rest states were checked; live and Reduce Motion acceptance remains pending.

Candidate rc.5 (2026-11-15) moves Cursor refresh credential resolution and save off MainActor and drives refresh-arrow rotation with Core Animation. See [automatic refresh](automatic-refresh.md) for evidence and remaining profiling work.

Refresh-arrow rasterization preserves the SF Symbol aspect ratio inside the 11 pt square Core Animation layer (rc.6, 2026-11-15), avoiding non-uniform scaling. See [automatic refresh](automatic-refresh.md).

Decision 2026-11-16: native refresh arrows use the prototype SVG geometry rendered in the existing Core Animation layer; see [automatic refresh](automatic-refresh.md).

Decision 2026-11-16: the Codex blocked-usage notice is suppressed when an ordinary Codex window is exhausted; otherwise it appears below the chart after any discrepancy notice. See [Codex quota contract](codex-quota.md). Seeded native notice states verified 2026-11-16; live account acceptance pending.

Decision 2026-11-17: panel refresh failures use one below-chart discrepancy-style notice that names failed providers; failed meters dim and only those age badges (plus Refresh all) use amber warning chrome. Blocked-usage uses the same notice chrome. See [Codex quota contract](codex-quota.md). Shipped in 0.24.0; live offline acceptance pending.

Decision 2026-11-25: dropdown quota layout preferences (`quotaView`, `showPaceChart`, `pinShowQuotaViewSwitch`, `showWeekSessions`, `showMonthlyBilling`, `blinkIncompleteElapsedSegments`, `colorElapsedByCorridor`, `corridorMarkerStyle`, `washUnusedUsageTrack`, `showCurrentElapsedMark`) and Cards presentation live in the window panel; Codex monthly cycle bounds resolve from UserDefaults `codexPlanRenewalDate` via `CodexBillingCycleDates.resolve` (unavailable when unset). Optional **Color elapsed by corridor** (off by default) paints under/over used-% bands at the window’s current elapsed on Cards elapsed tracks from Alerts dials (`ElapsedCorridorRegions`; bar left = 0% used, right = 100% used; fill still clips by elapsed). Optional **Corridor markers** selects none, border lines, or 3 pt dots above Cards usage bars. The earlier `showCorridorBorderLines` preference supplies the default for existing installs. The elapsed corridor fills stay independent. Optional **Wash unused usage track** (on by default for new installs) applies a lighter status wash to the dim Cards usage span — right (unused) when highlighting used, left (used) when **Highlight quota left** is on; the bright side stays full saturation (on-pace = Apple deep `#2db84e`; dark grey track labels). **Progress edges (locked 2026-11-26):** Cards usage / elapsed / week-strip / monthly fills keep a straight vertical progress frontier; track shells may stay rounded — do not pill only the used region. See [`.scratch/codex-quota-utilization/spec.md`](../.scratch/codex-quota-utilization/spec.md) and `.cursor/rules/cards-bar-progress-edges.mdc`. Optional **Current elapsed mark** (off by default) draws a primary-color tick at the window’s elapsed fraction on Cards usage, elapsed, 5-hour-in-weekly, and monthly bars (`CardsBarNowMark`, same chrome as monthly Now). On usage bars the tick is dashed like the pace-chart **Ideal pace** diagonal (`[4, 3]`). Status: included in 0.25.0. See the native verification notes in the [prototype inventory](../.scratch/quotai/window-prototypes/manifest.json).

Decision 2026-11-25, location updated 2026-11-29; started rule refined 2026-12-06; read-stamp remaining 2026-12-06: Settings → Display → Codex `codexHideUnstartedFiveHourWindow` (default off historically; on for new installs) filters idle ≈5-hour windows from menu-bar and dropdown display via `CodexQuotaStore.displayWindows` / `CodexFiveHourWeeklyRatioWindows.isUnstartedShortWindow`. Idle means used % ≤ 0 (or missing) **and** remaining at the last successful quota **read** still ≈ full duration (60s slack). Used % > 0 **or** a shortened remaining on that read (e.g. 4h 55m) counts as started. Local wall-clock countdown on a stale floating `resetsAt` must not unhide the window or schedule the ≈5h post-reset pull. Raw `windows` remain for refresh, observations and billing. See [Codex quota contract](codex-quota.md).

Candidate follow-up 2026-12-09: `QuotaBlockedSiblingUsageBar` washes the yellow blocked remainder into the used span when the Cards wash setting is enabled and uses neutral track otherwise; its rails match. `QuotaElapsedSegmentBar` draws elapsed fill independently of the yellow exhausted remainder, including in corridor mode. Running-app visual acceptance is pending; see [Codex quota contract](codex-quota.md).

Decision 2026-11-29. The weekly Codex pace chart maps account-scoped 5-hour window observations onto the weekly elapsed axis. The optional closed-period ratio tracker pairs only ordinary Codex quota windows. See the [Codex quota contract](codex-quota.md).


Decision 2026-11-30: Display → Corridor markers chooses None, Border lines or colored Dots just above Cards usage bars. The dots fit between stacked usage bars at the existing spacing. Existing enabled border-line preferences remain enabled until explicitly changed.

Decision 2026-11-30. The earlier weekly deadline is derived at presentation time for the active ordinary 5-hour window. It stays due until refreshed, and never rewrites the short-window denominator or reset timestamp used by history, ratio tracking, or scheduling.

Decision 2026-11-30. Codex scheduling pulls an automatic read about 30 seconds after a started ordinary ≈5-hour `resetsAt`, beating a slower Fixed/Dynamic due time. Idle unstarted short windows are excluded; quiet hours and failed-request backoff still apply. Decision 2026-12-05: an exhausted Codex window (used ≥ 100%, future reset) forces a 15-minute automatic cadence until that reset. See [Codex quota](codex-quota.md).

Decision 2026-12-03. Cursor and Grok scheduling pull an automatic read about 10 seconds after a known `periodEnd`, beating a slower Fixed/Dynamic due time. Quiet hours and failed-request backoff still apply. See [automatic refresh](automatic-refresh.md).

Pace charts draw spaced target discs (quota-colored plate + thin ring + solid core) at retained samples; series end tips keep the original halo+core markers. A legend Readings chip toggles the mid-line marks without affecting end Icons/Labels. History / Compare / Events reuse the same mark style and `paceHistoryHiddenLayers` Readings preference (chip beside Ideal pace; marks sit on the plotted downsampled stroke). Trajectories connect the available readings across polling intervals. Tooltip values interpolated between readings or reconstructed from a 100×100 archive have an asterisk and a single Estimated footer. Native Charts approximates own-line knock-out with a window-background underlay rather than destination-out compositing.

Decision 2026-12-03 (0.26.3 candidate): Readings marks default to hidden for new preferences; reset bands span the known pre-drop to post-drop interval; the Advanced Codex tab displays its avatar and “5-hour windows”, retaining its accessible name.

Decision 2026-12-05 (0.27.1 candidate): New-install Display / Alerts / Menu pins defaults match the approved Settings screenshots — Rings + By pace, Other Models + nest on, Codex menu-bar show + hide idle 5h + combine + expand idle weekly on, highlight quota left on / time left off, Cards with corridor dots + wash + current elapsed mark, beside-meter labels off, segmented elapsed ring + center Icon, corridor alerts on with Cursor dials `40/99/35`, blink/notify/email off, Compact pins with Refresh all + Open Cursor Spending only. Experimental Codex 5h→7d ratio, Codex enable, discrepancy detection, color-elapsed-by-corridor, and blink incomplete segments stay off. Existing installs keep stored preferences.

Decision 2026-12-04 (0.27.0 candidate): Live Advanced → current-week 5-hour only; History → Events holds full archives and notice deep-links (see candidate decision above).
