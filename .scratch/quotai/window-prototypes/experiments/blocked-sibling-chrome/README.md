# Blocked sibling quota chrome

**Date:** 5 December 2026  
**Question:** When one Codex window is exhausted (e.g. ≈5h at 100%), how should the still-available sibling (Weekly) read as temporarily unusable — without looking like a stale/unknown reading?

## Chosen · G2e (shipping candidate)

Weekly: grey used + yellow leftover; black hazard rails + scrolling **`WEEKLY BLOCKED — WAITS ON 5-HOUR RESET`** span the **full** bar (used-side rails on grey; leftover rails on yellow; no `% used` / lock / wash / caption). 5h: org exhausted red usage; remaining elapsed = solid tape yellow (`#ffcc33`); trailing ink-on-yellow chip `Resets in 2h 11m at 20:58` (soft “Resets in” / “at”, bold times). Grey marching stripes stay reserved for stale / awaiting refresh. List mode keeps wash + accessibility hint.

**Layout:** 5-hour + Weekly live in **one Codex card**, separated by a horizontal rule (same as native Cards). Candidate previews use **470pt** width (dropdown Cards). Usage / tape height **14pt**.

**G2 family (explore lineage):** **G2** tapes leftover only; **G2e** spans chrome over used. **G2tg** = G2t + quiet grey remain. Weekly marquee scrolls edge-to-edge (no side gutters). Weekly elapsed stays original greys. Chip variants: full chip vs time-only marks; ink-on-yellow vs yellow-on-ink. (Variant G still explores full 5h tape. **B+C** = prior lock + caption.)

## Seeded scene

- Codex ≈5h · 100% used · ~2h until reset (exhausted; red remaining-time hatch on the elapsed bar)
- Codex Weekly · 64% used · corridor **over** (orange) · blocked by the 5h lock

## Variants (lineage)

| ID | Weekly usage bar |
| --- | --- |
| **G2e · Chosen** | Full-bar rails+text over grey used + yellow leftover (no % used); yellow 5h remain; ink-on-yellow chip |
| **G2 / G2t / G2tg / G2s / G2p** | Weekly leftover tape at 14pt; 5h clock remain = tape yellow (G2tg = grey); chip / mark variants |
| **B+C · Prior** | Color + single frontier lock + wash + caption |
| **E / E2 / E3 · Explore** | Multiplied lock watermark (grid / dense / diagonal march) + caption |
| **F / F2 / F3 · Explore** | Chicken-wire wrap (hex / diamond / used-fill only) + caption |
| **G** | Tape on 5h only |
| **0 · Prior** | Forced grey + moving stripes (superseded) |
| **A** | Color + soft hatch |
| **B** | Color + caption (half of chosen) |
| **C** | Color + lock (half of chosen) |
| **D** | Dim only |

## Open

HTML matrix:

```sh
open .scratch/quotai/window-prototypes/experiments/blocked-sibling-chrome/index.html
```

SwiftUI throwaway (Panel Preview only — not shipping chrome):

```sh
make preview
```

Then click **Blocked tape…** in the controls bar (or open window id `blocked-sibling-chrome-proto`). Source: `QuotAIPanelPreview/BlockedSiblingChromePrototype.swift` (G2 family + G2tg + B+C at 470pt).
