# Other Models Rankings (HTML experiment)

Source freeze: `review/0.26.3/dropdown/?state=cards` (2026-12-06 Cards lock).

## Design question

Should the Cursor card expose Other Models value-for-money as an in-card **Rankings** toggle (scatter of CursorBench score vs cost/task), instead of a separate overlay?

## Proposed target (this experiment)

1. Cursor card header: **Rankings** control (same chrome as Codex card subtles).
2. Press → replace Cursor card body with scatter (**X = cost/task ≤ $10**, **Y = score**, best 50 under that ceiling) + detail strip.
3. Live-chart chrome (grid, inset ticks, axis titles, series-colored dots/labels).
4. Live-chart X zoom: drag-select, ×N badge → Reset, cap ×10.
5. Vendor colors/legend: Claude · Gemini · GPT · Grok · Chinese (Fable/Muse) · Other; **Other only** still filters QuotAI Other Models billing.
6. Hover/click a point → model, lab, score, cost; tokens/steps when present.
7. Fixture labeled **as of &lt;date&gt;** from `cursorbench-top50.json` / `.js`.

## Data

- Official table: [cursor.com/cursorbench](https://cursor.com/cursorbench)
- Refresh: `python3 Scripts/fetch-cursorbench.py` (cost ≤ $10 → best 50; writes experiment JSON/JS + app `QuotAI/Resources/cursorbench-top50.json`)

## Open

```sh
open .scratch/quotai/window-prototypes/experiments/other-models-rankings/index.html?state=cards
# or rankings already open:
open '.scratch/quotai/window-prototypes/experiments/other-models-rankings/index.html?state=cards&rankings=1'
```

## Status

Implemented in the app. User confirmed running app checks passed; the Models header and seeded Favourites and Rankings views were promoted to the Cards review on 2026-12-07. The HTML remains an approximation, not a full native parity verification.
