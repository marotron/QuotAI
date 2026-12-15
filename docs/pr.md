# Product requirements — QuotAI

Candidate decision 2026-12-15 (0.29.5-rc.1). In Rankings, click another dot to switch the model card, click the selected dot again or click empty plot to clear it, and drag to zoom with or without a model selected. Double-click empty plot to reset zoom. The zoom badge and ⓘ approach zones do not begin a plot selection or brush. ⓘ clears the selection and restores the hint, including after Dismiss.

Candidate decision 2026-12-12 (0.29.1). **Settings → Display → Deal countdown** offers **Show timeout** (green text with one floored value), **Show only tag**, **Show tag + one value**, and **Show tag + two values** (default). Tag styles use a tilted bright-green tag with transparent **FREE** lettering that reveals the menu bar background. Two-value mode stacks values such as `08 D` and `13 H`, aligned with Used and Elapsed. It shows days and hours from a day, hours and minutes from an hour, and minutes below an hour. The one-value styles show one floored value in the largest unit. Earlier Green text and Vertical tag preferences map to Show timeout and Show tag + two values. The feature applies to Rings while a dated Cursor deal is active. Verify each setting and its persisted selection in the running app before release. Unit letters print in the main tag green `#2db84e` in Color and `#9e9e9e` in Monochrome (white@0.62, since template rendering keeps only alpha), leading zeros in the lighter `#9e9e9e` grey in both modes, with the lockout stack's small digit–unit gap; the lockout (wait) stack shares the leading-zero grey, prints units `#fc8780`/`#9e9e9e`, and its Monochrome cup is `#9e9e9e`; the FREE tag sits 0.5pt up for optical centring (candidate decision 2026-12-14, 0.29.3); in Monochrome the tag itself is white with punched-through lettering instead of green.

Candidate decision 2026-12-14 (0.29.3). **Settings → Display → Menu bar text size** offers **Small** (10pt, default) and **Large** (12pt) for every beside-ring reading in Rings: dual/single percentages, remaining-time and elapsed columns, the Codex wait-motif countdown, and deal timeout values. Dual stacks keep the shipped proportional line gap (±4.5pt at Small, ±5.4pt at Large); deal-tag digits track the size and unit letters keep the 0.8 ratio rounded (8pt at Small, 10pt at Large). Every beside-ring reading shares the true monospaced light font (`.AppleSystemUIFontMonospaced-Light`); remaining-time and Codex window units print capital with the deal-style 1.2pt digit–unit gap (`5D`, `5H 38 %` — `%` counts as a unit letter for the gap and its ink; ordinary units dim to white@0.62 in both modes like the deal/lockout units in Monochrome), while panel time strings keep lowercase units. Only the deal tag's `FREE` lettering keeps the semibold system font. Dials, in-ring centres and the Bars style are unchanged. Verify both sizes in the running app (no clipping at the 22pt menu-bar edges) before release.

Candidate decision 2026-12-13 (0.29.1). Rankings uses the current filters when refreshes overlap. Its refresh timestamp and next-refresh tooltip follow the local date and time conventions. A failed refresh keeps the existing catalogue and timestamp. Email alert settings show a validation error for an invalid SMTP port or address, and email attempts end in a bounded time when the server stops responding.

Candidate decision 2026-12-12 (0.29.1-rc.45). The Deals chevron controls expansion even while the section has a highlight. Dismissing an authentication notice applies to the current outage. A later outage can show the notice and its recovery button again. Running-app verification is pending.


Candidate decision 2026-12-10 (0.29.1): while a Cursor model deal is active, the Cursor card header shows a bright green tag-only button beside **Favourites** and **Rankings**. Clicking it marks the active deal signatures seen (persisted, pruned when deals end, so a new deal turns bright again) and toggles the deal cards in whichever view is showing — meters, Rankings and Favourites share the one persisted show/hide state: in the meters view the seen deal cards expand above the quota bars with a green outline, each row showing how long the offer still runs inside its green "Free until …" badge; in Rankings/Favourites the first click outlines and force-expands the existing Deals block in place for that visit. Once every active deal is seen, the icon dims but stays a show/hide toggle: pale-tinted while its cards show, background-less while hidden, and hovering flips its colors to the opposite state. Running-app verification pending.

Candidate decision 2026-12-12 (0.29.1-rc.46). The offer label and time remaining share one green badge in Cards, Favourites and Rankings. A badge with no recognised deadline shows the offer label alone. Running-app verification pending.

Candidate decision 2026-12-11 (0.29.1): deal rows count down precisely to the parsed "Free until …" deadline instead of whole calendar days: while more than 24 hours remain the countdown shows days + hours only (for example `4d 13h left`), below that hours + minutes (then minutes alone under an hour), ticking every minute while the Deals block is expanded in any view. Day-only badges end at local end-of-day — the bound deal activity already uses — and keep their verbatim green pill; the precise deadline (`Free until 15 Dec, 23:59`, or the badge's own time for time-aware labels) is named in the pill's hover tooltip and accessibility label instead of widening the row. Running-app verification pending.

Candidate decision 2026-12-11 (0.29.1): every Live panel notice carries a small **Dismiss** button on its text line (trailing). Dismissing persists that exact notice instance's signature (discrepancy `notificationSignature`, reset event `id`, the active deal signatures as one set, or visible text for auth/refresh/blocked) and hides it across relaunches; a later notice with a different signature still appears, and dismissing the latest discrepancy/reset does not fall through to older events. Running-app verification pending.

Decision 2026-12-10 (0.29.0): optional, off-by-default **Detect Cursor model deals** checks the Cursor model picker catalog about once an hour for new models and temporary free offers (success-variant or “free” picker badges, for example `Muse Ember 1.1: Free until Dec 15`). Active deals show as a Live panel notice; started deals and new models can send one macOS notification per signature. Rankings and the Favourites card show a collapsible **Deals** block when a deal is active; matching chart points and favourited rows are marked with the green deal badge, and each deal row lists the CursorBench score range across that model line's effort variants (lowest → highest) when benchmarked — unbenchmarked deal models show no score rather than borrowing a lookalike family's range. The first successful check baselines the model list (no mass “new model” notice) while still surfacing deals already active. Checks are fail-silent enrichment after a successful Cursor refresh and only read catalog metadata — they never run a model, consume quota, or read Cursor's local cache. User reported running-app checks passed for the Rankings and Favourites Deals display (blocks, badges, and score range).

Decision 2026-12-10 (0.29.0): keep reset events for as long as their quota window's compact history exists. For an overlapping ordinary Codex weekly schedule, associate an **Early reset** or **Possible reset** with the older window, show its range as **Scheduled**, mark a short amber band from the last reading of the old window to the first reading of the new window, and shade the remainder to the old scheduled end gray as superseded scheduled time (display amended 2026-12-11, 0.29.1 candidate, after back-to-back 2 Dec / 3 Dec supersessions made full-overlap amber shading dominate short-lived windows). A possible reset is not proof of an actual reset. Existing Grok-style drop bands still show the interval between readings. Recovery is limited by the evidence retained. See the [reset contract](../.scratch/mid-window-quota-reset/spec.md); running-app acceptance remains pending.

Decision 2026-12-08 (0.29.0): Rankings score labels and gridlines must correspond to the same score positions as the model points, including after filtering or zooming. Running-app verification is pending.

Decision 2026-12-07 (0.28.1): the Cursor card header groups its existing mutually exclusive model views as **Models:** followed by a filled star and **Favourites**, then an outlined trophy and **Rankings**. Selecting an active view returns to quota meters; selecting the other switches views. Both controls keep their text labels and accessible states. User reported the running-app checks passed.

Decision 2026-12-07 (0.28.1): Settings → Display → **Reduce transparency** is an app-wide preference, off by default and retained across launches. When enabled, QuotAI uses opaque light/dark-aware backgrounds for the menu panel, Settings, detached chart, About and Changelog, and app-drawn chart and dial tips. Disabling restores the existing appearance. Native macOS window chrome and system-provided controls remain system-managed. User reported the running-app checks passed.

Decision 2026-12-05 (0.27.1 candidate). History Events discrepancy cluster rows show the date period from earliest to latest event, right-aligned. A single event shows its timestamp. Reset rows and selected reset captions show the interval between the last reading before the drop and the first reading after it, rather than an exact reset time. Use the shared date rules, including a compact form without “(today)” when needed.

Decision 2026-12-05 (0.27.1 candidate). Quota History window date ranges use local calendar dates and 24-hour time. Same-day windows show the date and both times; when the hour matches, the ending hour is omitted. Longer ranges show day and month only where needed, with the year at the end or at both ends across years. Dates in the current year omit that year, including on either side of a cross-year range. A date occurring today remains visible with an optional “(today)” annotation. History rows omit the annotation if the available width cannot fit it. Periods spanning dates with an endpoint today place each 24-hour time after its date. A missing end shows the start date and time.


Candidate decision 2026-11-14: menu-bar timeline rings use 1.6 pt elapsed stroke, 3.2 pt single usage stroke, 0.8 pt separation, 10 pt center opening, and a 21 pt slot (21.2 pt visible diameter). Codex windows use matching geometry and an elapsed ring when reset and duration permit; running-app visual verification is pending.
Last updated: 2026-12-13

**0.21.0** implements optional direct-native Codex subscription quotas. The [Codex quota contract](codex-quota.md) records confirmed scope, credentials, per-window display, refresh rules and outstanding running-app verification.

**0.24.0** ships the experimental opt-in Codex **5h→7d ratio** tracker (closed periods only; Advanced list with click-to-highlight band on the pace chart; idle peak-zero junk purged on load), unified below-chart refresh-failure notices, and pace-chart end-label stagger. See [codex-quota](codex-quota.md) and [`.scratch/codex-5h-weekly-ratio/spec.md`](../.scratch/codex-5h-weekly-ratio/spec.md). The 0.25 candidate measures weekly change from the saved reading before the short window opened.

**0.24.1** fixes pace-chart Advanced crashing when opened with no discrepancy clusters (`discrepancyClusters[0]` trap while measuring the popover).

Candidate decision 2026-11-29 (extended 2026-12-01). The pace chart’s Advanced section has expandable lists for Codex 5-hour windows (with ratio details when tracking is enabled), Discrepancies, and mid-window **Resets**. Lists open at the latest record. Each Advanced tab’s count bubble independently controls the teal Codex, purple discrepancy, or amber reset regions. Showing a region opens its list. Hiding it keeps the current list state. Clicking the tab label expands or collapses the history independently of region visibility. Closing Advanced hides those layers until it is reopened. See the [Codex quota contract](codex-quota.md) and [mid-window reset spec](../.scratch/mid-window-quota-reset/spec.md).

**0.25.1** calls out the weekly reset when it comes first inside an active Codex 5-hour window. Advanced shows each side of a crossing in one history row and can plot the previous Codex week. Account settings offer a confirmed trim of older Codex history. See the [Codex quota contract](codex-quota.md#earlier-weekly-reset-in-a-5-hour-window). When the ordinary 5-hour window is exhausted, the Rings menu-bar dial shows a local-clock wait-motif lockout (tall glass mug in dial-critical red, coffee level sinking full → empty and steam waves falling 5 → 0 as the wait runs down; stacked deal-style countdown beside the dial). Settings → Display → Codex → **5-hour wait motif** offers **Mug + countdown** (default), **Mug only**, and **Ordinary dial** (candidate decision 2026-12-14, 0.29.3). See [Codex quota · 5-hour lockout reveal](codex-quota.md). The Grok Bot chart keeps completed weekly history, which can be selected in Advanced. Small shifts in Grok’s period timestamp keep the existing chart series. Settings → Account shows the size of recorded quota history and can delete it with confirmation. Advanced can browse every retained quota’s completed windows. Quota history recording and full-resolution retention for the previous window are separate, default-on preferences.

Candidate decision 2026-12-01. **0.26.0** detects mid-window quota resets: consecutive pace samples on the same meter and `periodStart` (with the same jitter as history append) where used % falls by ≥ 5.0 absolute points. Events persist in `mid-window-quota-resets.json`, backfill once from retained pace history, surface as a panel notice, amber Advanced **Resets** chart marks, and a third Advanced tab. Pace/corridor/ratio math is unchanged in v1. Not Cursor Agent Host discrepancies and not Codex `weeklyResetMidPeriod`. See [`.scratch/mid-window-quota-reset/spec.md`](../.scratch/mid-window-quota-reset/spec.md).

**0.25.0**: dropdown **List** / **Cards** layout and optional pace chart; provider allowance cards; Codex week-strip and monthly billing section; Settings **Plan auto-renewal date** for cycle bounds; account-scoped window observation history; optional **Hide 5-hour window until started**; Cards timing typography aligned to proto; optional **Color elapsed by corridor**, **Corridor markers**, and **Wash unused usage track** on Cards. Handoff: [`.scratch/codex-quota-utilization/spec.md`](../.scratch/codex-quota-utilization/spec.md).

Locked target 2026-11-15: optional segmented menu-bar elapsed rings use the wider-gap prototype treatment. See the [segmented elapsed ring contract](segmented-elapsed-ring.md) for scope, open details and pending acceptance; implemented for 0.23.0; the supplied menu-bar appearance was approved, with remaining acceptance checks pending.

Decision 2026-12-02, 0.26.1 candidate. The pace chart’s **Quota history** control opens **History** and **Compare**. While History is open, the menu panel shows only the chart and history controls (Live pace back control, History/Compare) — list/cards meters, menu pins, Settings/About/Quit, and notices stay on Live pace. History shows one window at a time. The All series filter lists records from every quota with provider identification, while selecting a row previews only that record and its checkmark indicates whether it is in Compare. Selecting its row browses it, and the row’s plus button adds it to Compare. Compare overlays different quotas and periods at matching percentages elapsed. Each row can change its quota, window, color and line pattern, and can show/hide its curve with an eye control. Eye, color, and remove chrome use tighter horizontal padding (color reduced least) and match small menu-picker height; History’s add-to-Compare control uses the same chrome. History chart axes follow Live pace (inset **Used**, bottom **Elapsed**, dashed 25% grid, hairline plot box). History/Compare stays visible (no Advanced disclosure). Ideal pace uses the Live pace dashed-capsule legend icon. **Open chart window** sits top-right on the History card, opposite **Live pace**. Compare/History chrome buttons use a shorter 20 pt height with wider horizontal padding (especially remove). History/Compare sits on the Ideal pace row; History chrome buttons use menu-blue only on hover. **Browse by quota** sits below History/Compare with the reading time and used % on that row (no separate footer quota line). History/Compare is leading; Ideal pace stays trailing. Default curves are solid; Compare can still pick dashed or dotted. Compact archive rows read **Archived · compacted** (not a grid size). Quota pickers show the provider body-cutout icon (12 pt) with a short kind label: Cursor → **Cursor**, Other → **Other**, Grok → **Weekly**, Codex → **5-hour** / **Weekly**. History type matches Cards stats at 10 pt. Used % shows the reading’s time (and date when the window spans multiple days). **Open chart window** detaches History into a **Quota Chart** window (Dock icon via `.regular` activation), returns the menu to Live pace, and keeps the same selection. **Return to menu** on the right of that window’s title bar reattaches History into the panel. While the Quota Chart is open but not key, Live pace replaces the History icon with **Focus chart** (history glyph + label) to bring that window forward.

Candidate decision 2026-12-04 (0.27.0). History opens from the header beside the pace-chart toggle (**List · Cards · Chart · History**). The live pace chart keeps only **current-week Codex 5-hour windows** (disclosure + teal bands); discrepancy and mid-window-reset archives leave Live. History mode switcher is **History | Compare | Events**. **Events** holds the full 5-hour archive plus Discrepancies and Resets; selecting a row browses the matching saved curve (when available), shows a caption (meter/window/times), and highlights the event span on the History chart. Live below-chart discrepancy and mid-window-reset notices stay for awareness and open History → Events on the matching event when clicked. See [codex-quota](codex-quota.md) and [cursor-discrepancies](cursor-discrepancies.md).

Follow-up 2026-12-04 (0.27.0-rc.17): Live below-chart discrepancy and mid-window-reset notices only appear when the event belongs to a **current live quota window** (Cursor billing period for discrepancies; matching meter + `periodStart` for mid-window resets). Prior-window archives remain under History → Events.

Follow-up 2026-12-04 (0.27.0-rc.18): Live notice stack gains 8 pt top padding before the warnings.

Follow-up 2026-12-04 (0.27.0-rc.2): History → Events paints soft 5-hour bands for the browsed weekly curve (Live teal styling) and groups the 5-hour list under collapsible weekly headers.

Follow-up 2026-12-04 (0.27.0-rc.3): Events tab click clears the row selection, resolves the browsed curve for that tab (5-hour → Codex Weekly; Discrepancies → Cursor Models / Other; Resets → keep a compatible window or current Cursor), and soft-plots all tab events in that window. Discrepancies tab shows the Cursor avatar; soft purple cluster bands (and amber reset bands) match the browsed meter; the Discrepancies list is collapsible chart window → cluster → event rows; cluster headers select the full cluster span.

Follow-up 2026-12-05 (0.27.3): Events → Resets tab keeps the browsed curve only when it already hosts mid-window resets; otherwise it browses the newest reset’s saved window (else current Cursor Models) so amber soft bands appear without requiring a row click.

Follow-up 2026-12-06 (0.27.4 candidate): Live pace hover tip no longer lists discrepancy event rows. History → Events → Discrepancies chart hover tip shows the cluster under the cursor (1–3 nearest `unattributed` / `unbilled` lines), matching the soft purple bands.

Follow-up 2026-12-04 (0.27.0-rc.4): Expanding a collapsed Events → 5-hour week header browses that weekly curve and soft-plots that group’s rows with no row highlight; soft teal bands follow the browsed week’s list membership (not every geometrically overlapping archive window).

Follow-up 2026-12-04 (0.27.0-rc.5): Events → Discrepancies cluster rows select without expanding; chevron-only expand/collapse; selected badge includes the chevron.

Follow-up 2026-12-04 (0.27.0-rc.6): Events overview no longer shows “N events in this window”; tab counts and list subtitles already carry that.

Follow-up 2026-12-04 (0.27.0-rc.7): Live pace hides below-chart notices while 5-hour windows is expanded; notices return when that disclosure collapses.

Follow-up 2026-12-04 (0.27.0-rc.9): Live 5-hour windows header and Cards 5-hour-in-weekly strip show the mean ≈% of 7d from windows with a ratio estimate.

Follow-up 2026-12-04 (0.27.0-rc.10): History → Events → 5-hour week headers show that week’s mean ≈% of 7d.

Follow-up 2026-12-04 (0.27.0-rc.11): History → Events → 5-hour rows mirror Live Advanced 5h→7d ratio chrome.

Follow-up 2026-12-04 (0.27.0-rc.13): History / Compare / Events charts show Live-style spaced reading marks (quota plate + ring + core) with a Readings chip beside Ideal pace; visibility shares Live’s `paceHistoryHiddenLayers` preference (default hidden).

Follow-up 2026-12-04 (0.27.0-rc.16): Pace-chart end Icons/Labels stay inside the clipped plot when a tip sits on the 0% or 100% used edge.

Candidate follow-up 2026-12-09: Live pace endpoint Icons/Labels move to the leading side when the trailing side lacks room, keeping them inside the plot without moving the data point. Running-app visual acceptance is pending, including zoom and layer visibility combinations.

## Authority and status

This is the application-wide product specification. [Tech specs](tech-specs.md) define implementation boundaries; the [Cursor discrepancy contract](cursor-discrepancies.md) defines detailed diagnostic rules. Shared Lab → Quota → Window → Meter vocabulary lives in the [glossary](glossary.md). Historical tickets and research explain decisions but do not override these contracts.

The current shipped baseline is 0.29.0. Dated candidate decisions describe 0.29.1. The Cursor activity diagnostics section preserves the 0.19.3 verification baseline, and the detailed discrepancy contract tracks current behaviour and open warning-policy questions.

## Goal

macOS menu-bar app for understanding Cursor Spending quota, time to reset, and consumption pace, with optional local activity diagnostics. Quota and billing periods come from Cursor's services; local activity counts do not reconstruct billing.

## Meters and presentation — existing baseline

- **Meters:** Cursor Models, optional Other Models, and Grok Bot. Cursor Models and Other share a billing cycle; Grok has its own reported start/reset.
- **Menu bar:** Bars or Rings, with configurable labels, ring center content, and colors. In Color mode, quota fills use the light Cards palette and turn grey when the reading is unavailable or a refresh fails. Settings → Display → Cursor groups Show Other Models and Nest Cursor rings. Nesting puts the two Cursor quotas in one dial when Rings is selected and Other Models is visible. Center icons are drawn at 50% opacity with per-icon inset inside the innermost ring: Cursor 0.55 pt, Grok 0.6 pt, and Codex 0.7 pt (candidate decision 2026-11-15; running-app check pending). Candidate decision 2026-11-15: adjacent ring dials use consistent spacing across providers (visual verification pending). Nested Cursor alternates Models and Other; corridor alerts can blink the affected ring.
- **Codex display:** Settings → Display → Codex contains the menu-bar visibility and idle 5-hour window switches.
- **Codex split ring:** optional segmented dial for the ordinary 5-hour and weekly windows in Rings mode, with independent quota-left and time-left readings on dials with separate bands. Bars shows each visible Codex window as a bar. See the [Codex quota contract](codex-quota.md).
- **Window panel:** used %, elapsed %, neutral pace %, corridor status, reset time, pace-history chart, and actions. Menu pins choose action/display rows; Compact uses two columns and Normal one. Decision 2026-11-25: optional **List** (meter matrix) or **Cards** (provider allowance cards) via header controls, Settings → Display, and an optional Actions shortcut; pace chart visibility is independent (defaults on). Status: included in 0.25.0. See the [Codex quota contract](codex-quota.md) for verification coverage.
- **Actions:** Refresh all / Cursor / Grok Bot, Settings, About, Quit, and **Open Cursor Spending** → `https://cursor.com/dashboard/spending`.
- **Unavailable data:** never fabricate a zero. Missing Grok does not make a valid Cursor meter unavailable. Transient refresh failures retain prior values and show error/freshness information.
- **About:** version, short commit SHA, embedded changelog, and release links; panel version opens the changelog. The panel version text aligns with the right edge of the meter text, including on hover (2026-11-14; visual verification pending).

## Authentication and secrets — existing baseline

- Hybrid capture: auto-read Cursor `state.vscdb`, else paste.
- Keychain SoT: service `dev.marotron.QuotAI`, account `default`, JSON `{accessToken, refreshToken}`, `AfterFirstUnlockThisDeviceOnly`.
- Auth recovery (candidate 0.29.1-rc.43, 2026-12-12): automatic refresh starts with QuotAI’s saved session and tries Cursor’s local session once if the saved one is unavailable or rejected. **Re-auth from Cursor** starts with the local session. A denied Keychain request, unreadable local session, or unsuccessful sign-in shows a quiet menu notice with recovery actions. A successful live reading appears even if macOS declines to save the validated session into QuotAI’s Keychain. Menu-bar indication (2026-12-11) greys the Cursor/Grok dials in place with a single segment travelling around their time rings. Bars grey likewise and Codex keeps its colour.
- No auth-failure notifications.
- Provider API keys and prompt content are not needed for discrepancy analysis.

## Refresh and history — existing baseline

- Fixed polling offers 5 / 10 / 15 / 30 / 60 minutes, default 10. Dynamic refresh applies one configurable schedule independently to Cursor (Models + Other) and Grok from each family's reset time. Fixed polling refreshes both together.
- Manual family refreshes, refresh on wake, and panel-open refresh when stale are supported. Last successful refresh and freshness are shown per family in 24-hour time.
- Successful updates append local history samples, not one sample per day. Each meter's series rolls when its reported period start changes.
- The chart plots used % against elapsed %, with meter colors, corridor bands, hover details, series filters, and session-only X zoom up to ×10. Saved readings show as quota-colored target discs on the linear quota stroke; a legend Readings chip can hide them. Overview marks the downsampled line vertices (spaced, keeping peaks/valleys). Zoom picks reading marks from the full visible series (including plateau points the zoomed line thins) at ~5 pt spacing so dense history cannot stall the panel, without a side-pad mute veil. End Icons and Labels stagger vertically when tips sit close in plot space so markers do not stack, and stay inset from the plot floor/ceiling so a tip on 0% or 100% used does not clip the marker; tip dots stay on true data and keep the original end-marker look. Hover quota readings and used-% corridor boundaries show exactly two decimal places (for example `95.24% used`); main meter rows and axis ticks keep compact formatting. Closing the panel resets zoom; chart downsampling does not change stored samples.
- Version 0.20.0 adds optional quiet hours and high-usage refresh rules; see [automatic refresh](automatic-refresh.md) for decisions and acceptance status. The highest applicable refresh rate (shortest interval) wins between the selected fixed/Dynamic cadence and an active usage rule: five minutes versus one minute means one minute. Quiet hours and error retry delays still apply. Running-app acceptance remains incomplete. Decision 2026-12-03: Cursor and Grok also pull forward about 10 seconds after a known period end so **Reset passed · awaiting refresh** clears without waiting for the next cadence; Codex keeps its ≈30-second post-reset pull for started ordinary ≈5-hour windows. Decision 2026-12-05: while any meter/window in a family is exhausted (used ≥ 100%) with a future reset, that family's automatic cadence is forced to 15 minutes (overriding Fixed/Dynamic/high-usage); post-reset pull-forward still applies. The same day (revised → G2e): sibling ordinary Codex windows blocked by an exhausted peer use Cards hazard-tape chrome over grey/yellow usage (scrolling blocked legend; no lock/wash/caption); the exhausted window’s remaining elapsed is solid tape yellow with an ink-on-yellow **Resets in … at …** chip (see [Codex quota](codex-quota.md)). List keeps wash + accessibility hint.

## Pace and corridor alerts — existing baseline

- Candidate follow-up 2026-12-09: blocked Codex Cards use a yellow wash on the used span when the wash setting is enabled, or neutral track when disabled; partial exhausted elapsed segments retain their elapsed fill beside yellow time left. Visual acceptance is pending; see [Codex quota](codex-quota.md).

- Pace ratio is `r = percentUsed / (100 × elapsedFraction)`, with the existing early-period clamp. Panel pace text is a neutral percentage; missing period information yields unavailable pace.
- Ratio and corridor significance are separate. Corridors on the used/elapsed plane determine quiet / under / over / exhausted; the old ratio dead zone is not the chrome rule.
- Cursor Models and Other share a corridor profile; Grok has its own. In Color mode, the quota fill is green on pace, blue under pace, orange over pace, and red when exhausted. With corridor alerts off, fills are neutral. Significant pace can blink. [Pace chrome](pace-chrome.md) is the detailed color/blink contract.
- Blink, notification, and email use corridor significance; notification/email apply cooldown and de-duplication. Discrepancy notifications are separate.
- The surplus/deficit pace redesign remains undecided; it is not adopted by this specification.

## Cursor activity diagnostics — 0.19.3

The [Cursor discrepancy contract](cursor-discrepancies.md) is normative for this feature.

- Detection is optional, using local Agent Host logs and Cursor Models / Other meter history for the current Cursor billing period. As agreed on 2026-11-14, RC5 adds selective read-only Cursor billing-event lookups for unmatched activity, using the existing session. CSV exports remain research evidence only, not a runtime import.
- Model identity, provider billing source, and Cursor quota eligibility are separate facts. Preserve explicit own-key routing rather than deciding billing from model name alone.
- By user decision, exact `reason: "byok-connect-routed"` marks a turn outside Cursor billing and excludes it from Cursor discrepancy matching in both directions. The confirmed Google-key Gemini calls are therefore external activity, not unbilled Other Models activity. This is per-turn routing, not a model-wide exclusion or an account-pricing inference. A one-time retained-log migration recovers the reason for historical activity.
- Use same-meter activity intervals consistently. Judging missing increases requires valid observations before and after activity plus grace; five minutes passing alone is insufficient.
- Unknown billing eligibility and missing observations remain unknown or pending. Runtime selection does not prove a completed, chargeable request.
- Explicitly non-chargeable billing evidence removes the corresponding missing-increase warning. The association must be unique by conversation, model and time; a Free first attempt followed by a chargeable retry must not suppress the whole turn. Unavailable/ambiguous evidence never means Free and does not erase existing genuine discrepancies.
- Billing checks run in the background only when unmatched activity needs verification. Cache results for the active period, batch nearby requests, cap requests/pagination, and throttle retries. Detection off means no billing lookups. See the detail contract for the resource limits.
- After adequate observations, unexplained flat-meter activity may be genuine: the user confirms 6 November / cluster 1 as a true positive. Use **No quota increase observed** as factual wording, preserve genuine detection, and do not blanket-suppress this direction. The automatic warning/notification eligibility rule for these cases remains unresolved, superseding the earlier advanced-only policy.
- A meter increase lacking a local match can be shown as **Quota increased without matching local activity**. This does not prove unauthorized usage; other devices or missing logs can explain it.
- Only warning-eligible results feed the main notice, warning chart marks, and discrepancy notifications. External activity without a verified Cursor debit expectation and cases without observation coverage are excluded. The remaining eligibility policy must distinguish known genuine cases from later false positives before release.
- Migrate retained activity and recompute results to remove obsolete warnings without discarding quota history or inventing historical billing facts.

Activity-interval matching requires valid same-meter readings before activity and after its latest observation plus grace. Unmatched warnings retain the legacy presentation; broader eligibility and wording remain open for future work. Explicitly free calls do not create missing-quota expectations; neither a summary action nor cancellation alone proves a call free.

## Settings, distribution, and scope

Settings cover account/auth, refresh, display, menu pins/density, pace alerts, and optional discrepancy detection/notifications. Distribution is GitHub Releases with DMGs and manual updates; builds are ad-hoc signed unless signing/notarization is configured. See [CI/CD](agents/ci-cd.md).

Decision 2026-12-15, 0.29.6-rc.1. Release DMGs target Apple Silicon Macs only. The same policy applies to both CI and locally packaged releases.

Decision 2026-11-14, 0.20.0: Settings separates **Account** (Cursor authentication, spending link, and activity diagnostics) from **Refresh** (status, manual refresh, cadence, and automatic refresh policies). The implementation is pending running-app layout verification; see [automatic refresh](automatic-refresh.md).

Decision 2026-11-25, 0.25.0-rc.7: Account’s shared auth block (Re-auth / Paste token / Open Spending) uses the section label **Cursor & Grok Bot**, matching Codex’s labeled section; Grok Bot has no separate credentials.

- xAI Management API
- Extending AIMonitor
- Non-macOS
- Single Cursor account; macOS 14+ and native Swift only. Multi-account, App Store distribution, and official API migration remain roadmap work.
- Perplexity, model catalog, custom notification chrome and a new pace metric remain separate proposals. Codex behavior is recorded under its detailed contract; quiet hours and usage-threshold refresh shipped in 0.20.0 with the verification status recorded in their contract.

## PoC learnings

See [`.scratch/quotai/issues/05-throwaway-poc.md`](../.scratch/quotai/issues/05-throwaway-poc.md). Connect + Desktop tokens work on this machine. Production path: Keychain + vscdb import + Connect refresh in the Swift app.

## Keeping the contract current

RC3 tooltip refinement: two-decimal corridor readings remain single-line, and all hover content must fit inside the content-sized surface, including when a discrepancy row is present. This is a layout refinement, not a change to meter values or matching.

Chart precision: quota trajectories use linear interpolation consistent with hover values in overview and zoom, so reading discs sit on the stroke. Zoomed trajectories use original visible readings and preserve every change in slope without a point-budget/Y-rounding approximation. Exactly collinear points may be omitted without changing the line. Spaced reading marks always keep local peaks/valleys. As of 0.20.0 (2026-11-14), hover markers are 25% opaque (75% transparent). Values between refresh samples remain interpolated estimates, not additional observations; overview downsampling remains display-only.

Version lifecycle follows the shared RC-first policy (adopted from MailGent on 2026-11-14). Product work opens the next numeric marketing version as `X.Y.Z-rc.1`; candidate updates increment RC and build together. About/panel display RC identity, while the public README stays on the shipped release and candidate notes stay under Unreleased. Authorized ship clears RC to 0, increments build, promotes dated notes and updates public documentation. The policy was first applied to `0.19.3-rc.1` (build 45), followed by the `0.19.3` release (build 50). See [the repo adapter](../.cursor/rules/versioning.mdc).

Behavior changes update this specification and the relevant technical/detail contract in the same change set. Record decision dates and implementation status. Release notes record shipped changes; research/issues retain evidence and history. Changes to locked requirements must be recorded explicitly rather than silently substituting current implementation behavior.


Decision 2026-12-03: the Live Pace plot uses an 8 pt inset from the chart card on the top, left and right. The system menu-window outer corner still needs visual correction.

Decision 2026-12-03: the Live Pace and History menu modes use a 12 pt continuous outer frame and a 7 pt content inset. Live action highlights sit 5 pt inside the menu edge and use an 8 pt continuous corner. Header controls and compact buttons use 6 pt continuous corners and 16 pt header height. Cards and chart wells use 8 pt continuous corners. The Live Pace chart toolbar uses 8 pt side insets, 22 pt from plot, 8 pt bottom inset, 20 pt chip heights and 5 pt chip side padding. In Cards, the refresh and version button bounds align with the card borders at 7 pt, and warnings align with the card text at 17 pt. The window frame and shadow meet the visible panel edge.

Decision 2026-11-15: the approved dropdown matrix and compact refresh header include Codex when enabled; see [Codex quota contract](codex-quota.md). Seeded native light/dark previews were checked; live refresh and edge-state acceptance remains pending.

Decision 2026-11-15: Codex and future supported providers place high-usage rules in the shared Settings → Refresh section below existing providers; see [automatic refresh](automatic-refresh.md). Running-app verification is pending.

Decision 2026-11-15: Codex history follows the existing pace chart per reported quota window; see [Codex quota contract](codex-quota.md). Candidate 0.22.0 passed core tests and a seeded native chart preview; live acceptance remains pending.

Decision 2026-11-15: dropdown refresh badges slide down to a static icon on hover and rotate during refresh; Refresh All uses the same downward hover transition and rotates while its coordinated refresh is active. See [automatic refresh](automatic-refresh.md); candidate 0.22.0-rc.2 passed a seeded native refresh preview; live and Reduce Motion acceptance remain pending.

Decision 2026-11-15: refresh-button rotation is limited to the corresponding active request and must stop at completion, without repeating its slide transition; see [automatic refresh](automatic-refresh.md). Candidate rc.3 passed Cursor-only and Refresh All seeded native preview checks; live failure and Reduce Motion acceptance remain pending.

Decision 2026-11-15: refresh indicators continue rotating for one second after completion and settle; provider badges return gently to age text and Refresh All rotates in place. This revises the earlier immediate-stop decision; see [automatic refresh](automatic-refresh.md). Seeded native busy, finishing and rest states were checked; live and Reduce Motion acceptance remains pending.

Decision 2026-11-16: the Codex blocked-usage notice is suppressed when an ordinary Codex window is exhausted; otherwise it appears below the chart after any discrepancy notice. See [Codex quota contract](codex-quota.md). Seeded native notice states verified 2026-11-16; live account acceptance pending.

Decision 2026-11-17: offline and other refresh failures show one below-chart notice (same chrome as discrepancy) naming who failed; dim failed meters and amber-tint only those providers’ age badges. See [Codex quota contract](codex-quota.md).


Decision 2026-11-30: Display → Corridor markers chooses None, Border lines or colored Dots just above Cards usage bars. The dots fit between stacked usage bars at the existing spacing. Existing enabled border-line preferences remain enabled until explicitly changed.

Decision 2026-12-03 (0.26.3 candidate): Readings marks default to hidden for new preferences; reset bands span the known pre-drop to post-drop interval; the Advanced Codex tab displays its avatar and “5-hour windows”, retaining its accessible name.

Decision 2026-12-04 (0.27.0 candidate): Live pace Advanced becomes current-week 5-hour windows only; full event archives and notice deep-links live under History → Events (see candidate decision above).

Decision 2026-12-05 (0.27.1 candidate): New-install Settings defaults match the approved Display / Alerts / Menu pins screenshots (Rings + By pace + Cards; Codex display combine/hide-idle on; experimental 5h→7d and other opt-in experimental features stay off). Existing installs keep stored preferences.
