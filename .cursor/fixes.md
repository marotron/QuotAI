# QuotAI fixes log

## Reading discs off the pace curve

- Issue ID: ISSUE-20261201-002
- Status: open (awaiting user confirmation)
- Symptom: Overview Readings discs float above/beside the quota stroke; mid-period humps peak higher than nearby discs.
- Cause: Overview `LineMark` used `.monotone` (overshoot between vertices) while spaced marks could omit local extrema the line still visited.
- Fix:
  - Always `.linear` for quota series (match hover).
  - Overview marks from the same downsampled line vertices.
  - Spaced mark selection keeps strict local peaks/valleys.
- Prevention: Do not restore overview `.monotone` for quota series while Readings discs mark a vertex subset; keep extrema when spacing marks.

## Chart zoom brush hang (dense reading marks)

- Issue ID: ISSUE-20261201-001
- Status: fixed (user-confirmed 2026-12-01)
- Symptom: Dragging a zoom selection (or viewing a zoomed dense window with Readings on) shows the macOS spinning wait cursor; reading discs smear into overlapping bands.
- Cause: Zoom marked every in-domain saved sample with four custom-symbol `PointMark`s. A ×3 window on live Cursor history held ~800 samples → thousands of Charts marks, rebuilt on each brush `@State` update.
- Fix:
  - Keep ~5pt reading-mark spacing while zoomed, still sourcing candidates from the full series.
  - Collapse each target disc to one composite `PointMark`.
  - Skip brush preview updates when elapsed endpoints move by less than 0.05%.
- Prevention: Do not remove zoom reading-mark spacing or multiply PointMarks per disc without a density budget / Equatable chart isolation.
