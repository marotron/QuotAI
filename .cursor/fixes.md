# QuotAI fixes log

## Live panel warnings only for live quota windows

- Issue ID: ISSUE-20261204-001
- Status: open (awaiting user confirmation)
- Symptom: Mid-window reset notice (and potentially discrepancy) stayed under Live pace after the quota window rolled; e.g. Dec 1 Grok cliff while Cards showed a newer Grok week.
- Cause: Notice selection used latest event for any plotted meter / global last discrepancy, while stores retain prior full-resolution periods.
- Fix:
  - `LiveQuotaPanelNotices.latestDiscrepancy` → timestamp inside live Cursor period.
  - `LiveQuotaPanelNotices.latestMidWindowReset` → meter + periodStart match live windows (same jitter as detector).
  - Panel notice stack consumes those helpers only.
- Prevention: Do not surface retained prior-period archives as Live notices; History → Events remains the archive.

## Quota history polish (icons, solid curves, compacted, notices)

- Issue ID: ISSUE-20261202-001
- Status: open (awaiting user confirmation)
- Symptom: History picker icons looked filled/wrong; previous windows drew dashed; compact rows said 100×100; discrepancy notices appeared under History.
- Cause: Full-asset template images filled cutout holes; defaultPattern encoded previous/compact as dashed/dotted; label hard-coded grid size; noticeStack stayed visible when showsHistory.
- Fix:
  - `BarIcon.templateAvatar` body cutouts at 12 pt for `QuotaName`.
  - `defaultPattern` always solid.
  - Compact rows: “Archived · compacted”.
  - Hide `noticeStack` while History is open.
- Prevention: Prefer body cutouts for template menu icons; do not surface panel notices inside History.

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
