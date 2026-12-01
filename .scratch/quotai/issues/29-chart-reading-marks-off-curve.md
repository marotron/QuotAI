# ISSUE-20261201-002 — Reading discs float off the pace curve

Status: implemented in 0.25.2 (awaiting user confirmation for ISSUE-20261201-002)

## Summary

With Readings on in overview, quota target discs did not sit on the drawn
stroke. Monotone interpolation overshot between vertices, and ~5 pt spacing
could skip local peaks that the line still visited — so the curve humped above
the discs (visible on Grok around mid-period in 0.25.2-rc.1).

## Fix direction

- Always draw quota series with `.linear` (match hover / zoom).
- Overview marks come from the same downsampled line vertices.
- Spaced mark selection always retains strict local extrema.

## Verification

- Unit: extrema retained when spacing would skip them.
- Dogfood: Readings on, overview Grok/Cursor — discs sit on the stroke at peaks.
