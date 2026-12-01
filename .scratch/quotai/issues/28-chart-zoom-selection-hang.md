# Chart zoom selection hang

Status: resolved
Type: task
Tracker: ISSUE-20261201-001

## Problem

Brush-select zoom on the pace chart triggered the macOS spinning wait cursor. Zoomed Readings also smeared into overlapping discs. Reproduced on dense live Cursor history (~800 samples in a ×3 elapsed window) at 0.25.1 / prior RC panel builds.

## Cause

Zoomed charts marked every in-domain saved reading with four custom-symbol `PointMark`s, and brush `@State` rebuilt Swift Charts on every drag update.

## Fix (0.25.2-rc.1)

- Reading marks keep ~5pt plot spacing while zoomed; candidates still come from the full series so plateau points the line thins remain eligible.
- One composite `PointMark` per disc.
- Brush preview skips sub-pixel domain chatter (< 0.05% elapsed).

## Verification

- Unit: `testDenseZoomWindowDoesNotMarkEverySampleAtPlotSpacing`, `testReadingMarkSpacingMatchesFivePlotPoints`
- Do → Expect: open panel → Readings on → drag a zoom across early elapsed → smooth green brush, no beach ball → release → spaced discs, hover still snaps to saved readings

## Comments

- 2026-12-01: User re-reported on `0.25.1-rc.31` with screenshots — dense overlapping reading discs while zoomed (×3.2) and a green brush (×3.8) with a greying panel / beach ball. Matches this ticket; fix lives on `fix/chart-zoom-selection-hang` as `0.25.2-rc.1` (uncommitted until authorized).
- 2026-12-01: User confirmed fixed (`fixed ISSUE-20261201-001 … I believe`) after dogfooding the candidate.

## Answer

Confirmed fixed in `0.25.2-rc.1`: spaced zoomed reading marks (one composite `PointMark` each) plus brush preview debounce. No beach ball on dense Cursor history brush-select.
