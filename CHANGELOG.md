# Changelog

## [Unreleased]

## 0.29.6 — 2026-12-15

### Fixed

- Release DMGs contain only Apple Silicon binaries, avoiding the extra download size of the Intel slices included in 0.29.5.

## 0.29.5 — 2026-12-15

### Fixed

- Rankings model dots stay clickable after selection, and drag-to-zoom works while the model card is open. Double-clicking empty plot resets zoom without interfering with rapid model switching.

## 0.29.4 — 2026-12-15

### Added

- Forcing a Rankings refresh now summarises what changed against the previous top-80 list in a dismissible strip under the meta line: new models, models that dropped out, and models whose score or cost/task moved (names capped at three per category, with a `+N more` tail). A refresh that changes nothing says so; the first-ever download and automatic due refreshes stay silent.
- The Rankings “Click a model for details…” hint now hugs a single line and gains a **Dismiss** button. Dismissing hides it for the session; hovering the chart then shows a small ⓘ button in the plot’s bottom-right corner that brings the hint back. While the hint is visible the ⓘ button never appears, and it returns on the next launch.

### Changed

- Clicking an empty part of the Rankings plot now clears the selected model and hides its detail card, returning to the hint strip (or to nothing if the hint was dismissed); ending a brush-drag zoom never counts as an empty click. The hover ⓘ button also appears while a model card is showing, and clicking it clears the selection and brings the hint back.
- Rankings legend pills gain a fourth state, **Hide** (cycle: Show → Connect → Hide → Off). A hidden lab’s models leave the chart entirely — no dots, lines or deal halos, no hover, and the score axis recomputes from visible models only — while its pill keeps the lab name with no dots icon. The choice persists across relaunches like the other states.
- Rankings legend pills in Show and Connect now carry a washed vendor-colour fill (Connect keeps its vendor border); Hide and Off stay clear and fade to 0.4 opacity — Hide’s name only, Off’s icon and name.

### Fixed

- Rankings hover tooltips, the hover ⓘ button and the zoom Reset badge expansion had stopped responding: the chart’s hover tracking cancelled itself ~5 ms after each first move event (the state it set rebuilt the overlay and tore the tracking down, clearing the hover it had just reported). Hover is now tracked by a stable AppKit tracking area that survives overlay rebuilds, and double-click zoom-reset is handled by the same location-based tap gesture as model selection, since the old double-tap recogniser no longer fired next to it.
- The Rankings zoom badge’s “Reset” label flipped between gray and blue depending on whether the pointer was exactly on the button; it is now always blue while the expanded Reset button is shown. The ghost ×N badge stays gray, and the blue/red ×N while brush-dragging still previews a valid or too-small selection.
- Rankings chart clicks stopped working once the pointer had crossed the hover ⓘ button: its button-hover state stuck true and swallowed every later tap, so models could neither be selected nor cleared by clicking empty plot. Chart taps are now location-based (`SpatialTapGesture` resolving the nearest model from the click point), the ⓘ’s visibility depends only on continuous chart hover, and a tap that travelled is treated as a brush drag rather than a click.

## 0.29.3 — 2026-12-14

### Added

- Settings → Display → Codex gains a **5-hour wait motif** picker (Rings): **Mug + countdown** (default, the 0.29.2 look), **Mug only**, or **Ordinary dial** (no motif while the 5-hour window is exhausted).
- Settings → Display gains a **Menu bar text size** picker (Rings): **Small** (10pt, default) or **Large** (12pt) for the text beside the dials and motifs. Deal-tag timeout values scale too, with their unit letters rounded to 10pt at Large.

### Changed

- The coloured menu-bar option is renamed from “By pace” to **Color** (Settings → Display → Color mode); stored preferences are unchanged.
- Menu-bar beside readings in Rings now all print in the true monospaced light font (`.AppleSystemUIFontMonospaced-Light`) — percentages, remaining time (`5D`), Codex window prefixes (`5H`), lockout countdown and deal values alike, with capital time units after a small digit–unit gap. Only the deal tag's `FREE` lettering keeps its semibold system font. Panel time strings keep their lowercase units.
- The Rings digit–unit gap tightens from 1.6pt to 1.2pt and `%` takes the same space as a unit letter (`38 %`); the Bars style is unchanged.
- Ordinary Rings units — `%` and time letters alike — now dim to white@0.62 in both Color and Monochrome, the same unit shade as the deal and lockout units in Monochrome, while their digits keep the full or faded line ink. Unit ink now uniformly follows the associated reading: deal/lockout units take their thing's colour (green/red in Color, dimmed white in Monochrome); ordinary units take dimmed white.
- The menu-bar deal tag and Codex lockout countdown drop their zero padding when both stacked values are single-digit (`01D` / `04H` → `1D` / `4H`); a mixed stack keeps the alignment zeros.

### Fixed

- The menu-bar deal indicator (FREE tag, timeout values and green-text style) now follows Monochrome instead of staying green.
- The Codex lockout countdown gains a small gap between digits and unit letter; in Monochrome the mug's coffee fill is white against the `#9e9e9e` glass, steam waves shade grey at the edges and white inside, unit letters print in `#fc8780` (Color) / `#9e9e9e` (Monochrome), and leading zeros print in the lighter `#9e9e9e` grey in both color modes. The whole mug glyph sits lifted in its slot, steam nearly touching the top without cropping.
- The deal indicator shares the lockout print: the same small gap before its unit letters, unit letters in the main tag green `#2db84e` (Color) / `#9e9e9e` (Monochrome), leading zeros in `#9e9e9e` in both modes, and the FREE tag nudged 0.5pt up so it sits optically centred with its values.

## 0.29.2 — 2026-12-14

### Changed

- The Codex 5-hour lockout wait face drops the stopwatch disk, crown and pie reveal: the dial now shows a tall glass mug in dial-critical red (grey in Monochrome) whose coffee level sinks from full to empty and whose steam waves fall from five to none as the wait runs down. The countdown beside it now prints like the deal tag — zero-padded values with uppercase units (`01H` over `49M`) — all in a monospaced font set close to the mug — significant digits print white, leading zeros stay grey, and the unit letter is thin and red. The deal timeout print now uses the same monospaced font.

## 0.29.1 — 2026-12-14

### Added

- The Cursor card header gains a bright green tag button beside **Favourites**/**Rankings** while a model deal is active. Clicking it marks the deal seen and shows its card above the quota bars in the same deal-row format as Rankings (tag icon, family pill, effort score range, plus how long the offer still runs in its “Free until …” badge); click again to hide it. The icon dims once every active deal has been seen — no background while its card is hidden, and hovering flips its colors to the opposite state — until a new deal arrives.
- Every panel notice gains a small **Dismiss** button on its text line. Dismissing hides that exact notice instance for good (persisted across relaunches), while a new discrepancy, quota reset or model deal still appears; dismissing the latest discrepancy or reset does not fall through to older events.
- Rankings gains a refresh button beside its CursorBench meta line. The line now shows when the full list was last downloaded (`refreshed 10 Dec, 19:11`), the button's tooltip names the next scheduled refresh, and clicking it re-downloads the full top-80 list immediately — if that download fails, the previous chart and refreshed time stay as they were.

### Changed

- The menu-bar deal tag cuts its lettering through to the menu bar background.
- An active dated Cursor deal can show its countdown beside the menu-bar rings. Settings → Display → **Deal countdown** offers **Show timeout**, **Show only tag**, **Show tag + one value**, and **Show tag + two values**. The default places stacked values such as `08 D` and `13 H` next to the green **FREE** tag. Existing text and vertical-tag settings retain their corresponding styles.
- Cards, Favourites and Rankings show the remaining time inside the green “Free until …” badge. It counts down in days and hours, then hours and minutes, and updates each minute while Deals is open. The tooltip and VoiceOver label give the exact local deadline.
- The Codex 5-hour lockout countdown beside the wait-motif dial now carries units (`4h` over `37m`; `42m` over `10s` under an hour) at the standard beside-ring text size, keeping its grey, light, right-aligned rendering.
- All menu-bar beside-ring readings (dual percentages, single and remaining-time columns) now render in light weight, matching the lockout countdown; text inside the dials keeps its previous weights.
- Menu-bar auth errors no longer replace the icon with a warning triangle and `QuotAI · auth` label: the Cursor and Grok dials grey out in place (bars likewise) and a single segment travels around their time rings until re-auth succeeds — including before the first successful fetch, when no period exists yet; Codex keeps its colour and the panel notice is unchanged.
- Panel notices (discrepancy, model deal, resets and the like) now use 10pt text, matching the Cards timing row under the elapsed bar.
- History marks a superseded Codex weekly window with a short amber band from its last reading to the new window's first reading and a gray scheduled remainder, instead of amber-shading the whole overlap; back-to-back early resets no longer cover most of a short-lived window's chart.
- History chart hover tips also show the calendar date and time at the hovered elapsed position, including over stretches with no snapped reading.

### Fixed

- Email alerts validate the server port and addresses, handle multiline SMTP replies, and time out if the server stops responding. Quota refresh continues independently of email delivery.
- Rankings keeps the current filters when refreshes overlap, limits the size of the downloaded catalogue, and uses local dates and times for refresh labels.
- Anchor cached Cursor deals to their first observation and apply deal evidence to the time of the turn. Keep the Deals chevron in sync with the expanded section.
- Retain a verified Cursor session in memory when Keychain cannot save it. Show the authentication notice again on a new outage.
- Isolate preview history and use the bundled Rankings fixture in previews. Protect the Rankings cache from stale concurrent writes and stop the menu-bar animation timer when idle.

- Cursor re-auth accepts encrypted opaque refresh tokens alongside the access JWT, including sessions created by signing back into Cursor Desktop.
- Cursor re-auth reads both tokens from one database snapshot and asks macOS for the Safe Storage key once per import. Each refresh tries each credential source at most once, uses a newly imported session directly, and saves it only after Cursor accepts it. A declined Keychain prompt or unreadable Cursor session has a specific error message. The panel auth notice offers **Re-auth** beside **Dismiss**.
- Xcode Canvas previews skip quota polling, quota refresh requests and Keychain access used by Cursor, Codex and email settings.
- Discrepancy detection no longer flags activity on models with an active “Free until …” catalogue deal as unbilled, and the suppression lifts automatically when the deal ends.
- Cursor Models increases following local Auto turns routed via Connect fallback are no longer reported as unattributed; own-key named models still stay out of Cursor quota matching.
- Very long turns (over an hour) no longer raise “unbilled” warnings that billing verification could never check; they stay pending instead.

## 0.29.0 — 2026-12-10

### Added

- Opt-in **Detect Cursor model deals** (Settings → Account → Cursor activity): an hourly, fail-silent check of the Cursor model picker catalog that surfaces new models and temporary free offers as a panel notice and an optional macOS notification. Rankings gains a Best-overall-style **Deals** block when a deal is active, with a green halo on matching chart points. It reads picker metadata only and never runs a model.
- The Favourites card shows the same **Deals** block, favourited rows matching a deal carry its green badge, and each deal row lists the CursorBench score range across its effort variants (lowest → highest) when the deal model is benchmarked.
- History identifies observed or possible early Codex weekly window resets and highlights the remaining scheduled portion of the old window.

### Fixed

- Cursor deal rows hug their single line instead of stretching to the two-line 41pt sub-card height used by Best overall.
- Cursor deal badges (“Free until …”) use a solid green fill with white bold text, matching the Weekly quota label.
- Settings window hugs its 460pt content column again; the Reduce transparency surface no longer expands the ideal window size into a saved oversized frame.
- Cursor model deal notifications ask for permission when detection is switched on and retry pending deals until delivered, instead of losing a deal whose first background delivery silently failed.
- Blocked Codex Cards scroll their warning text with a composited, linear animation.
- Reset events remain available alongside their compacted quota history.
- Live pace chart endpoint labels stay visible near the plot’s right edge.
- Rankings score labels and gridlines align with the plotted model scores.
- Exhausted Cards windows keep the elapsed part of a partial time segment visible beside the yellow time left.

### Changed

- Settings → Account → Cursor activity groups each detection toggle with its notification toggle, renamed **Notify about discrepancies** and **Notify about model deals**.
- Blocked Codex Cards use a washed yellow used span when **Wash unused usage track** is on, retaining the yellow remainder and hazard legend.
- Chart zoom badges (pace, history, and Rankings) shrink to a translucent magnification hint when idle and expand back to the **Reset** button as the pointer approaches, so points underneath stay visible and hoverable.

## 0.28.1 — 2026-12-07

### Added

- Settings → Display → **Reduce transparency** uses solid app backgrounds and chart tips for easier reading.

### Changed

- Cards → Cursor groups **Favourites** and **Rankings** under **Models:**, with a star and trophy beside their labels.
- Rankings vendor pills keep their **Show** / **Connect** / **Off** state across relaunches and card rebuilds, so the chart reopens with the same connected lines and faded vendors.

## 0.28.0 — 2026-12-07

### Added

- Cards Cursor card **Rankings** subtle swaps the card body for a CursorBench score×cost scatter (bundled top-80 full list, family legend, **Other only**, drag X zoom ≤×10).

- Rankings vendor pills: each vendor in the legend is one pill with a zig-zag motif. Click cycles **Show** (dots only) → **Connect** (the same model line, such as Haiku 5.5 High / Medium / Low, is joined by a thin line in the vendor colour) → **Off** (washed-out dots, no line). The state resets on relaunch.

- Rankings **Meta** family: Muse models are grouped under Meta (blue) instead of Other.

- Rankings and the Favourites card remember whether **Best overall** and the Rankings **Favourites** list are expanded or collapsed, across relaunches.

- Rankings legend labels take their vendor colour, matching the chart points.

- Rankings Claude colour is the Claude mascot's clay orange, replacing the Cursor violet.

- Rankings Meta is rose and Non-US (formerly Chinese) is gold, so they no longer look like Gemini or Claude.

- Rankings vendor pills never change background on hover or press. Show has no fill or border, Connect adds a vendor-coloured border, and Off fades the pill.

- Rankings Non-US covers non-US labs beyond China (for example Mistral and Cohere) and matches whole name words anywhere in a model name, so refreshed models such as Qwen or Kimi land in the right family.

- Rankings legend: the vendor-coloured zig-zag motif sits before each vendor name inside one 16 pt pill, with 2 pt spacing between pills. The chip dot is removed.

- Rankings favourites: star the clicked model, family-colored star marks on the chart, list under the detail strip.

- Cursor card **Favourites** subtle (always next to **Rankings**) swaps the body for favourited models (score / cost badges, optional ≤32-char note badge).

- Settings → Display → **CursorBench**: max cost/task, model count, and full-list refresh interval (default weekly).

- Cursor **Rankings** and **Favourites** show a **Best overall** reference above the favourites list: a label over a sub-card with the highest score in the unfiltered CursorBench list, formatted like the favourite rows (family pill, score and price badges, tokens and steps on line 2).

### Changed

- Rankings caches a full top-80 CursorBench list (auto-refresh on the Display interval), then keeps a filtered projection from max cost + model count (defaults **$10** / **50**) until the next refresh or a settings change; scatter X domain follows the max-cost setting.

- Rankings detail strip is click-only; hover shows a small on-plot tooltip. The detail strip is a 41 pt sub-card matching **Best overall** (star toggle, name, family pill, score and price badges, tokens and steps on line 2).

- Cursor **Favourites** / **Rankings** are mutually exclusive card-body modes.

- Cursor **Favourites** card: **Best overall** now sits above **Favourite models**, with the **CursorBench 4.1 · as of** date and the **CursorBench 4.1** name links to the original ranking (same link style as **Rankings**); the list header's **Edit list** reads **Done** while editing; header and label text is 9 pt. The same **Edit list** / **Done** toggle appears on the favourites list under **Rankings**. When that list is collapsed, its header shows the item count on the right. **Best overall** and the Rankings **Favourites** header are buttons that show or hide their sections (Favourites hides the list; Best overall hides its sub-card, and the label stays). Both labels show a chevron: down when shown, right when collapsed.

- Cursor **Rankings** card title is **Models**; **CursorBench 4.1** links to the original ranking, and the family legend pills (Claude, Gemini, GPT, Grok, Meta, Non-US, Other) cycle Show / Connect / Off on the scatter; Off fades a vendor's dots instead of hiding them.

- Favourites rows: right-align note → score → price on line 1 (note truncates only when the row is tight); header **Edit list** (rightmost) reveals pen + × on every row; expanded adds tokens / steps on line 2; list is score-sorted best→worst.

### Fixed

- **Hide 5-hour window until started** judges remaining from the last Codex quota **read**, not live local countdown — so a floating idle ≈5h `resetsAt` no longer unhides the bar or ticks elapsed after a few minutes while used is still 0%.

- Rankings hover tooltip sits beside the mark (not on top of it) so the point stays visible.

- Favourites score / cost badges no longer duplicate `%` / `$` icons next to already-formatted values.

- Favourites note max length is **32** chars.

- Rankings scatter points use family colors again (custom star symbol had forced accent blue).

- Favourite stars (chart, detail strip, lists) use family colors; detail-strip and list stars share one size.

- Rankings **Other only** drops only Composer and Grok (Haiku / Opus / Sonnet stay).

- Rankings loads the bundled `cursorbench-top80.json` (Copy Bundle Resources + postbuild embed; XcodeGen `resources:` alone was not copying it).

## 0.27.4 — 2026-12-06

### Fixed

- **Hide 5-hour window until started** also treats a shortened Codex countdown as started (used % > 0 **or** remaining under ≈5h, e.g. 4h 55m still at 0%), so tiny first uses are not left hidden behind a floating full-length idle poll.

### Changed

- Discrepancy hover-tip rows (`unattributed` / `unbilled` …) move from the Live pace chart to History → Events → **Discrepancies** (same cluster under the cursor, 1–3 nearest events).

- Panel header uses one 6 pt gap for layout icons, dividers, and the version chip (selected backgrounds no longer sit flush).

- Cards provider headers keep monochrome (primary) lab avatars; List meters and the pace chart keep series tones.

## 0.27.3 — 2026-12-05

### Fixed

- History → Events → **Resets** browses a curve that hosts mid-window resets (keep current when it already does; otherwise the newest matching saved window) so amber soft bands show on tab click, not only after selecting a row.

### Changed

- History Events tab bar uses the same 10 pt group radius and hover/selection chrome as History / Compare / Events; tab avatars flip to white on the menu-blue hover.

- Compare’s **Add window** control (was **Add curve**) uses the same compact pill chrome as the row remove button.

## 0.27.2 — 2026-12-05

### Fixed

- **Wash unused usage track** tints the dim Cards usage span with a lighter pace wash on both highlight modes: right (unused) when highlighting used, left (used) when **Highlight quota left** is on; the bright side stays full saturation.

### Changed

- **Highlight quota left** / **Highlight time left** also drive Cards: usage and elapsed bars paint the remaining side, and timing shows `% left` when time-left is on (Settings section retitled **Highlight remaining**).

- While a quota is exhausted and waiting on a known reset, automatic refresh for that family slows to every 15 minutes (instead of Fixed/Dynamic/high-usage acceleration); the usual short pull after the reset time still runs.

- When one Codex window is exhausted, sibling Cards windows that still show remaining allowance (for example Weekly while 5-hour is full) use grey used + yellow leftover with hazard rails and a scrolling blocked legend across the bar (no lock, wash, or caption); List keeps wash and a **Blocked · waits on …** accessibility hint. Grey stripes stay for stale refresh only. Sibling elapsed timing stays normal.

- An exhausted window’s elapsed track fills remaining time-to-reset with solid tape yellow, and the timing row shows an ink-on-yellow **Resets in … at …** chip (usage bar stays solid exhausted red).

## 0.27.1 — 2026-12-05

### Fixed

- Keep the Elapsed axis label aligned to the chart’s right edge when resizing.

### Changed

- Compare shows reading details on hover and gives the window selector more space.

- Reset uncertainty periods include the time at each endpoint.

- History Events discrepancy clusters and resets show their observed date ranges on the right.

- Format Codex 5-hour periods consistently in Live pace and History Events.

- Quota History uses concise date ranges and 24-hour times for same-day windows.

- New-install defaults match the approved Display / Alerts / Menu pins screenshots: Rings + By pace, nested Cursor with Other Models, Cards with corridor dots / wash / current elapsed mark, Codex menu-bar show + hide idle 5h + combine + expand idle weekly, highlight quota left, segmented elapsed ring with Icon center, corridor alerts with Cursor dials 40/99/35, Compact pins with Refresh all and Open Cursor Spending only. Beside-meter labels, blink/notify/email, color-elapsed-by-corridor, and pin Refresh interval stay off. Experimental Codex 5h→7d ratio, Codex enable, and discrepancy detection stay off. Existing installs keep their stored preferences.

## 0.27.0 — 2026-12-04

### Added

- Header History control beside the pace-chart toggle (List · Cards · Chart · History).
- History **Events** mode with full Codex 5-hour archives, discrepancies, and mid-window resets; selecting a row plots the matching curve with a caption and highlight.
- Live discrepancy and mid-window-reset notices open History → Events on the matching event.

### Fixed

- Live below-chart discrepancy and mid-window-reset notices only show for events in a current live quota window (prior-week Grok cliffs no longer linger under Live pace).
- Pace-chart end Icons stay fully visible when a tip sits on the 0% or 100% used edge (Other Models no longer clips under the plot floor).

### Changed

- Live below-chart warnings sit 8 points farther below the cards/chart.
- Settings → Refresh quiet hours: drop the arrow between **from** and **until**; the labels alone mark the window.
- History / Compare / Events charts show Live-style reading marks; a Readings chip beside Ideal pace shares the Live legend preference (default hidden).
- Settings → Refresh: Dynamic refresh keeps **otherwise refresh every** in the same schedule card; chip labels and units use the same 11 pt secondary style as Settings help notes.
- Settings → Refresh: Dynamic refresh schedule chips use fixed units (`hr`/`hrs` under reset, `min` for intervals) with compact number fields and label-styled unit text.
- Live pace Advanced is now current-week Codex **5-hour windows** only (teal bands + list); discrepancy and reset archives moved to History → Events.
- History → Events paints soft teal bands for the browsed weekly curve’s 5-hour list group (Live opacities), with a stronger selected band; the 5-hour list groups by weekly chart window under collapsible headers.
- History → Events tab click clears the row selection and soft-plots every tab event in the resolved window; Discrepancies switches to Cursor Models when needed and shows the Cursor avatar; discrepancy soft purple clusters and reset soft amber bands follow the browsed curve; the Discrepancies list groups by chart window → cluster → event.
- History → Events → 5-hour week header expand browses that weekly curve and soft-plots that group’s rows only (no row highlight yet); soft teal bands match the browsed week’s list membership rather than every overlapping archive window.
- History → Events → Discrepancies: cluster rows select/plot on the line without expanding; only the chevron toggles the child list, and the selected badge includes the chevron.
- History → Events drops the redundant “N events in this window” overview caption; row/cluster selection captions remain.
- Live pace hides below-chart notices while the 5-hour windows disclosure is open; collapsing it brings them back.
- Codex 5h→7d baseline prefers a weekly reading before the short window, else the first same-cycle reading within 65 minutes after start; repair can complete stored `missingWeeklyBaseline` rows from that fallback.
- Live **5-hour windows** header and Cards **5-hour in weekly** strip show the average ≈% of 7d from windows that have a ratio estimate.
- History → Events → 5-hour week headers show the same average ≈% of 7d for that week’s estimated windows.
- History → Events → 5-hour rows show Live Advanced ratio chrome (`≈N% of 7d | used`; selected row expands `5h→7d · peak · Δ7d · ≈%`).

## 0.26.3 — 2026-12-03

### Changed

- Pace chart Readings marks start hidden for new preferences; existing preferences are preserved.
- Reset regions cover the gap between the last pre-drop and first post-drop readings.
- The Advanced Codex tab shows the Codex avatar and “5-hour windows”.

## 0.26.2 — 2026-12-03

### Changed

- Remove the extra toolbar background around Return to menu to preserve its continuous corners.
- Give Return to menu more space from the window's right edge.

### Fixed

- Match the Return to menu button's hover styling to Open chart window.
- Make History records already added to Compare clearer with the existing accent outline and checkmark.

### Added

- Browse History records from all quota series together.
- Keep quota provider icons visible in the History and Compare menus on macOS 27.
- Remove the extra separator after the final History record.
- Match the Compare quota and window selectors to the 8-point continuous button corners.
- Match the History quota selector's 8-point continuous corners to the other buttons.
- Correct the History quota selector icon, label, and chevron spacing.
- Place Return to menu on the right side of the Quota Chart window title bar.
- Keep the Quota Chart title bar compact around its return control.
- Make the History quota selector visibly highlight on hover.
- Give History controls blue hover states and round chart plot corners to 4 points.
- Match chart toolbar hover states and grouped control corners to the approved preview, with contrast backgrounds for the pace swatches.
- Align the chart plot 8 points from the top of its card.
- Reduce card padding to 8 points, add space around the Focus chart button label, and set warning insets to 14 points with a 6-point icon gap and 8-point row gap.

## 0.26.1 — 2026-12-03

### Added

- Open **Quota history** from the pace chart to browse one saved window at a time. Add windows to **Compare** to plot different quotas and dates together, with a color and line pattern for each curve. While History is open, the menu panel shows only the chart and history controls (no meters, pins, or Settings/Quit chrome). **Open chart window** detaches History into a Dock-visible **Quota Chart** window and returns the menu to Live pace; **Return to menu** reattaches. When that window is open but not focused, Live pace shows **Focus chart** instead of the History icon. History labels use the provider icon plus a short kind (**Cursor**, **Other**, Grok **Weekly**, Codex **5-hour** / **Weekly**), match Cards 10 pt type, show the reading time beside used % (with date when the window spans days), and Compare rows can show/hide a curve with an eye control. Compare eye, color, and remove controls use tighter horizontal padding (color reduced least) and match small menu-picker height; History add-to-Compare uses the same chrome. History chart axes match Live pace (inset **Used** / bottom **Elapsed**, 25% grid, hairline plot box). History/Compare stays visible without an Advanced disclosure. Ideal pace uses the Live pace dashed-capsule legend icon. **Open chart window** sits top-right on the History card, opposite **Live pace**. Compare/History chrome buttons use a shorter 20 pt height with wider horizontal padding (especially remove). History/Compare sits on the Ideal pace row; History chrome buttons use menu-blue only on hover (selected stays quiet). **Browse by quota** sits below History/Compare with the reading time and used % on that row (footer quota line removed). History/Compare is leading; Ideal pace stays trailing.

### Changed

- Refined menu corners and chart toolbar spacing to the approved Swift preview, with consistent compact controls in the header.

- Tightened the menu window’s content inset from 14 to 7 points. The outer frame and wide action highlights use continuous corners, with tighter corners on the compact header controls. Header buttons align with the card borders, and warnings align with the card text. The larger refresh button has slightly rounder corners. The window shadow meets the visible panel edge.
- Codex 5-hour Rings lockout reveal uses the wait-motif face and coffee-cup cutout instead of the white pie + dark Codex mark. Unrevealed cover is absolute dial critical red (by pace, `#fc8780`) or absolute gray (monochrome, `#c5cad3`) with crown/pushers and a Coffee · v3 punch-out (fit 1.18, nudge X 1.0 / Y −0.55 pt); that whole cover vanishes as the pie grows. Revealed pie shows only the Codex mark in the same light grey as the beside countdown (`#9aa3b5`) — no green face fill. Lockout time left stacks beside the dial (`hh` / `:mm` when ≥1h, else `mm` / `:ss`), right-aligned.
- After a Cursor or Grok quota’s scheduled reset, QuotAI automatically refreshes that family about 10 seconds later instead of waiting for the next Fixed/Dynamic cadence or a manual refresh.

### Fixed

- Align the Live Pace plot 8 points from the chart card edges.

- Keep History visible when the menu panel resizes from Live Pace.
- Preserve completed Codex weeks when idle polls report floating resets. Quota charts connect successive saved readings and stop at the last reading. New compact windows use exact one-percentage-point steps.
- Quota history picker icons use the provider body cutouts at 12 pt (matching the live panel), history curves default to solid, compact rows say **Archived · compacted**, and discrepancy / mid-window-reset notices stay off the History panel.

## 0.26.0 — 2026-12-01

### Added

- Detect mid-window quota resets when used % drops by 5 or more points inside the same billing window. QuotAI records the cliff, shows a panel notice, and adds an Advanced **Resets** tab with amber chart marks. Existing Grok/Cursor cliffs backfill once from saved pace history. Pace and corridor math are unchanged.

## 0.25.2 — 2026-12-01

### Fixed

- Pace chart reading discs stay on the quota stroke: series lines use linear interpolation (matching hover), and spaced marks always keep local peaks/valleys so overview smoothing cannot float the curve above the discs.
- Pace chart zoom brush no longer beach-balls on dense history: zoomed reading marks keep ~5 pt spacing from the full series (instead of one disc per stored sample), each disc is a single `PointMark`, and brush previews skip sub-pixel domain updates.

## 0.25.1 — 2026-12-01

### Added

- Quota history settings can pause recording and choose whether to keep the previous window at full resolution. Existing charts stay available when recording is paused.
- Keep completed windows for all quotas in a compact 100×100 chart archive. The latest completed window for each quota keeps its original readings. Advanced can browse saved windows. Account settings show quota history storage and offer a confirmed delete action.
- Codex saves completed weekly readings locally. Advanced can show the previous Codex week on the chart, and Account settings can trim older Codex history while keeping the current and previous weeks.
- When the ordinary Codex ≈5-hour window is exhausted, the Rings menu-bar dial runs a local-clock lockout reveal: weekly elapsed stays normal; a clockwise pie reveals white used fill and a dark Codex mark, with a compact critical-red countdown in the center. The arc starts when used first hit 100% (from pace history when available), not merely when QuotAI first noticed, and is persisted across relaunch. Panel Preview can still exercise the same dial offline.

### Changed

- Pace chart saved-reading marks use a quota-colored target disc (translucent plate, thin ring, solid core). End tips keep the original halo+core look. A legend Readings chip toggles the mid-line marks.

### Fixed

- Pace charts show continuous traces through saved readings. Tooltips mark estimated values with an asterisk and explain it once. Zoom marks every saved reading in the window — including plateau points the zoomed line thins — and drops the empty-pad side veil that washed white over the quota line and Y labels.
- Grok Bot keeps its chart readings through small timestamp corrections and quota resets. Switch between saved Grok weeks in the chart’s Advanced controls after a weekly rollover.
- Codex keeps one 5-hour history row across a weekly reset. The expanded row shows the two time portions and shows weekly changes only where retained readings support them. Small shifts to a reset timestamp no longer close the 5-hour window early or erase the current weekly series.
- The active Codex 5-hour display calls out the earlier weekly reset when it falls within the short window. The 5-hour quota and its own reset stay visible in Cards.
- After a started Codex ≈5-hour window’s scheduled reset, QuotAI automatically refreshes about 30 seconds later instead of waiting for the next Fixed/Dynamic cadence or a manual refresh.

## 0.25.0 — 2026-11-30

### Added

- Choose **List** or **Cards** in the dropdown header or Settings → Display. The pace chart can be shown or hidden separately. Cards show usage, segmented elapsed time and reset details for Cursor, Grok Bot and Codex.
- Codex Cards can show active 5-hour windows inside the weekly bar and a monthly billing timeline with Segments, Days and Calendar views. Set **Plan auto-renewal date** under Account → Codex to use the actual billing cycle.
- In Rings mode, optionally combine the ordinary Codex 5-hour and weekly quotas in one segmented dial. The weekly ring can fill the circle while the 5-hour window is idle. Independently choose whether quota and time rings highlight the amount left.
- Cards offer colored elapsed corridors, optional corridor border lines or dots, a lighter unused track, and a current elapsed mark.

### Changed

- **Bars** and **Rings** are the two menu-bar styles and both apply to Codex. Display has separate Cursor and Codex controls, including Cursor ring nesting and the option to hide the Codex 5-hour window until it starts.
- **By pace** colors show green on pace, blue under pace, orange over pace, red when exhausted, and grey for unavailable or failed updates.
- Chart **Advanced** combines Codex window and optional 5h→7d details in one chronological list. The Discrepancies list can highlight individual events. Each count bubble controls its group's colored chart regions while Advanced is open.
- Settings help appears below the relevant control.

### Fixed

- Codex 5h→7d estimates use a saved weekly reading from before the 5-hour window. The app can correct understated history when the original readings are available, and omits the estimate when weekly readings are insufficient or show no measurable increase.
- Codex calculations ignore idle 5-hour observations, match only the ordinary allowance windows, and avoid double counting weekly windows when reset timestamps shift.

## 0.24.1 — 2026-11-23

### Fixed

- Opening pace-chart Advanced with no discrepancy clusters no longer traps on an empty `discrepancyClusters[0]` (crash in 0.23.0 on newer macOS when measuring the popover).

## 0.24.0 — 2026-11-19

### Added

- Experimental opt-in Codex **5h→7d ratio** tracker: closed 5-hour periods are recorded forever and listed under chart Advanced → Codex 5h→7d.
- Clicking a Codex 5h→7d Advanced row paints a teal band over that 5h slice on the pace chart when it falls inside the live Codex ≈7d window.

### Changed

- Pace-chart burn swatches use the same 16% corridor fills as the plot; Over / Under / Ideal / Discrepancies chips stay icon-only until hover.
- Offline / refresh failures use one discrepancy-style notice below the chart that names who failed; top and mid orange strings are removed. Failed providers’ meters dim and their age badges (plus Refresh all) use amber warning chrome. The Codex blocked-usage line uses the same notice format.

### Fixed

- Pace-chart end Icons and Labels stagger vertically when tips sit close in plot space, so series markers no longer stack (tip dots stay on true data).
- Pace-chart hover-expand legend chips hug their label width instead of stretching to a fixed 90pt.
- Codex 5h→7d tracker ignores idle short windows (used % ≤ 0 / floating `resetsAt`) and opens only after first usage.
- Existing idle `peak 0%` Codex 5h→7d junk rows are purged from disk on launch.

## 0.23.0 — 2026-11-16

### Added

- Display can segment menu-bar elapsed rings into hours or days for each quota window.

![Segmented elapsed rings in the menu bar](https://raw.githubusercontent.com/marotron/QuotAI/v0.23.0/docs/screenshots/segmented-elapsed-rings.png)

## 0.22.0 — 2026-11-16

### Fixed

- Refresh icons preserve their natural proportions when rotating.

- Cursor credential access no longer blocks the UI during refresh; refresh indicators rotate independently of SwiftUI updates.

- Refresh badge animations stop when the refresh completes.

### Changed

- The Codex blocked-usage notice moves below the chart and is hidden when an exhausted Codex meter already indicates the limit.

- Refresh controls use the circular arrow from the approved dropdown prototype.

- Refresh indicators rotate smoothly through the request and for one second afterward, then settle; provider badges transition gently back to their age.

- Refresh badges slide down to a stationary icon on hover; provider and Refresh All icons rotate only during the corresponding refresh.

### Added

- Plot Codex quota windows in the dropdown pace-history chart, with per-window filtering and reset-aware history.

## 0.21.0 — 2026-11-15

### Added

- Optional **Codex subscription quotas** with native browser sign-in, separate Keychain credentials, usage and reset times for each returned window, and optional per-window menu-bar indicators. No Codex installation or helper download is required.
- Configurable **Codex high-usage refresh rules** share one request across quota windows and respect quiet hours and retry delays. Codex history and notifications remain outside this first version.

### Changed

- Refresh settings place the Codex refresh button with the other manual refresh controls, wrapping to a second row when needed.

- Codex high-usage refresh rules appear below Grok in the shared Refresh settings section, with matching threshold and interval controls.

- The dropdown aligns Codex quota windows with the shared usage, elapsed, pace and reset columns. Its compact refresh header provides per-provider refresh buttons and a refresh-all control.

- Ring-center icon spacing is tuned separately for Cursor, Grok and Codex.

- Ring-center icons have a little more space between the icon and the surrounding ring.

- Icons inside menu-bar rings are shown at 50% opacity.

- Codex indicators use the OpenAI logo in the menu bar and panel.

- Codex menu-bar indicators follow Display style, color, icon, label, and ring-center choices alongside Cursor and Grok.

- Menu-bar rings have a thicker elapsed-time outline and wider separation; Codex windows use the same ring style and show elapsed time when available.

### Fixed

- The gaps between menu-bar rings are consistent across Cursor, Grok and Codex.

- Codex menu-bar rings, bars and labels display upright.

- The macOS application-menu **About QuotAI** opens the same About window as the dropdown, including the release-candidate label.

## 0.20.0 — 2026-11-14

### Added

- Optional **quiet hours** for automatic polling and a separate **Refresh on wake** switch
- **High-usage refresh rules** shared by Cursor Models + Other Models, with a separate Grok Bot rule; usage thresholds range from **0–99%**
- **Vertically draggable fields** for quiet-hours times and refresh-rule numbers, with added padding
- **Fastest refresh rate wins:** a five-minute usage rule and one-minute Dynamic cadence refresh every minute, including when Dynamic refresh accelerates as reset approaches

### Changed

- Settings separates **Account** from **Refresh**, bringing refresh status, controls, and schedules together in a new tab
- **Refresh on wake** and **Quiet hours** explain that wake refresh bypasses quiet hours when enabled, while scheduled polling stays paused; the notes also clarify manual, panel-open and app-launch refreshes
- **Panel version text** aligns with the right edge of the meter text, including when its button is hovered
- **Pace chart hover balls** are **75% transparent** for a clearer view of the trajectory underneath

## 0.19.3 — 2026-11-14

### Changed

- Pace chart hover balls are 50% transparent so the trajectory remains visible underneath

- Pace chart hover tooltips show used quota percentages and corridor boundary percentages with two decimal places, for example **95.24% used**

- Candidate builds show their `X.Y.Z-rc.N` version in About and the panel; the in-app changelog includes Unreleased changes while the public download stays on the last shipped release

### Fixed

- Cursor discrepancy warnings now selectively check billing records for unmatched activity and remove explicitly Free requests from the chart and notifications; bounded background lookups and a current-period cache avoid downloading the full usage history on every refresh

- Zoomed pace trajectories preserve the original readings and use the same linear interpolation as hover values, keeping the curve and hover ball aligned between refresh samples

- Pace chart hover tooltip keeps the two-decimal **Over ≥** and **Under ≤** readings on one line inside the tooltip background

- Long-running Cursor turns now match quota increases throughout their activity interval; missing-increase checks wait for same-meter observations after the latest activity plus grace

- Cursor activity explicitly routed with `reason: "byok-connect-routed"` is excluded from Cursor billing discrepancy matching; existing activity is rescanned once to remove stale custom-API warnings

- Cursor discrepancy detection now tracks ongoing Agent Host turns across log refreshes and relaunches, preventing false “meter increased without local activity” warnings; a one-time log rescan repairs stale activity end times
- Incremental Cursor log reads retain unfinished lines for the next refresh and save activity before advancing log offsets, avoiding skipped activity records

## 0.19.2 — 2026-11-12

### Fixed

- Pace chart hover tip keeps the same gap from the hover guide on both halves of the chart, whether or not the discrepancy section is shown

### Changed

- Pace chart hover tip uses a light translucent material with a faint blur on macOS 14–25 (Liquid Glass on macOS 26+ is unchanged)

## 0.19.1 — 2026-11-12

### Fixed

- Pace chart zoom now redraws the selected elapsed range at full chart resolution, using raw Y values so the visible curve aligns with its hover readings

## 0.19.0 — 2026-11-12

### Added

- Pace history chart X zoom: drag left↔right across the plot to select an elapsed range and expand up to ×10 (nested zooms allowed); live green/red selection feedback with a previewing ×N pill, and a `×N Reset` badge, double-click, or Esc to reset. Zoom is session-only — it survives history refresh remounts and clears when the panel closes
- Per-family corridor alerts: Cursor Models (+ Other) and Grok Bot each get their own corridor threshold profile; Settings → Alerts switches between the Cursor and Grok Bot profiles with independent dials, and the menu pace chart paints each family's corridor separately (overlapping fills dim to 10%)
- Grok Bot corridor defaults seed wider slack (over start 35%, full-before 85%, under-after 40%, under-min-end 90%, curve 20/20)
- Threshold dials show a drag tip with the period split, e.g. `40% · 2d 21h full quota before` (live billing-period length via `PeriodDuration`)

## 0.18.3 — 2026-11-12

### Fixed

- Pace history chart downsamples to 200 X-points and 1% Y-levels before building marks, which removes the menu-panel open latency from large histories; `.interpolationMethod(.monotone)` draws smooth Retina curves between the reduced points

## 0.18.2 — 2026-11-08

### Added

- Meter avatars in the menu panel cycle the pace chart: click once to solo that series, again to hide it, again to show all

### Fixed

- Advanced discrepancies open in a content-sized popover under the chart ellipsis, so expanding or collapsing the list no longer drops the menu-bar panel away from the menu bar

## 0.18.1 — 2026-11-07

### Fixed

- Launch after Keychain no longer stalls while discrepancy detection rescans Agent Host logs: scan runs in the background, log byte offsets persist across launches, and existing activity bootstraps offsets to EOF so upgrades skip a full historical re-parse
- Pace chart Discrepancies strip includes unattributed meter bumps alongside unbilled activity (was unbilled-only)
- Fewer false “Unattributed” discrepancies: a meter bump counts as explained when a same-meter turn’s active interval overlaps the bump (start through latest Agent Host activity for that UUID, or start alone), with a 20-minute lookback for meter lag
- Discrepancy notice under the chart puts full date and time (day, month, year, hour, minute) on the title row, not inline in the body

## 0.18.0 — 2026-11-07

### Added

- Optional Cursor usage discrepancy detection: compare local Agent Host activity against Cursor Models and Other Models meter changes, show the latest mismatch in the menu panel, and optionally send a macOS notification
- Current-billing-period-only local activity retention, with automatic reset when Cursor starts a new billing period

### Changed

- Discrepancy event list labels Cursor’s `default`/`auto` pool as `auto` (not `—`); strip kind text shortened to `Unbilled` / `Unattributed`

## 0.17.2 — 2026-11-05

### Changed

- Elapsed hover tip appends the elapsed share to the billing period, e.g. `Elapsed billing period: 53m of 7d → 1.23%`, with 2-decimal percent

## 0.17.1 — 2026-11-05

### Added

- Pace chart `Icons` toggle: show or hide the series avatars at the end of each line and in the hover tip, independent of `Labels`

### Changed

- Pace chart legend: `Over corridor` / `Under corridor` → `Over burn` / `Under burn`; `Exact pace` → `Ideal pace`; `Names` → `Labels`
- Burn chips use custom swatches: a blue band on top for under burn, an orange band on the bottom for over burn
- Legend chips grouped: `Over burn | Under burn | Ideal pace` and `Labels | Icons`, with hairline dividers between buttons; the visibility group wraps below the corridor group when the chart is narrow
- `Labels` and `Icons` no longer show eye icons; hidden chips dim instead

### Fixed

- Pace chart layer toggles stay as you set them after a reading refresh instead of resetting to all shown

## 0.17.0 — 2026-11-04

### Added

- Menu pins: choose rows in Settings → Menu pins to show in the menu bar dropdown (Refresh all, Refresh Cursor, Refresh Grok Bot, Refresh interval, Open Cursor Spending, Menu bar style, Color mode, Show Other Models, Beside meter toggles, Center, Blink on significant pace)
- Pinned dropdown rows read and write the same settings as Settings, in both directions; sections are titled in the rule (`—— ACTIONS ——`), with a vertical divider between the two columns in Compact
- Settings → Menu pins → Dropdown layout: `Compact` (smaller text, pinned rows in two columns, switches aligned in a vertical line) or `Normal` (regular text, one column)
- Dropdown rows use one text size and style: Compact matches the `Show icons` size, Normal matches Settings; hover highlight is menu blue with a white label; menu pickers show their current value with an up/down chevron instead of a bordered pop-up button

### Changed

- Settings help text on every tab uses the Alerts note style (caption, secondary, bulleted) and sits under the control, group, or tab it describes; notes match current behavior

## 0.16.0 — 2026-11-03

### Added

- Hover tooltips on meter-row facts: usage shows `Used quota` with 2-decimal percent, elapsed shows the billing period as a duration (`24d 21h of 30d`), pace shows `used ÷ elapsed` with 2-decimal percent
- Design-preview app target (`QuotAIPanelPreview`) with seeded meters/history for look-only panel iteration

### Changed

- Pace history chart axes: all ticks read as percentages, y title is `Used`, x title `Elapsed` sits between the 75% and 100% labels, `100%` right-aligned near the axis end
- Hover tip reworked: `Elapsed N%` leads on its own line, readings include clock time in compact form (`26 Oct 14:32`), divider before the corridor bands, corridor values read `N% used`, all text one shared smaller size, values same color/weight as the rest
- Hover circles on the chart match the current end-cap dots (halo + core) instead of oversized singles

### Fixed

- Ago freshness chips no longer truncate (`just…` → `just now`) and meter titles render in full (`Cursor Models`)
- Meter metric cluster stays flush right across rows even with full-length titles

## 0.15.4 — 2026-11-03

### Fixed

- Window panel meter title reads "Cursor Models" instead of "Models", matching the label used everywhere else
- Pace band end label for Cursor Models reads "Cursor" instead of "Models"

## 0.15.3 — 2026-11-02

### Fixed

- Re-auth / import works again with Cursor 3.27+ sealed editor tokens (`cursor-safe-storage`) by opening them with the local Cursor Safe Storage key

## 0.15.2 — 2026-11-02

### Changed

- Header version chip uses the same white-on-blue hover/press as panel action rows

## 0.15.1 — 2026-11-02

### Changed

- Status-row ago chips are per-family freshness badges: age-tinted inverse pie, hover SF Symbol refresh, click refreshes Cursor or Grok Bot without blanking the row
- Meter used / elapsed / pace / reset facts align in fixed trailing columns across rows

## 0.15.0 — 2026-11-02

### Added

- Menu bar **window panel** (Swift Charts): per-quota meters, pace history (used % vs elapsed %), corridor filters, hover tip, and actions
- Pace history sample store + chart model (Cursor / Grok series, exact-pace guide, over/under corridors)
- Version label in the panel header opens the in-app changelog; About stays in the actions list

### Changed

- MenuBarExtra uses `.window` panel chrome instead of the native menu for meters and history
- Ring/bar chrome and Settings Alerts copy follow **corridor alerts** only (quiet → neutral; under/over/exhausted tint); on-pace band removed from chart, legend, tip, meters, and Settings
- About link labeled **GitHub release notes**

## 0.14.0 — 2026-10-26

### Added

- Per-family Dynamic refresh: one schedule, independent Cursor vs Grok Bot cadence; Refresh all / Refresh Cursor / Refresh Grok Bot
- Status line `Last refresh: Cursor {HH:mm} · Grok Bot {HH:mm}` (24-hour) in menu and Settings → Account
- Menu pins for Refresh all (on by default), Refresh Cursor, and Refresh Grok Bot

### Changed

- Dynamic help copy: each quota uses the schedule from its own time to reset (no longer “soonest reset” only)

## 0.13.2 — 2026-10-25

### Fixed

- DMG install row: align **Open QuotAI** icon slot with the drag-row icons (matched padding/border; Finder overlay Y)

## 0.13.1 — 2026-10-25

### Fixed

- DMG **Open QuotAI** alias survives CI: do not delete the staged bookmark before remaking when `/Applications/QuotAI.app` is missing (empty step 2 on 0.13.0)
- DMG **Open QuotAI** alias: set Finder alias bit (`SetFile -a A`) when staging so CI builds are double-clickable (blank icon / “used by macOS” without it)

## 0.13.0 — 2026-10-25

### Added

- DMG **Open QuotAI** Finder alias (launches the app from Applications after drag-install)

### Changed

- DMG install row: drag → Applications (2/3) beside Open QuotAI (1/3)

## 0.12.3 — 2026-10-25

### Fixed

- About no longer opens the Changelog window at the same time (menu click / resurrected closed window)

### Changed

- Menu labels shortened (Settings / About / Quit) with separators between them; About actions use Changelog / Release notes

## 0.12.2 — 2026-10-25

### Fixed

- DMG step 1 card: more clearance below QuotAI / Applications icons

## 0.12.1 — 2026-10-25

### Fixed

- Simplified DMG to drag → Applications only (unsigned helper applets were Gatekeeper-blocked too); Keychain and Open Anyway guidance stay as background copy

## 0.12.0 — 2026-10-25

### Added

- Pretty DMG install window: Keychain flow (drag → open → **Always Allow**) plus optional Gatekeeper strip (**Done** → **Privacy & Security** → **Open Anyway**), with live **Open QuotAI** and **Privacy & Security** shortcuts on the disk image

## 0.11.0 — 2026-10-21

### Added

- About QuotAI window (version, short commit SHA, in-app changelog, GitHub Releases link)

## 0.10.0 — 2026-10-19

### Changed

- Enlarged the dual-line percentages and reset times beside menu-bar rings for easier reading

## 0.9.5 — 2026-10-13

### Fixed

- Ring/bar chrome: smart under/over wins color (and blinks); if smart is quiet, on-pace band sets solid blue/green/orange (e.g. Other under-corridor → blue blink even when ratio is still in the on-pace band)

### Added

- [Pace chrome](docs/pace-chrome.md) doc — decision order diagram + scenario matrix (linked from README)

## 0.9.4 — 2026-10-10

### Changed

- App icon refresh (clear-b pack 6: scale 1.33, black charcoal tile `#2B2833` → `#000000`, open eyes ratio 1.41)

## 0.9.3 — 2026-10-10

### Changed

- App icon refresh (clear-b pack: artwork scale 1.35, dark purple-black tile `#390424` → `#1B042F`, sphere look/eye tweaks)
- Brand pack history under `docs/brand/versions/` (archived zips + visual [`PROGRESSION.md`](docs/brand/versions/PROGRESSION.md))

## 0.9.2 — 2026-10-09

### Changed

- App icon refresh (clear-b sphere mascot, updated gradient pack for Finder / Dock / About / notifications)

## 0.9.1 — 2026-10-09

### Changed

- Pace alert notifications and email use compact copy (`Cursor · Grok over`, `▲ Cursor 74% / 66%`)
- App icon from QuotAI clear-b pack (grey mascot, frosted clear tile; dark primary for Finder / Dock / About; liquid-glass sources under docs/brand/clear-b)

## 0.9.0 — 2026-10-09

### Added

- App icon (Finder / Dock / About) from the QuotAI icon pack

## 0.8.0 — 2026-10-09

### Added

- Dynamic refresh: polls faster as the soonest quota reset gets closer, with a schedule edited in minutes, hours, or days (Settings → Account)

### Fixed

- Smart-over (and exhausted) paints alarm orange on every ring look, not only by-pace rings

## 0.7.1 — 2026-09-24

### Fixed

- Dropdown time to reset and the pace estimate follow the clock between refreshes, at most once a minute
- Menu-bar time to reset uses that same minute clock
- Time to reset rounds down, so the menu bar and dropdown show the same minute
- Quota and elapsed percents round half up (`15.5` → `16`, `15.49` → `15`)
- Dropdown elapsed percent uses the same two-decimal precision as quota used

## 0.7.0 — 2026-09-23

### Added

- Cursor and Grok marks inside rings, pace-tinted, with the white holes left transparent
- Other Models ring shows its icon in one-per-meter when Center is Icon
- Significant-pace blink on the quota ring that crossed the alert (same pattern as bars)
- Alternate elapsed % ↔ time to reset on every ring style, including one per meter
- Open Cursor Spending menu pin

### Changed

- Pace rings: brighter quota green, muted under-slack, orange over; both arcs go solid orange on a smart over alert
- Thicker by-pace rings, thin separators between segments, white elapsed separator
- Tighter tracking on percent labels beside the meters
- A failed refresh stays in the menu notice; the rings keep the last meters (sign-in failure still replaces the icon)

### Fixed

- One-per-meter Cursor dial no longer swaps its center icon
- Avatar tint stays on the mark

## 0.6.0 — 2026-09-22

### Added

- Ring-dial menu-bar looks: per-quota, nested Cursor (Models + Other), and pace-segment rings
- Ring center options (none / time to reset / icon) and beside-meter elapsed %
- Alternate elapsed % ↔ time to reset in one beside slot (rings)
- Under↔over conflict: center/beside icon slowly pulses between the two pace colors (synced with nested used %)

### Changed

- Menu-bar fills and ring arcs use pace colors (under blue / on green / over orange) instead of fixed brand tints
- Over-pace tint matches smart-alarm orange (exhausted stays red)
- Display settings: Beside meter / Ring center groups; elapsed and center options only for ring looks

### Fixed

- Nested Cursor dial used % and under↔over center icon share one blink phase

## 0.5.0 — 2026-09-21

### Added

- Over/under curve dials (linear → parabolic); under mirrors over across even pace; curves clamped to parallels through Full quota before / Min usage by period end

### Fixed

- Pace notify/email re-checks when corridor dials change (blink was live; banners were not)
- Alert status text only claims “sent” when delivery actually succeeded this attempt
- Menu-bar timeline inset and early-period fill stub so used vs elapsed share one scale

### Changed

- Band chart: square used×elapsed plot, Used % on the trailing edge, meter dots grey until under (blue) / over (orange)
- Corridor group titles spaced above dials

## 0.4.1 — 2026-09-21

### Fixed

- Settings opens in front from the menu bar (LSUIElement window raise)
- macOS notification banners while Settings is open (foreground `UNUserNotificationCenter` delegate)
- Alert cooldown only after notify/email delivery succeeds

### Changed

- Narrower Settings window with denser percent dials and shorter band chart
- Alerts tab: test notification control grouped under the notifications toggle

## 0.4.0 — 2026-09-21

### Added

- Smart pace-band alerts: linear over/under corridors with cooldown-gated macOS notifications and SMTP email
- Settings window (Display, Pace, Alerts, Email, Menu pins) with live band chart
- Percent dials for smart-alert threshold knobs

### Changed

- Blink and alert significance use smart bands when enabled (legacy pace ratios remain as a fallback)
- Menu dropdown slimmed to meters, actions, pinned prefs, Settings, and Quit

## 0.3.0 — 2026-09-20

### Added

- Structured menu meter rows with ice/fire/on-pace band marks
- Secondary pace notes: projected unused quota, or empties-in / idle-days when over pace

### Changed

- Menu presentation returns `meters` + `notices` instead of plain string rows
- Native `.menu` style; notes rendered as separate NSMenu items so they are not stripped
- Menu bar always uses used + days; removed Bar mode picker / pace glance mode
- Dropdown pace marks: ❄ / ✓ / ♨ with pace colors via `NSMenuItem.attributedTitle`
- Significant-pace blink half-cycle slowed to 1s (~2s full period)

## 0.2.0 — 2026-09-20

### Added

- Live Cursor Spending fetch in the macOS menu-bar app (Keychain + `state.vscdb` import + Connect `URLSession`)
- Pure Connect JSON → meter parsers in `QuotAICore` (unit-tested)
- Auth recovery menu actions: Refresh, Re-auth from Cursor, Paste token…, Open Cursor Spending
- Spending-style % display, pace bar colors, and menu-bar icon toggle
- Thin billing-period timeline under menu-bar quota bars
- Live used/elapsed pace in the menu, with optional blink on significant pace
- Remaining time shows hours when under one day (`5h` vs `1d`)

### Changed

- Menu-bar quota thickness matched for single/dual meters; Cursor stacks outlined once
- Dropped daily pace-sample freeze so menu math matches current usage
- Icon animation isolated so blink ticks do not dismiss pickers

### Fixed

- Stopped tracking Xcode build output and user state in git

## 0.1.0 — 2026-09-19

### Added

- XcodeGen Swift macOS `MenuBarExtra` scaffold + `QuotAICore` pace/presentation seams
