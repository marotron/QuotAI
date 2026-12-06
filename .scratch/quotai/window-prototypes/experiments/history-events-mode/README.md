# History Events mode experiment

Baselines:

- dropdown `baselines/dropdown/index.html` SHA-256 `b436eb11e045d4166763b0148cd55394285d0f373988e793db9ab5a0e87a8cb5`
- quotas `baselines/quotas/index.html` SHA-256 `7671cacaf47d0ba7c4eb2012992f532d451f07c825f9a136e4c6f3b3255bbd4f`

## Design question

Should Advanced stay on the live pace chart for all event kinds, or should Live keep only current-week Codex 5h windows while History gains an Events mode for the full archives — with below-chart warnings deep-linking into that mode?

## Proposed target (this experiment)

1. Header: List · Cards · Chart · **History** (History entry leaves the chart legend).
2. Live chart Events disclosure: **current-week 5h windows only** (no discrepancy/reset tabs or bands on Live).
3. History mode switcher: **History | Compare | Events**.
4. Events: full 5h archive + discrepancies + resets; selecting a row plots the matching curve and shows a caption (meter, window, times).
5. Live below-chart discrepancy / mid-window-reset notices are clickable → open History → Events with that event selected and its curve loaded.

## Status

Approved 2026-12-04. Native shipped from 0.27.0. Baselines promoted 2026-12-06:

- `baselines/dropdown/index.html` — Live Advanced = current-week 5h only (no disc/reset archives)
- `baselines/quotas/index.html` — History | Compare | Events; Discrepancies tip rows (0.27.4-rc.1)

Keep this experiment as lineage; do not treat it as the live reference.
