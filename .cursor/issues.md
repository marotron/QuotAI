# QuotAI issues

## ISSUE-20261201-002

- status: open
- title: Pace chart reading discs float off the quota curve
- reported: 2026-12-01
- related_to: [ISSUE-20261201-001]
- summary: >
  Overview Readings discs did not sit on the drawn Grok/Cursor stroke. Monotone
  interpolation overshot between vertices, and spacing could skip peaks the line
  still visited, so the curve humped above the discs.
- fix_summary: >
  Quota LineMarks always use linear interpolation; overview marks share downsampled
  line vertices; spaced selection keeps local extrema. Candidate 0.25.2-rc.2.
- resolved_confirmation: >

## ISSUE-20261201-001

- status: fixed
- title: Chart zoom brush beach-balls on dense reading marks
- reported: 2026-12-01
- related_to: []
- summary: >
  Drag-to-zoom (and the zoomed Readings layer) hung the menu panel with the macOS
  spinning wait cursor. Live Cursor history put ~800 samples in a ×3 window; each
  became four custom `PointMark`s, and brush `@State` rebuilt Charts on every move.
- fix_summary: >
  Zoomed reading marks keep ~5pt plot spacing from the full series; each disc is one
  composite `PointMark`; brush previews skip sub-pixel domain updates. Specs/changelog
  updated; candidate opened as 0.25.2-rc.1.
- resolved_confirmation: >
  2026-12-01 user: "fixed ISSUE-20261201-001 … I believe" after dogfooding the
  0.25.2-rc.1 candidate (brush no longer beach-balls; spaced discs).
