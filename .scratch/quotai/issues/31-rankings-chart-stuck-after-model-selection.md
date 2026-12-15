# ISSUE — Rankings chart tap + drag-zoom die after a model is selected

Status: open
Handoff: written for external evaluation. No fix attempted yet; no code changed for this report.

## TL;DR for the evaluating model

In the Rankings scatter (`QuotAI/CursorBenchRankingsView.swift`, shipped in 0.29.4 build 534), the first click on a dot works, but once a model card is showing (`focusedID != nil`):

- clicking a **different** dot does not switch the card,
- **drag-to-zoom** does not work,
- hover tooltips, the ⓘ button, and the card's favourite star still work.

Clicking ⓘ clears the selection back to the hint strip, after which exactly one dot click works — then it is stuck again. The tap handler's own guards do not explain this (it only excludes a 32×32 corner zone), and a state-logic bug cannot explain dead drags, so the prime suspect is SwiftUI gesture recognizers on a view inside the chart overlay dying across overlay rebuilds — the same rebuild churn the authors already worked around for hover by moving it to an AppKit tracker. Start with experiment E1 (log whether the handlers fire at all in the stuck state); it cleanly splits the hypothesis space.

## Version / build

- Shipped 0.29.4 (build 534, candidate 0), branch `feature/cursor-deal-button`, release commit `c7ca2c2`.
- Surface: Cursor card → **Models:** Rankings scatter (CursorBench score × cost), detail strip under the chart.

## Reproduction (as reported by the user)

1. Open Rankings. The hint strip is visible under the chart (“Click a model for details · hover for tip · drag to zoom X”, with **Dismiss**).
2. Click a dot for model A → the model detail card for A appears under the chart. ✓ works.
3. Click the dot for a different model B → card still shows A. ✗
4. Drag across the plot to zoom → nothing happens. ✗
5. Hover dots → tooltips still appear. ✓ · Click the ⓘ button (bottom-right of the plot, shown on chart hover while a card is showing) → selection clears, hint strip returns. ✓ · Click a dot → that model's card shows. ✓ once — then steps 3–4 are stuck again.
6. Variant via Dismiss: ⓘ to bring the hint back → **Dismiss** hides the strip → click a dot → card shows → stuck again. The favourite star on the card works throughout.

So the only escape from the stuck state is ⓘ (or selecting nothing via legend/Other-only toggles, which reset `focusedID`).

## Expected vs actual

- Expected: click B switches the card to B; click empty plot clears the card; click A again toggles A off; drag zooms at any time (except starting over the zoom badge / ⓘ approach zones).
- Actual: while `focusedID != nil`, plot tap and brush-drag are inert. Hover tooltips, ⓘ click, and card buttons work.

## State matrix

State = (`showsDetailHint`, `focusedID`). Observed (✓ works / ✗ dead) vs untested (?):

| State | Tap dot (select/switch) | Tap empty plot (clear) | Drag-zoom | Hover tooltip | ⓘ button |
|---|---|---|---|---|---|
| hint shown, no focus | ✓ select | n/a (nothing to clear) | ? | ✓ | hidden (by design) |
| hint dismissed, no focus | ✓ select (after ⓘ round-trip + Dismiss) | n/a | ? | ✓ | ✓ refills hint |
| model focused (hint shown or dismissed underneath) | ✗ switch to another model | ? (presumed ✗, same handler) | ✗ | ✓ | ✓ clears + shows hint |

The transition that breaks input is the tap that **sets** `focusedID`: that same tap is processed fine, and everything gesture-based is dead afterwards until `focusedID` returns to `nil` via ⓘ (or a legend/filter toggle).

## Code map (all in `QuotAI/CursorBenchRankingsView.swift` unless noted)

- Tap: clear `Rectangle` in `chartOverlay` with two `simultaneousGesture`s — brush drag, then `SpatialTapGesture` (lines 598–644).
  - Double-click-zoom-reset guard: lines 618–628 (`elapsed < 0.35 && tapDistance < 24` → `resetZoom()`, return without selecting).
  - Zoom-badge zone guard: line 628. Hint-zone guard: lines 629–631 — `(!showsDetailHint || focusedID != nil) && detailHintZoneContains(...)`, a 32×32 rect at the plot's bottom-right (lines 974–977). This only blocks that corner.
  - Selection: `focusedID = (focusedID == nearest) ? nil : nearest` (line 638); empty plot sets `focusedID = nil` (line 641). `nearestModelID` uses a 14 pt radius (lines 780–800).
- Brush drag: `brushDragGesture` (lines 838–866) — `DragGesture(minimumDistance: 4)`, guards `plotRect.contains(startLocation)` (line 841), applies `xDomain` on end (lines 860–865). Brush preview rendering (lines 802–836) is `allowsHitTesting(false)`.
- Hover: **AppKit**, not SwiftUI — `RankingsHoverTracker`/`RankingsHoverView` (lines 15–67: `NSTrackingArea`, `hitTest` returns `nil` at line 54), inserted at the bottom of the overlay with `allowsHitTesting(false)` (lines 573–582). The comment there is load-bearing: “state changes from moves below rebuild this overlay but cannot kill tracking” — i.e. hover used to die exactly this way and was moved off SwiftUI gestures. Routing: `updateChartHover` (lines 736–771), `clearChartHover` (lines 772–778).
- ⓘ button: lines 659–696 — inside the same overlay ZStack, shown when `brush == nil && isChartHovered && (!showsDetailHint || focusedID != nil)`; click sets `focusedID = nil`, `showsDetailHint = true`.
- Card/hint swap: `detailStrip` shows the model card iff a model resolves from `focusedID` (`detailModel(from:plotted:)`, lines 442–446), else the hint strip iff `showsDetailHint`.
- Other `focusedID` writers: legend cycle (`cycleFamily`), Other-only toggle, Favourites-list expand (sets `focusedID` on row expand, ~lines 1238–1244).
- History: this overlay already had one tap-swallowing bug, fixed in the 0.29.4 cycle (CHANGELOG “Fixed”: a stuck button-hover flag swallowed taps; taps made location-based via `SpatialTapGesture`). The current bug is in the same neighbourhood and smells like a sibling of that failure.

## Hypotheses (ranked by fit to “tap + drag dead, hover + buttons alive”)

- **H1 — Gesture recognizers die across overlay rebuilds (strongest fit).** Tap and drag are SwiftUI `simultaneousGesture`s on a view inside `chartOverlay`'s `GeometryReader` ZStack, which the authors document as being rebuilt by hover state churn (lines 573–575). Flipping `focusedID` additionally inserts the ⓘ button, suppresses/changes the tooltip, and swaps the strip below the chart. The tap that sets `focusedID` is processed before that rebuild; recognizers attached by the *focused* renders apparently never fire again. Buttons in the same overlay (ⓘ) and AppKit hover survive — consistent with recognizer-hosting differences. Fits every observation, including “works once after ⓘ resets to unfocused”.
- **H2 — A focused-only overlay subview intercepts hits.** Candidates present only when focused: ⓘ button (22×22 at bottom-right, lines 663–696), hover tooltip (`allowsHitTesting(false)`, lines 646–653), zoom badge. Fit is weak: interception would be local to those frames, but taps/drags fail across the whole plot. Cheap to ablate (E3).
- **H3 — Double-tap guard swallows the switching tap (lines 618–628).** Cannot explain dead drags, and the reported clicks are on different dots, seconds apart. Rule out quickly via E1 logging / slow distant clicks.
- **H4 — Stale captured geometry.** The overlay closure captures `plotRect`/`proxy`/`plotted` per render; tap (line 613) and drag (line 841) both guard on `plotRect.contains(...)`. If the captured rect were stale after the focused relayout, both would no-op — but hover uses the same captured `plotRect` (line 745) and tooltips still land correctly, so the rect is probably fine. Log it in E1 to confirm.
- **H5 — State logic / toggle mis-resolution (line 638).** E.g. handlers fire but `nearest` resolves to the already-focused model, or the write is lost. Cannot explain dead drags; E1 distinguishes “handler never fires” (H1/H2) from “fires, wrong/no state change” (H3/H4/H5).

## Discriminating experiments (in order)

- **E1 — Instrument first.** Temporary logging at tap `onEnded` entry (location, `elapsed`, `tapDistance`, which guard exits, `nearest`, `focusedID` before/after) and at drag `onChanged` first fire. Reproduce the stuck state, then click model B slowly. Handler silent → H1/H2. Handler fires → read the log path for H3/H4/H5.
- **E2 — Complete the matrix.** Drag-zoom from the never-focused state; empty-plot click while focused; click the *same* focused model (deselect toggle); click B twice fast vs slow; select a model by expanding it in the Favourites list, then chart-tap (does the stuck state also follow that entry point?).
- **E3 — Ablations (temporary local changes, one at a time).** Force-hide ⓘ while focused; delete the double-tap guard; remove the hover tooltip; freeze `hoverID` updates while focused (kills hover-driven rebuilds — directly tests H1).
- **E4 — If recognizers are not firing (H1), candidate fix shapes to evaluate:** (a) move tap/drag mouse handling into `RankingsHoverView` (AppKit `mouseDown`/`mouseDragged`/`mouseUp` alongside the tracking area; today its `hitTest` returns `nil`, so this needs deliberate hit routing that does not steal the badge/ⓘ buttons above it); (b) attach the SwiftUI gestures to a view with stable identity outside the rebuilding overlay content; (c) replace the tap+drag simultaneous pair with a single `DragGesture` distinguishing tap vs drag by travel — note `SpatialTapGesture.Value` has no `startLocation` on the macOS 14 target (see comment at lines 602–609).

## Behaviour any fix must preserve

- Double-click empty plot resets zoom; ending a brush drag never counts as a plot tap.
- Taps starting over the zoom badge or in the ⓘ approach zone do not select/clear.
- Same-model tap toggles off; empty-plot tap clears; ⓘ semantics unchanged (clear + show hint; reopen dismissed hint).
- Hover tooltips and the AppKit-tracker rationale (lines 573–575) keep working; tooltip suppressed for the focused model.

## Acceptance

- [ ] Repro steps 1–6 above all behave: switching A → B by click, drag-zoom while focused, ⓘ recovery, Dismiss flow.
- [x] Double-click still resets zoom; drag from the hint state still zooms; badge/ⓘ zone taps still inert (native panel preview).
- [x] Rapid dot-to-dot switching works (native panel preview with adjacent dots).
- [x] `make test` passes; no change to persisted legend modes or chart math.

## Comments

### 2026-12-15 — Candidate 0.29.5-rc.1

- E1 logged tap entry, timing, model resolution, and drag entry. The seeded panel preview responded to control clicks, but no plot tap or drag log was captured even before selection. This did not reproduce the reported first-click transition, so E1 did not isolate H1 from H2 or prove the production root cause. The instrumentation was removed.
- Candidate uses the existing AppKit tracking surface for the whole press sequence, with the badge and ⓘ zones reserved for the SwiftUI controls. Double-click reset requires two empty plot clicks. The press tracks travel so a completed brush cannot select a model.
- Seeded native panel preview confirmed selecting A → B, drag zoom while B remained selected, inert protected corners, and double-click reset. Additional preview checks covered nearby dot switching, same-dot deselection, hint-state brush zoom, and selection after Dismiss. Full menu-bar panel verification, including physical hover and ⓘ restoration, remains open. The candidate launch through desktop automation timed out.
