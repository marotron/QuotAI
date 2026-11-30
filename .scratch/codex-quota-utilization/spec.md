# QuotAI quota cards and Codex billing utilization

**Implementation handoff · 25 November 2026 · Native implementation in progress on `feat/codex-quota-utilization-cursor`**

The target is the latest **B4 · Session planner · Billing usage** prototype (including 25 November week-strip and chrome deltas). This specification compares it with QuotAI **0.24.1**, tag `v0.24.1` at `311f5e7`. It defines the dropdown changes, how they should behave with live data, and what the implementation must demonstrate. The browser prototype uses seeded readings. Establish the data source for billing dates before enabling live billing metrics.

[Open B4 with the monthly bar](../quotai/window-prototypes/experiments/codex-quota-utilization/index.html?variant=B4&sample=late-week&theme=light&view=cards) · [Open B4 with the calendar](../quotai/window-prototypes/experiments/codex-quota-utilization/index.html?variant=B4&sample=missing&theme=light&view=cards&billing-view=calendar) · [Research and provider evidence](research.md) · [Current Codex contract](../../docs/codex-quota.md)

## Contents

1. [Scope and terminology](#1-scope-and-terminology)
2. [Dropdown controls and preferences](#2-dropdown-controls-and-preferences)
3. [Provider cards and live quota window states](#3-provider-cards-and-live-quota-window-states)
4. [Codex billing views](#4-codex-billing-views)
5. [Monthly pace and daily utilization](#5-monthly-pace-and-daily-utilization)
6. [Live billing data and observation history](#6-live-billing-data-and-observation-history)
7. [Implementation sequence](#7-implementation-sequence)
8. [Acceptance checks](#8-acceptance-checks)

## 1. Scope and terminology

| Area | QuotAI 0.24.1 | Native target from B4 |
| --- | --- | --- |
| Dropdown quota presentation | One matrix with usage, elapsed percentage, pace, status and time to reset. | Choose the existing List view or provider Cards. Only one quota layout appears at a time. |
| Header | Refresh all, provider freshness badges and version. | Add List, Cards and Pace chart icon buttons beside the existing status controls. |
| Settings and Actions | Display configures menu-bar appearance. Menu pins configure action/display rows and density. | Add a dropdown-layout setting and a setting for the optional Actions shortcut. All layout controls use the same choice. |
| Usage meters | Text matrix with per-meter chart avatar actions. | Cursor, Grok Bot and Codex cards with colored, labeled usage bars, segmented elapsed bars and full reset details. |
| Freshness and reset | Refresh badges, dimmed readings on failure, and expired reset text. | Identify last readings explicitly, indicate reset pending with stripes, and keep known countdowns moving locally while stale. |
| Codex guidance | Sign-in and empty state near the meters. A provider block can appear below the chart. | Add inline shared-allowance help, exhausted-window context and contextual Codex refresh where appropriate. Keep one notice per event. |
| Pace chart | The existing native chart already has a leading Used axis, icon controls, filters, end labels, zoom and Advanced. | Make the entire chart optional in either quota layout. Reuse native chart behavior when shown. |
| Codex billing views | Current quota snapshots, active-period pace samples and an optional closed 5-hour ratio tracker. | Add a short-window strip to the weekly section and a collapsible monthly timeline with continuous, segmented and calendar presentations. |
| Utilization | Per-window usage ÷ elapsed, plus the separately shipped 5-hour-to-weekly ratio. | Add a monthly pace estimate and a daily estimate in the billing calendar. Each uses the weekly allowance as its unit. |

**Design decisions recorded through 25 November 2026.** B4 inherits the split text colors from B2 and the weekly short-window strip from B3. The final design uses a single monthly timeline with three shades of blue and a calendar alternative. The week strip uses gray vertical bars with height = % used; monthly/calendar short fills stay on the blue stack. The older reference, A reset hint, B outlined bar labels, B3 separate monthly tracks and C standalone Advanced window history remain comparison variants. Development fixtures, comparison navigation and query-string settings belong to the browser study. The native feature covers the dropdown. Cursor’s monthly calendar, new notification channels and changes to the menu-bar icon are outside this feature.

### Terminology

| Term | Meaning |
| --- | --- |
| Allowance window | An individual provider meter and its reported duration and reset. The ordinary Codex account may report a 5-hour window, a weekly window or another duration. |
| Ordinary bucket | The primary Codex allowance group returned in `rate_limit`. Other returned buckets describe separate metered features. |
| Billing cycle | The subscription interval between billing boundaries for the connected account or workspace. A weekly quota reset is independent of this boundary. |
| Last reading | A usage percentage with the time of the most recent successful observation for that window. Time passing can make the value stale without changing it. |
| Elapsed bar | A segmented display of clock time through a quota window. The usage bar displays the provider’s used percentage. |
| Weekly allowance equivalent | One full ordinary weekly allowance. A 42% weekly reading represents 0.42 equivalents before any time allocation. |
| Monthly pace | Estimated weekly allowance equivalents used in the elapsed billing cycle divided by the ideal of one weekly allowance per seven elapsed days. |
| Coverage | The billing interval supported by account-scoped timing and readings. A gap may mean no observed window, incomplete history, or a window with missing timing. |

## 2. Dropdown controls and preferences

### Refresh row

- Keep Refresh all, the provider icons, refresh timestamps and age badges, their individual refresh actions, and the version control. In the same row, between provider freshness and the version, add adjacent icon buttons for **List view** and **Card view**, followed by an independent **Pace chart** icon button.
- Give the List and Card buttons a selected state and an accessible name. Exactly one is selected. The chart button exposes its on/off state and a **Show pace chart** or **Hide pace chart** tooltip. Use the panel’s native button chrome and focus treatment. Keep the three controls clear of the timestamps and version at the native panel width.
- Use the same 16 px control height as the card buttons across the refresh row, including Refresh all, provider badges, List, Cards, Pace chart and version. **Layout sizes** shows both measurements.
- Match the native version label’s 10 pt text size. The prototype uses 10 CSS px, the same size as the refresh timestamps. Most icons use a 12 × 12 px box across the refresh row, provider cards, list and chart. The information glyphs use a 10 × 10 px box within a 16 × 16 px button. The existing native provider avatars and refresh arrows use 11 × 11 pt frames.
- Changing the layout or chart visibility is a display operation. Reuse the existing refresh paths for manual, scheduled and panel-open reads. A toggle alone initiates no read and changes no cadence.
- Switching to List shows the native matrix, including the per-meter avatar chart actions. Switching to Cards replaces the matrix in that position. Hiding the chart removes its plot, controls, Advanced entry point and associated spacing. Regular quota, sign-in, notices, pins and actions stay available.
- Reuse the shipped chart when shown. Its leading inset Used axis, Cursor and Grok corridor buttons, Over burn, Under burn, Ideal pace, Discrepancies, Labels, Icons and Advanced controls are already native. Preserve plot, hover, filters, zoom, and existing discrepancy and ratio behavior. Keep chart choices and the current panel’s filter/zoom state if a visibility change remounts the plot. Existing panel-close rules still apply.
- Keep the native series-end labels at 8 pt and medium weight, and the chart ticks and axis titles at 9 pt. The prototype renders them at 8 and 9 CSS px after SVG scaling, as shown in Layout sizes.
- Round the inner plot with the same 4 px radius as the usage bars. Clip the corridor fills and other plot background layers to those corners, and keep series markers, labels and hover details visible.
- Use 10 px in the prototype for the chart’s “Aa” glyph, legend captions, chart hover details and panel notices. Use 12 px for menu actions, matching the keyboard shortcuts.

### Settings and menu shortcut

- Under **Settings → Display**, add a window-panel group with **Quota view** (**List** / **Cards**). Pin **Show quota view switch** under **Settings → Menu pins → Actions** (Show List View / Show Card View). Header List / Cards icons stay available. Use the native pin/action styling and density rules.
- The header buttons remain available when the Actions shortcut is hidden. Header, Actions and Settings all read and write one persisted layout value. Persist chart visibility independently. Keep both preferences across panel closure and app relaunch.
- **Native migration defaults (locked 25 November 2026).** List, chart visible, and Actions shortcut off preserve the 0.24.1 presentation while making the compact header controls immediately available. Persist week-strip visibility independently (default on). The browser study may open in Cards with its shortcut on so reviewers can see the additions.
- Keep the existing **Show Other Models** visibility rule in both layouts. Menu-bar-specific display options continue to operate through their current settings.

## 3. Provider cards and live quota window states

### Shared component and geometry

Render equal-width cards as a single vertical stack, in order **Cursor**, **Grok Bot**, **Codex**. Use the existing provider icon and name in each header, aligned card edges, subtle panel material, a border and consistent interior spacing. Where provider state calls for a sign-in or empty state, continue to offer its real recovery action. Codex being disabled hides its card and controls.

The prototype uses 10 px of padding on all sides in the provider cards and chart. The vertical gap is 7 px between adjacent provider cards and 7 px from the bottom of the header divider to the top of the first card. All buttons inside the cards use a 16 px height, including the info buttons, monthly billing controls and contextual Refresh. **Layout sizes** shows these measurements with guide lines and links each listed text role to an example in the preview. While the overlay is enabled, hovering an annotated element highlights its matching legend entry.

Keep the provider title row 12 px high with or without buttons. Center its 16 px buttons on the title line so they extend 2 px above and below it. When the title help is collapsed, the buttons have 8 px of clearance above them measured from the inside edge of the card and 8 px below them to the first usage bar. Expanded help adds its own space below the title row.

Hovering a usage bar shows its quota name and the percentages used and left, for example `Cursor Models: 91% used · 9% left`. For readings awaiting refresh, append “at last reading.” Show this tooltip independently of Layout sizes.

A usage bar runs across the card’s interior. Its left-to-right fill represents used allowance. Put **N% used** on the left, the quota name at the true center, and **M% left** on the right. Derive the displayed remaining percentage from the same reading and rounding convention as used so the two displayed values sum to 100. The same text layout is rendered white over the colored fill and dark over the unfilled track, clipped at the exact fill boundary. Use medium-weight values, including the right-hand text, the elapsed label’s font size, and no shadow on the bar text. Expose each label once to accessibility. Use visual fill and an accessible state to distinguish under pace, over pace, exhausted or unavailable.

**Progress edge (locked 2026-11-26):** usage, elapsed, week-strip, and monthly billing fills share one look. The track shell may be rounded (usage 4 px, elapsed segment 2 px); the moving progress frontier is a **straight vertical cut**, not a pill or rounded fill end. Keep this uniform across Cards bars; do not round only the used region.

All text inside the provider cards uses the elapsed row’s 10 px reference size, including the provider and billing titles, usage labels, notices, disclosure text, controls and calendar overlays. Use weight and color for hierarchy. The compact browser layout uses 14 px height and a 4 px radius for the usage bars with text, 4 px spacing between stacked items, and a 4 px elapsed track with 3 px gaps and 2 px segment radius. The monthly timeline matches that same 14 px height. Use these values as native visual targets and verify against the 470 pt panel. Enable **Layout sizes** in the prototype to see measured widths, heights and spacing. Preserve readable amounts and the centered title under long labels, locale changes or a last-reading qualifier. The plan should specify visual truncation or a localized compact label while VoiceOver and tooltips retain the full value and its freshness.

Use one state palette across provider cards. Blue indicates under pace, orange over pace, red exhausted, teal on pace, and neutral gray unavailable or awaiting a current reading. Use the existing provider corridor classifications and app threshold settings where applicable. B4’s illustrative 90/110 ratio thresholds are fixture logic. Exhaustion takes precedence over a fresh pace color even when elapsed timing is missing. A stale exhausted value remains identifiable as a last reading. Preserve the existing menu-bar alert policy and chart-series colors. Verify light and dark contrast for text on both parts of each usage bar.

### Provider composition

| Card | Required presentation |
| --- | --- |
| **Cursor** | **Cursor Models** and, when enabled, **Other Models**, each on its own full-width usage bar. Both share one billing-cycle elapsed bar and one timing row from the provider cycle. Verify period source consistency before rendering a shared time value if the two inputs disagree. |
| **Grok Bot** | **Weekly** usage and its own full-width elapsed bar and timing row. Use the provider’s actual period data. |
| **Codex** | Ordinary **5-hour** above ordinary **Weekly** when both are present. Each window has an independent full-width usage bar, elapsed bar and timing line. Place a hairline divider between the stacked 5-hour and Weekly window groups only (not between same-window rows such as Cursor Models / Other Models). Match known durations within the ordinary bucket, independent of primary/secondary order. Weekly-only accounts omit the short bar and its dependent labels. Preserve visibility of other reported windows using their provider-supplied bucket and duration/slot labels. Unknown or ambiguous windows must remain readable in Cards and List. Exclude them from ordinary billing calculations. |

### Elapsed bar and timing

- For a valid current window, elapsed fraction is `clamp((now - start) / (end - start), 0, 1)`. Use explicit provider boundaries where available. For a dated Codex window with valid duration, the scheduled start can be inferred as reset minus duration. A provisional countdown on an unstarted window is insufficient evidence for a historical window.
- Use one segment per billing day for Cursor, one per day for a weekly meter and five hourly segments for a five-hour meter. In another valid duration, use a bounded segmentation appropriate to the reported interval. For equal segments, a segment’s fill is `clamp(elapsedFraction × segmentCount − segmentIndex, 0, 1)`, with a zero-based index.
- Pulse only the filled part of the one segment currently in progress, on a gentle two-second cycle. Completed segments, future segments and the light-gray remainder of the active segment stay steady. At exact segment boundaries there is no partial segment to pulse.
- Optional Settings → Display **Color elapsed by corridor** (off by default): paint under/over used-% bands at the window’s current elapsed (`PaceAlertBands.evaluate` along used %; bar left = 0% used / under, right = 100% used / over — the pace-chart vertical slice). Soft blends continue inside segments. Elapsed fill uses saturated corridor colors clipped by time; not-yet-elapsed uses the same regions washed (~22% mix). Codex inherits Cursor thresholds.
- Optional Settings → Display **Corridor border lines** (off by default): vertical ticks at under / over / 100% used on Cards usage bars only (`ElapsedCorridorRegions.borders`), 1 pt capsule with a 1 pt panel-tint halo (light white at 50% opacity), peeking ±2 pt past the track (`CardsBarMarkerMetrics.extend`). They do not draw on elapsed or the 5-hour-in-weekly strip. Elapsed corridor fills (**Color elapsed by corridor**) stay independent.
- Optional Settings → Display **Wash unused usage track** (off by default): lighter status wash on the empty usage track (under 20% / on-pace 25% Apple deep `#2db84e` / over 29% / exhausted 26% into panel); track labels stay dark grey.
- Put timing on one full-width line per window. On the left show elapsed percentage and duration, for example **85% elapsed · 4h 15m**. On the right show countdown and scheduled reset date/time, for example **Resets in 45m · 23 Nov, 13:31**. Respect the app’s locale/time-zone formatting. Use the local display clock while the panel is open and recompute on reopen/wake. Preserve the provider-reported usage until a successful response updates it.
- With Reduce Motion enabled, render steady segments and static diagonal patterns. Keep status text available through both motion settings.

### Quota-state rules

| State | Usage bar | Elapsed bar, timing and guidance |
| --- | --- | --- |
| Fresh reading with valid timing | Show used and remaining and the current pace color. | Show segmented elapsed progress and the reset date/time. |
| Valid zero with no active countdown observed | Show **0% used** and **100% left**. | Show **No active countdown observed** inline when the data supports it. Omit a duplicate card notification. A future valid reset with zero usage still follows ordinary live display rules when the period is established. |
| Positive usage with missing or invalid timing | Show actual percentages with neutral pace styling, except a fresh exhausted reading. | Show **Reset time unavailable** inline. Omit invented elapsed progress and a duplicate footer. |
| Missing or invalid usage | Show an unavailable value and track. | Show valid timing independently when available. Missing usage never becomes a zero reading. |
| Stale reading with a known scheduled reset | Keep the last value and label it as such. Use moving diagonal stripes only on the previously filled part of the usage bar. | The elapsed bar and countdown advance using the local clock. Apply the ordinary active-segment pulse. If this countdown reaches the scheduled reset while still in the stale-reading state, clamp elapsed at 100%, keep the fully filled elapsed bar steady and show **Reset passed · awaiting refresh**. |
| Reset-pending state for a window known to have reached its scheduled end | Keep the last reading and stripe the fill. | Show a fully filled, striped elapsed bar, **100% elapsed** with the full elapsed duration, and **Reset passed · awaiting refresh**. Use the stale-reading row above when the source itself is stale. The passage of time creates no new quota, updates no usage and grants no permission. |
| Confirmed fresh reading after boundary | Replace both the previous usage and timing with the new result. | Remove awaiting animation for resolved windows. A fresh zero without an active period returns to the inline idle state. |
| Provider reports included usage blocked | Retain the actual reported values. | Respect the explicit ordinary permission independently of the countdown. Explain the block when no fresh exhausted ordinary meter explains it. A separate bucket’s exhaustion is insufficient. Nullable permission conveys no confirmation of access. |
| Disabled, sign-in needed, loading, or refresh failed | Preserve existing visibility, sign-in and failure handling. Keep a failed request’s last value if it still belongs to this account. | Show the existing action or appropriate freshness/failure state. Login errors stay with sign-in. Never display historical figures belonging to a different account. |

### Disclosures, notices and refresh

- With both ordinary windows applicable, the Codex title has an info icon next to **Codex**. Expanding it inserts a horizontal divider and **Included usage counts toward both limits.** directly below the title and above the bars. Use the same detail typography and spacing as Monthly billing cycle information. The disclosure button exposes expanded state and supports keyboard focus. B4 omits this help in the stale fixture. The production plan may keep it available when window identities are still known because the explanation describes the relationship between the meters.
- Provider-specific card notices sit after the card content with a horizontal divider. When a notice suggests refreshing, put an app-styled **Refresh** button with the refresh glyph at the trailing edge. For example **Refresh Codex to see current allowance.** or **Refresh Codex to confirm the weekly reset.** Use the actual Codex refresh with in-flight state and duplicate-request protection. A failure leaves the last values and the applicable recovery state in place. A success shows the returned data. If the button disappears after a refresh, restore focus to the card or another stable control.
- Explain an exhausted 5-hour or weekly limit. When the exhausted 5-hour window’s reset follows the weekly reset, explain that overlap. Equality means the displayed scheduled times coincide. If both windows are exhausted, identify both and show their independent reset times. Use an existing block notice when no card can represent it. The blocking state must stay understandable when the chart is hidden.
- B4’s block fixture can display both a card notice and a below-chart notice for the same facts. The native target shows the block once, inside the Codex card in Cards when actionable, and in the existing notice stack in List. This changes the 0.24.1 block placement for Cards. Keep the existing panel-wide offline/failure notice for shared or distinct failures, discrepancy history and age-badge warning behavior. Use one message per event and preserve different facts, such as a provider refresh failure alongside a Cursor discrepancy.

## 4. Codex billing views

### Five-hour windows within the displayed week

Place a **5-hour in weekly** strip **inside** the ordinary Weekly window group: after that window’s usage bar and before its elapsed bar and timing row. Its horizontal extent maps to that weekly start and end. Draw known short-window regions clipped to their intersection with the displayed weekly window. When Settings → Display **Current elapsed mark** is on, draw a primary-color current-elapsed tick (`CardsBarNowMark`, same color/chrome as monthly billing Now) on the strip at the week’s elapsed fraction (aligns with the elapsed fill, not used %). Do not draw corridor border ticks on this strip. Plot each short window as a vertical bar from the track floor: height is that window’s used % on a 0–100 scale; fill is elapsed-complete gray (`--secondary`), not the monthly short-window blue or a heat ramp. Keep the track 14 px high with 4 px radius to match the labeled usage bars. Center the title **5-hour in weekly** on the bar midpoint (no separate label row or usage-scale legend). Expose the same accessible name. Monthly timeline and calendar short fills stay on the dark billing blue layer. Suppress the strip when the ordinary short meter is absent or weekly bounds are unavailable. Times outside confirmed dated weekly ranges stay empty in the billing visuals. Clipping is a display rule for pairing observed data. A real 5-hour window can overlap a weekly boundary, so retain its original start/end and clip the display to each supported weekly region.

### Monthly disclosure and view controls

- On the Codex card’s title row, show trailing text toggles when applicable: **5-hour in weekly** (controls week-strip visibility) and **Monthly billing cycle**. Both use the same chrome as the header List/Cards selected treatment: font weight 400, 4 px control gap, transparent idle state, and a subtle selected fill (`color-mix` of text at ~8%) rather than a high-contrast bordered chip. Persist week-strip visibility independently of layout and chart visibility; default **on**. Auto-suppress the control and strip when the short meter or weekly bounds are missing. Monthly expansion is separate from the quota layout and chart visibility.
- **Monthly billing cycle** shows or hides the billing section inside that card and exposes its expanded state. Default **collapsed** on first use. Every transition from hidden to shown starts with the **continuous single-row monthly bar**. The calendar, segmented and **Days** styling reset on this action.
- The monthly section begins below a divider. Its title row shows **Monthly billing cycle** and an info icon on the left; the billing date range, a middle-dot separator (**·**), and icon-only **Segments**, **Days** and **Calendar** controls trail on the right (two open cells · 31 badge · calendar page). Keep the same selected / hover treatment as the title-row toggles above; VoiceOver and tooltips still use the text labels.
- **Segments** toggles daily breaks on the single-row bar while the plot remains present. **Calendar** replaces the bar with the calendar. Turning Calendar off restores the previous one-row style. Pressing Segments while Calendar is showing returns directly to the segmented one-row display. Render one billing visualization at a time.
- **Days** (default off) is independent of Segments / Calendar. On the continuous or segmented one-row bar, it shows a row of small (7 pt) day-of-month numbers centered above each cycle day slot. On the calendar, it shows the tile day labels (9 pt; month abbreviation on the first day of a month). Without Days, calendar tiles omit those date labels.
- The monthly info icon expands a divided detail block directly below the monthly title row and above the visualization. Put the legend and calculation explanation in this block. Keep the main view free of a repeated legend or a **Sample data** label.
- Below either visualization, use the same two-sided timing typography as the quota windows. Put **Monthly pace · N% of ideal** on the left and **E% of cycle elapsed** plus any coverage qualifier on the right. Keep the info icon on the monthly title row.

### Single-row timeline

- Map the entire cycle horizontally from actual billing start to end. Clip windows to that range. The continuous and segmented variants share the same mapping, usage geometry and current-time marker. The segmented version uses rounded day segments. At standard panel width, a 31-day cycle has an 11.1 × 14 px visible segment and a 2.4 px gap. Layout sizes measures both, and their widths scale with panel width and cycle length. The elapsed bars use fixed 3 px gaps. Billing days and calendar tiles follow a coherent day-boundary policy as defined below.
- The plot is 14 px high (same as the labeled usage bars) and shares their 4 px radius. Position weekly ranges in light blue and draw medium blue from the bottom of the range to its weekly usage percentage on a vertical 0–100 scale. Draw five-hour used percentages in darker blue on the same scale, visually in front of weekly usage. The short fill is opaque and clipped to the dated weekly intersections. Use light/dark variants of one blue palette, with enough separation to read overlapping fills and gaps. The billing colors encode window layers independently of blue/orange/red/teal card pace colors.
- Show the as-of marker above the plotted layers on the timeline. Give plotted regions and the marker useful inspection text, including the window type, date/time range, percentage, last observation time and any uncertainty. Label supported readings as last observed by default. B4’s seeded closed windows can be described as ending at a known percentage because their end values are fixture data.
- Preserve unobserved gaps. Use the future part of a known scheduled window only as forecast boundary context. Clearly distinguish it from observed usage. If history freshness freezes the usage estimate, show the last-reading cutoff distinctly from elapsed billing time.

### Calendar

- Arrange exactly seven equal-width columns **Mon** through **Sun**. Each row is a civil calendar week. Use one tile per date with a nonempty intersection with the billing cycle. Leave leading and trailing spaces outside the cycle so a Wednesday start begins in the third column. Include the last date only if the cycle reaches into that day.
- Draw the independent rounded segments without table borders. Use the same segment gaps and radius tokens as the other quota visuals. The outer tile and plotted time regions follow the usage bar’s radius. At standard panel width, the day plot overlay is approximately **30 px** high (tiles about 57 × 30 px plot area) with 3 px gaps. Keep all columns and tile heights even across rows. The monthly title, weekday headings and tile date labels use 10 px text. Verify measured widths at the 470 pt panel.
- When **Days** is on, overlay the day of the month in the upper-right (9 pt), with a month abbreviation on the first day of a new month. Highlight the current date and show the current-time marker when applicable. Within a tile, time runs left to right through the local day and usage fills bottom to top. This is the final orientation after the horizontal-fill trial. Split windows across days and clip at billing boundaries, weekly bounds and the relevant date interval.
- Overlay the estimated daily percentage at the bottom center. Use white text on transparent background, with an outline/glow in the dark blue of the 5-hour fill. Format to one decimal place with no approximate glyph. The info disclosure, tooltip and accessibility description explain that the value is an estimate of one weekly allowance. Use no percentage where there is no supported dated weekly contribution. Gray gap tiles and future days remain distinguishable from a valid low usage reading.
- Use the app’s calendar time zone consistently for date labels, weekday alignment, reset display and split points. Advance by local calendar days. Use actual elapsed seconds for interval overlaps and within-day placement on 23-hour and 25-hour daylight-saving days. The browser preview uses Europe/London as its fixture time zone.

## 5. Monthly pace and daily utilization

### Measurement model

The ideal line assumes consecutive seven-day windows without gaps, 100% weekly allowance used by the end of every window, and even progress through the current one. On this line, monthly pace is 100% at any elapsed point. The denominator counts fractional weeks through the billing date. Results above 100% can describe faster consumption against this reference line. They do not change the allowance or establish any provider guarantee. Use neutral wording such as **% of ideal**, with no claim about cash value or waste.

Usage from a weekly window is a cumulative meter reading. The prototype distributes it uniformly by time for boundary allocation and calendar estimates. Use the latest validated reading and the interval the reading represents for each window. For live collection, cap that interval at the last supported observation time, effective/reported end and as-of cutoff. For a fixture with a known end reading, the interval can end at the fixture’s known window end. Early replacements need a supported effective end or an explicit uncertainty flag. Never project a stale reading into future time. Use the latest confirmed cumulative amount, including corrections.

Let `A` be a window’s used percentage divided by 100 and `W` be the supported time span represented by that reading. For any target interval `B`:

```text
allocatedWeeklyAllowance(W, B) = A × seconds(W ∩ B) / seconds(W)
elapsedBillingSeconds          = clamp(asOf − cycleStart, 0, cycleEnd − cycleStart)
elapsedBillingInterval         = [cycleStart, cycleStart + elapsedBillingSeconds)
monthlyUsedEquivalents         = Σ allocatedWeeklyAllowance(W, elapsedBillingInterval)
monthlyIdealEquivalents        = elapsedBillingSeconds / (7 × 24 × 60 × 60)
monthlyPacePercent             = 100 × monthlyUsedEquivalents / monthlyIdealEquivalents
billingElapsedPercent         = 100 × elapsedBillingSeconds / (cycleEnd − cycleStart)
dailyUsedPercent               = 100 × Σ allocatedWeeklyAllowance(W, localDay ∩ elapsedBillingInterval)
```

Evaluate the monthly ratio only when elapsed time is positive and observations support a score. Use half-open intervals to avoid double inclusion at boundaries. Validate input timestamps and positive durations before applying the formula. The daily figure is a share of a single weekly allowance, even when a calendar day contains portions of two separate windows. Sum the separately prorated portions. Daily estimates reconcile to the monthly numerator before display rounding. Use exact arithmetic to reasonable precision internally, then round monthly pace and cycle elapsed to a whole percentage. Five-hour readings are plotted separately and excluded from both sums because they can reflect the same usage as weekly readings.

| Example | Expected result |
| --- | --- |
| Fourteen elapsed days with two full, adjacent weekly readings at 100%. | 2.00 used ÷ 2.00 ideal = **100% of ideal**. |
| Fourteen elapsed days with one fully used weekly window and seven days of covered inactivity. | 1.00 used ÷ 2.00 ideal = **50% of ideal**. Unobserved days instead produce a qualified partial estimate. |
| Seven elapsed days with 50% used in one weekly window. | 0.50 used ÷ 1.00 ideal = **50% of ideal**. |
| Three and a half elapsed days and the current weekly meter already reads 65%. | 0.65 used ÷ 0.50 ideal = **130% of ideal**. |
| An 84%-used weekly window spans seven days and 12 hours fall in a calendar tile. | **6.0%** of one weekly allowance on that date under time allocation. |
| A 70%-used complete weekly window contributes only two of its seven days to the billing cycle. | **0.20** weekly allowances enter the monthly numerator. |
| B4’s **Weekly timing unavailable** fixture with seeded weekly history. | **38% of ideal** at **94% of cycle elapsed**, qualified as **Dated windows only**. The current undated reading stays visible in the live Weekly bar. |

### Coverage and explanation

- Keep calendar elapsed visible when billing dates are known. Show **Monthly pace unavailable** if elapsed time is zero, no usable weekly evidence exists, or input is invalid. Show **0% of ideal** only when observations support zero usage over the elapsed interval. Never treat an empty store as measured zero.
- When only some dated windows are known, qualify any partial numeric score, for example **Dated windows only** or **Incomplete history**. Retain the full elapsed-time ideal denominator, including idle gaps. Only documented or consistently observed inactivity can be presented as such. A gap in polling remains unknown.
- Label frozen or stale historical input **At last reading**. Show the cutoff date in detail. Separate the advancing cycle elapsed percentage from the older data cutoff if the numerator has frozen. One result can be both stale and incomplete; preserve both facts in the expanded explanation.
- The info block explains the worked numerator and denominator, the continuous ideal baseline, partial-day and billing-boundary allocation, dated-window coverage, and why 5-hour usage is outside the sum. Include the three blue legend keys and the marker key. In the calendar, describe height as window percentage and the bottom text as estimated usage assigned to that day. Monthly pace compares normalized weekly units and supplies neither precise per-day provider accounting nor a monthly quota meter.

## 6. Live billing data and observation history

### Required inputs and fallback

The existing Codex parser supplies account identity when returned, ordinary permission and validated per-window usage, reset and duration. The successful-read callback also supplies a local observation timestamp. The current endpoint and parser supply no subscription renewal dates and no authoritative history across prior windows. Keep the native billing feature gated by real inputs.

| Input | Implementation contract |
| --- | --- |
| Subscription cycle | No authorized Codex API billing source. **Product decision 25 November 2026:** Settings → Account → Codex **Plan auto-renewal date** (ChatGPT Billing copy). Resolve the monthly anniversary cycle containing `now`; unset prompts to set the date. Do not infer a cycle from a weekly reset, first observed use, Cursor’s bill or a fixed 30-day interval. |
| Hide idle 5-hour | **Product decision 25 November 2026:** Settings → Account → Codex **Hide 5-hour window until started** (default off). When on, omit an ordinary ≈5-hour window with used % ≤ 0 from menu bar and dropdown until usage begins; weekly stays. Refresh rules and billing inputs keep the raw windows. |
| Ordinary window identity | Resolve the authenticated account/workspace, ordinary bucket and duration independently of provider slot layout. Preserve identity through validated slot changes. Reject ambiguous candidate windows from the aggregation and expose a coverage qualifier. |
| Historical readings | Persist account-scoped snapshots or window summaries that retain duration, reset anchor, last valid used percentage and observation timestamp, transition classification and coverage metadata. Stop observing on disconnect/disable. Isolate history on account changes and restart. Define retention, removal and any opt-in during planning before enabling new collection. |
| Window transitions | Open dated history only with defensible evidence of an active period. Stable repeated snapshots update the same record. A new anchor after a known boundary can support an observed rollover; a changed anchor before the scheduled end is a schedule change and requires a separate state. Idle, missing, failed or stale reads and device sleep cannot manufacture closes or usage. Ordinary ≈5h windows with used % ≤ 0 (Codex has not started the window; `resetsAt` often drifts) are not appended, are purged from stored history on load/prune, and are omitted from the week strip and monthly/calendar short layer. Keep duplicate observations and overlap reconciliation idempotent. |
| History reuse | Reuse the existing successful, validated quota-read hook. The chart cache replaces a meter’s active series at rollover. The optional ratio history records short-window peaks and weekly deltas for another purpose. Use neither to invent previous weekly closes or daily allocation. Start reliable historical coverage from the new observation path. |

One provider read serves all windows. Store and render metadata locally without persisting credentials or raw payloads in the observation history. Keep the existing auth generation check so responses from a previous signed-in state cannot update the current card or history. An unavailable monthly view does not prevent ordinary quota display, refreshing or chart use. The weekly short-window strip can use verified local window history independently of billing dates.

### Code and contract touchpoints

| Responsibility | Existing code to inspect |
| --- | --- |
| Dropdown composition, clock, notices and layout controls | [MenuBarWindowPanel.swift](../../QuotAI/MenuBarWindowPanel.swift) · [QuotaStore.swift](../../QuotAI/QuotaStore.swift) |
| Native preferences and menu pins | [SettingsView.swift](../../QuotAI/SettingsView.swift) · [MenuPinsView.swift](../../QuotAI/MenuPinsView.swift) |
| Quota meters, elapsed projection and classification | [MenuPresentation.swift](../../QuotAICore/Sources/MenuPresentation.swift) · [PaceAlertBands.swift](../../QuotAICore/Sources/PaceAlertBands.swift) · [Pace chrome contract](../../docs/pace-chrome.md) |
| Codex schema, sign-in and successful-read integration | [CodexQuota.swift](../../QuotAICore/Sources/CodexQuota.swift) · [CodexQuotaStore.swift](../../QuotAI/CodexQuotaStore.swift) · [CodexQuotaViews.swift](../../QuotAI/CodexQuotaViews.swift) |
| Chart behavior and separate history | [PaceHistoryChart.swift](../../QuotAI/PaceHistoryChart.swift) · [PaceHistorySampleStore.swift](../../QuotAICore/Sources/PaceHistorySampleStore.swift) · [Shipped 5-hour-to-weekly ratio spec](../codex-5h-weekly-ratio/spec.md) |
| Prototype evidence and native seeded preview | [Browser behavior](../quotai/window-prototypes/experiments/codex-quota-utilization/allowance.js) · [Prototype styling](../quotai/window-prototypes/experiments/codex-quota-utilization/allowance.css) · [PreviewApp.swift](../../QuotAIPanelPreview/PreviewApp.swift) |

## 7. Implementation sequence

Branch: **`feat/codex-quota-utilization-cursor`**. Tickets: [`.scratch/codex-quota-utilization/issues/`](issues/).

1. **Implement layout selection and chart visibility.** Add shared dropdown preferences and header controls, connect the native Display setting and optional Actions row, and verify the existing List and chart behavior through the ordinary entry points. Open **0.25.0-rc.1** when this phase’s product work starts.
2. **Build provider cards from the existing stores.** Introduce a shared native component for usage, elapsed, timing, help and notices. Add state derivation for staleness and reset-pending data. Verify repeated refreshes and account/provider-state changes with the real action paths and seeded previews. This phase can ship independently of billing dates if approved.
3. **Establish billing and history inputs.** Verify account-scoped billing dates and ordinary window identity. Build the observation store and fixtures before computing live monthly results. Verify natural short and weekly transitions through passive reads where available, including a post-reset idle interval and the next genuine work session. Leave unknown starts and unavailable billing dates explicit.
4. **Implement billing views and calculations.** Add the week strip (placement, heat, toggle, scale), monthly disclosure, timeline, segmented view, calendar (~30 px day overlays), estimates and information block from one observation model. Verify both the formulas and app behavior with the named fixtures and edge cases below. Keep monthly numeric results unavailable until prerequisites are supported.
5. **Verify and promote.** Follow the repository’s release-candidate workflow. Update the [product contract](../../docs/pr.md), [architecture contract](../../docs/tech-specs.md) and [Codex behavior contract](../../docs/codex-quota.md) with dated decisions and verification evidence. Run `make test`, exercise the seeded native preview across the accepted states and update the dropdown baseline after approval and verification. See the [prototype promotion workflow](../../docs/agents/ui-prototypes.md).

**Locked implementation decisions (25 November 2026).**

| Decision | Choice |
| --- | --- |
| Preference defaults | **List**, pace chart **visible**, Actions layout shortcut **off** |
| Monthly disclosure first use | **Collapsed**; each expand resets to the continuous one-row bar |
| Week-strip toggle | Default **on**; persist independently; auto-suppress when short meter or weekly bounds missing |
| Billing dates | No inference from weekly resets. **Product decision 25 November 2026:** user-entered **Plan auto-renewal date** in Settings → Account → Codex (`codexPlanRenewalDate`). `CodexBillingCycleDates.resolve` maps the monthly anniversary to the cycle containing `now`. Unset → prompt to set the date. |
| Observation history | New file-backed Codable store (mirror pace / 5h→7d stores); account-scoped; purge on disconnect/disable; retain **90 days**; do not invent closes from pace samples or the 5h→7d ratio |
| Chart + Advanced | Panel-session filter/zoom restored if the chart remounts; Advanced remains the existing popover and is independent of Cards / chart hide |

## 8. Acceptance checks

All checks below are pending on the native implementation. The prototype links are design evidence. The worked examples and the B4 missing-timing result were checked against the prototype’s calculation functions on 24 November 2026.

| Check | Native acceptance |
| --- | --- |
| Layout controls | List, header Cards, Settings and the enabled Actions row agree immediately. Exactly one quota layout is visible. Toggle the optional row independently of the header. Relaunch and confirm the layout preference. |
| Chart toggle | Hide and show the entire chart in List and Cards. Check history after a successful refresh while hidden. Restore legend choices and panel-session zoom/filter, verify Advanced opens with zero discrepancies and existing ratio selection still works, and confirm notices and actions remain visible. |
| Visual parity | At the native panel width, verify equal card and tile widths, uniform 10 px reference text size (timing rows included — no per-side shrink), 14 px labeled usage bars, gaps, corner radii and one-line timing with reset stamps like **23 Nov, 13:31**. Check light/dark, long localized labels, large percentages, keyboard navigation, VoiceOver and Reduce Motion. Confirm 0%, a fill boundary through a label and 100% use the correct split colors. |
| Provider visibility | Check Cursor Models alone and with Other Models; Grok available and unavailable; Codex ordinary 5-hour + weekly, weekly-only, unusual durations, reversed slots, ambiguous durations and additional buckets. A disabled or disconnected account exposes no prior account’s quota or billing. |
| Elapsed timing | Verify elapsed duration and scheduled reset time for each active meter. Test 0%, an exact segment boundary, a partial segment and 100%. Only the filled part of the incomplete segment pulses. Test panel reopen/wake and midnight without requiring a network read to advance timing. |
| Reset and stale | Exercise B4’s **Stale readings**, **Weekly reset passed**, **Weekly reset confirmed**, **No active use observed**, **Weekly timing unavailable** and **Early reset observed**. Check stripe placement, frozen reported usage, live stale countdown, 100% reset-pending elapsed, missing/zero semantics, no redundant notice and no invented renewal. |
| Limit and permission | Use **5h limit reached**, **Weekly limit reached**, **5h ends after weekly reset** and **Provider reports a block**. Add fixtures for both exhausted, equal reset times, nullable permission, a separate exhausted bucket and missing usage. Verify one block notice and the correct limiting-window explanation. |
| Refresh and errors | Card Refresh reads only Codex, shows progress, rejects repeated triggers while in flight, stays actionable after failure and updates on success. Test provider failure plus a simultaneous Cursor discrepancy. Check manual, automatic and quiet-hours behavior against the existing refresh contract. |
| Monthly controls | The title-aligned **Monthly billing cycle** control starts collapsed, hides the section, then reopens the continuous bar even after using Segments, Days or Calendar. **5-hour in weekly** toggles the week strip independently and persists across relaunch. Verify matching subtle selected styling (weight 400, 4 px gap) across title toggles, Segments, Days and Calendar, and all monthly render states. **Days** shows numbers above the one-row bar and on calendar tiles; off hides both. Expand and collapse both info panels independently. Each shows a divider and appears directly beneath its respective title. |
| Billing plot and weekly strip | Place the strip inside the Weekly group between usage and elapsed. Verify 14 pt gray vertical bars (height = % used), centered **5-hour in weekly** title, clipping at weekly bounds, and auto-hide when short/weekly timing is missing. On the monthly plot, at a cycle boundary and for overlapping short/weekly windows, verify clipping, darker short blue layers on top, the time marker, dates, 0–100 fill heights and gray gaps. Test the missing billing-dates fallback with otherwise healthy live quota. Confirm the hairline divider between Codex 5h and Weekly only. |
| Calendar | Use the **Billing cycle starts Wednesday** fixture plus a Sunday start and a cycle that ends at local midnight. Verify weekday alignment, stable tile widths, **~30 px** day plot overlays, overlay date, rounded visible fills, day clipping, the bottom estimate with blue glow, the current marker and a daylight-saving transition. |
| Monthly/daily arithmetic | Run the worked examples, a partly elapsed final week, partial first and last days, two weekly contributions on one day, corrections and an above-ideal result. Verify daily totals reconcile before rounding. Test zero elapsed, absent history, known inactivity, an undated current window, a stale cutoff, weekly-only and overlapping replacement windows. |
| Persistence and isolation | Exercise duplicate refresh, restart, rollover after sleep, early replacement, missing timing, failed read, account switch and disconnect. Verify no fabricated closes, duplicate contributions or cross-account reuse. Existing pace history and optional ratio data still behave as specified. |

### Related work and status

The 24 November 2026 review of open and closed repository issues found [#54 · OpenAI usage and quota tracker](https://github.com/marotron/QuotAI/issues/54) as the parent. [#17 · Historical used / elapsed trajectories](https://github.com/marotron/QuotAI/issues/17), [#47 · Pace surplus/deficit proposal](https://github.com/marotron/QuotAI/issues/47) and [PR #62 · Codex 5-hour-to-weekly ratio](https://github.com/marotron/QuotAI/pull/62) describe adjacent behavior. On 25 November 2026 the handoff absorbed B4 prototype deltas (week-strip placement, heat ramp, toggle, calendar overlay height, toggle chrome, stacked-window divider) and locked preference/history defaults. Implementation proceeds on `feat/codex-quota-utilization-cursor`. The live billing source and account observation coverage remain to be established.
