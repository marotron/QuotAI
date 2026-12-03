# Codex 5h lockout reveal

**Date:** 30 November 2026 · updated 2 December 2026  
**Question:** When the ordinary Codex ≈5-hour quota is exhausted, can the menu-bar dial show lockout recovery as a local clockwise reveal?

## Shipped paint (0.26.1 candidate)

**G · Wait motif** replaced **F · Live rings + icon**. Native Rings lockout and Panel Preview (`make preview`, Codex → Exhausted) draw:

| Mode | Paint |
| --- | --- |
| By pace | Opaque red → green faces (`#fc8780` / `#79d08e`); big color-shaded Codex watermark; Coffee · v3 **punch-out**; stacked beside countdown |
| Monochrome | Gray face → clear punch-out; gray-shaded Codex; coffee cutout on dim; stacked beside countdown |

Motif: Coffee · v3 cup (`WaitMotifCoffeeV3` ← `icons/motif-coffee-v3.png`). Geometry: `waitR = 9.0`, `waitStroke = 0.8`, crown in `clearanceAbove = 1.6`, motif fit `1.18` × scale `1.0` / nudge X `1.0` · Y `−0.55`. Beside stack: `hh` / `:mm` (≥1h) or `mm` / `:ss` (else), 9 pt light grey (`#9aa3b5`), step 7, right-aligned. Layer stack (front→back): coffee → red/gray cover → Codex → green/clear.

HTML proto mirrors the punch with an SVG luminance mask (white keep / black silhouette). Coffee X/Y sliders remain for tuning; defaults match the locked native nudge.

## Proto notes

```sh
open .scratch/quotai/window-prototypes/experiments/codex-5h-lockout-reveal/index.html
```

Earlier modes A–F remain in the HTML for lineage. Assets under `icons/` (see `icons/README.md`).
