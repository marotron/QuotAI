# Billing views and monthly/daily math

Type: task
Status: done
Blocked by: 03
Branch: feat/codex-quota-utilization-cursor
Spec: [../spec.md](../spec.md) §4, §5, §7 step 4, §8 Monthly/Billing/Calendar/Arithmetic

## Goal

Implement Codex week strip and monthly billing visualizations plus pace/daily calculations from the observation model.

## Scope

- Title toggles: **5-hour in weekly** (default on, persisted) and **Monthly billing cycle** (default collapsed)
- Week strip inside Weekly group: 14 pt gray vertical bars (height = % used), centered **5-hour in weekly** title
- Monthly: continuous / Segments / Calendar (~30 px day overlays), info disclosure, pace footer
- QuotAICore math for §5 formulas; unit tests for worked examples and B4 missing-timing case
- Subtle toggle chrome matching header layout controls
- Gate numeric monthly results until billing dates + dated weekly evidence exist

## Acceptance

See spec §8 Monthly controls, Billing plot and weekly strip, Calendar, Monthly/daily arithmetic.

## Comments

- Shipped: title toggles, week-strip heat marks from observations + live short window, `CodexBillingUtilization` math + tests, monthly section with **Billing cycle dates unavailable** gate and info disclosure.
- Shipped (rc.7): real continuous / segmented / calendar plots from observations + live windows, pace footer, legend in monthly info. Prior weeks appear as observation history accumulates.
- Slimmed (rc.8): one `BillingWindowMarks` layer + single upsert in `CodexBillingPlotModel`; calendar reuses the same marks.
