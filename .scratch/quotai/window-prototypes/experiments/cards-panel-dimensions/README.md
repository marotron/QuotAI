# Cards panel dimensions

Measurement study · 25 November 2026

How tall and wide is each Cards-panel element in the native app, and does the bottom inset under Quit match the left/right 5 pt?

```sh
open .scratch/quotai/window-prototypes/experiments/cards-panel-dimensions/index.html
```

Left: native screenshot (`native-rc13-cards.png`, **0.25.0-rc.13**) with toggleable overlays. Right: Swift-constant schematic plus a Swift vs screenshot table.

## Calibration

Grok’s 100% usage track is full-width inside the card:

`470 − 14×2 (cards outer) − 10×2 (card pad) = 422 pt` → measured `774 px` → scale `≈1.834 px/pt`.

## Highlights

| Element | Swift | Screenshot |
| --- | --- | --- |
| Panel width | 470 | calibrated to 470 |
| Panel height | content | ≈512 pt |
| Cards outer / card pad | 14 / 10 | ≈14 / ≈10.4 |
| Usage bar | 14 | ≈13.6 |
| Cursor / Grok / Codex cards | content | 72.5 / 54.5 / 78.5 |
| Quit row | minH 22 | ≈22 |
| Bottom pad under Quit | 5 | ≈6.2 |

Overlay toggles hide rules, cards, or the Quit/bottom pad boxes. `measurements.json` stores the raw derived numbers.
