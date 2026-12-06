# History Events · window regions + grouped 5h list

Lineage:

- Prior experiment `experiments/history-events-mode/index.html` SHA-256 `0bf063577b6372fb149034f855983b988efcd3cd9110777f6be7e7a1b1f6e1ce`
- Dropdown baseline `baselines/dropdown/index.html` SHA-256 `b436eb11e045d4166763b0148cd55394285d0f373988e793db9ab5a0e87a8cb5`

## Design question

In History → Events (5-hour tab):

1. Should the chart paint **all** Codex 5h regions that fall inside the browsed weekly curve (soft bands, like Live), with the selected row as a stronger highlight — instead of only the one selected band?
2. How should the full 5h archive list be **grouped by weekly chart window** so related regions stay together?

## Decision

Approved 2026-12-04: **B · Collapsible weeks** + Live region styling (`#14b8a6`, soft 0.12 / selected 0.34).

Native: `0.27.0-rc.2` on `feature/history-events-mode`.

## Follow-up (dogfood)

`0.27.0-rc.3`: Events tab overview + Discrepancies clusters (no new HTML unless dogfood asks).

- Tab click clears row selection, resolves the browsed curve, soft-plots all tab events in that window (“N events in this window”).
- Discrepancies: Cursor avatar; switch to Cursor Models when needed; purple soft clusters for the browsed meter; list = chart window → cluster → events; cluster header selects the full span.
- Resets: amber soft bands for resets on the browsed window; keep compatible Cursor/Other/Codex browse when possible.

## Baseline promote

2026-12-06: soft band + Events chrome seeded into `baselines/quotas/index.html` (SHA-256 `94f5352a…`). Hover tip discrepancy rows added there for 0.27.4-rc.1.

## Variants (for reference)

| Control | Meaning |
| --- | --- |
| Current | Single highlight band only; flat chronological list |
| A · Section headers | Soft bands; always-open week headers |
| **B · Collapsible weeks** | Soft bands; DisclosureGroup-style week headers (**chosen**) |
| C · Week focus row | Soft bands; week header also loads the weekly curve without a child |
