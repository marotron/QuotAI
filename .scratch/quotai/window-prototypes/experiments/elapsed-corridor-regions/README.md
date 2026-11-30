# Elapsed corridor regions

**Question:** When on, should the Cards elapsed bar paint under / quiet / over regions from a vertical 1D slice of the family’s alert corridor at the current elapsed (along used %)? And should under/over usage bars wash the unused track (with optional tinted track text)?

## Proposal

- Settings → Display toggle: **Color elapsed by corridor** (off by default).
- Off → existing gray segmented elapsed track; neutral usage track.
- On → sample `PaceAlertBands` at the window’s current elapsed along used % (bar left = 0% used / under-burn, right = 100% used / over-burn). Soft blends inside segments. Elapsed fill = saturated; future = washed (~22%).
- **Usage wash (trying):** under / quiet / over / exhausted → washed unused track (~32% hue into panel). Same solid + lighter pattern as the legend.
- **Usage text tint (trying):** darker status mix toward black on track-side labels (fill stays white).
- Border trial rejected.
- Legend shows paired solid (used) + wash (future) swatches for every status, including quiet.
- Experiment chrome: Settings → Alerts **PercentDials** + **PaceAlertBandChart** preview so corridor changes are visible while customising; Cards Off/On panels sample the same thresholds.

## Status

Elapsed corridor map shipped in **0.25.0-rc.17**. **Corridor border lines** + **Wash unused usage track** (Apple deep quiet, dark grey track text, per-status wash) shipped in **0.25.0-rc.18**.

**Locked follow-up (0.25.0-rc.37):** border ticks on usage bars only (±2 pt peek both sides) — not on elapsed or the 5-hour strip. Usage **Current elapsed** mark is dashed like Ideal pace; elapsed corridor fills stay independent of border lines.

## Corridor model trial (ideal-centered)

Compare three corridor definitions on the same Cards slice:

| Model | URL | Idea |
| --- | --- | --- |
| Today (endpoints) | `?model=endpoints` | Current Settings dials / asymmetric around ideal |
| Residual (±slack) | `?model=residual` (default in this trial) | `used = elapsed ± slack` — ideal as centerline; **Angle** tilts early→late slack; **Curve** bends linear→parabolic |
| Burn rate (1±a) | `?model=burn` | `used = elapsed · (1 ± a)` — same Angle / Curve dials on the factor |

Angle 0 + curve 0 → flat residual (symmetric tick distance when over/under slack match). Residual frame chart (Y = used − elapsed) appears for residual/burn. Slice readout shows left/right gaps vs ideal. Fixture **Codex-like** = 32% used / 44% elapsed (`?fixture=codex&enabled=1`).
