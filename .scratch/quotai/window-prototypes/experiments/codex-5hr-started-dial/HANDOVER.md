# Handover · Split-ring join gaps (5hr / weekly)

**Date:** 28 November 2026\
**Proto:** `.scratch/quotai/window-prototypes/experiments/codex-5hr-started-dial/`\
**Open:** `index.html?variant=F` (or E)

Pass this to the next model. Do **not** re-derive intent from the last ugly screenshots alone — those were failed attempts.

---

## What the user wants

One **shared ring**, angularly split:

| Region | Share of 360° | Meaning |
| --- | --- | --- |
| **Top** (centered on 12 o'clock) | **5/12** | Codex **5-hour** window |
| **Bottom** | **7/12** | Codex **weekly** window |

Bottom must read as ~**7/12 of the full ring**, with join air **subtracted from the seams** (not a 50/50 split that merely has two gaps).

### Join gaps (the open problem)

Between the 5hr lobe and the weekly lobe there are **two joins** (roughly upper-right and upper-left of horizontal).

User ask (verbatim intent):

> make the gaps … more like **squares** than **arks** [arcs]

Meaning:

- The empty break at each join should look like a **short, blocky notch** — the same *visual family* as the small gaps between **day/hour segments** on the outer elapsed ring (butt-to-butt, chord on the order of stroke thickness → reads square / rectangular).
- It should **not** look like a long **curved missing arc** of ring (a wedge of empty purple that follows the circle for a noticeable stretch).
- It should **not** look like a **painted/masked rectangle** sitting on the dial.

So: **square-ish notch in the ring ink**, not “arc-shaped hole,” not “UI chrome bar.”

### Variants to keep (locked)

- **E** — Top: cyan = 5hr quota **left** + white **time hand** for elapsed. Bottom: weekly nested (orange used + 7 day segments).
- **F** — **Twin weekly style**: top also uses nested reading (5 hour segments outer + cyan used inner), **no hand**.

### Explicitly rejected

| Attempt | Result | Do not retry |
| --- | --- | --- |
| Thicker 5hr bar (×2) / tick-only joins | “ugly” | yes |
| Axis-aligned / rotated **SVG mask rects** or purple **punch bars** at the seams | “pathetic” — looks like purple rectangles glued on the dial | **yes — hard ban** |
| Huge join air that makes top≈bottom | fails 5/12·7/12 read | yes |

---

## Geometry contract (locked math)

- Nominal seams at ±(5/12)/2 from 12 o'clock → right seam ≈ 75° CW from 12, left ≈ 285°.
- `LOBE_GAP` / join air is **total** clear space at each seam, split half onto each lobe end (do **not** apply the full gap as inset on *both* ends again — that doubles the air and shrinks the week lobe toward half).
- After gap:\
  - week ink ≈ `7/12 × 360° − gap`\
  - short ink ≈ `5/12 × 360° − gap`

Source of truth in proto today: `splitLobes(gapPct)` + `joinGapPct(usedR, usedStroke)` in `index.html`.

---

## Current state (after revert)

- Mask / punch bars **removed**.
- Joins are plain **angular insets** with `stroke-linecap="butt"`; gap chord sized ≈ `usedStroke` at `usedR`.
- User verdict: **“wrong but at least not as ugly as the last time.”**

So the *direction* (no overlay bars; shortish air) is closer, but the join still does **not** match the desired “square notch like segment gaps” reading. Fix the join treatment — do not go back to masks.

---

## What “done” looks like

1. At hero scale and at ~22 pt menu-bar scale, left/right joins read as **tight square/rect notches** in the ring stack (outer segments + inner used), similar in spirit to day-segment gaps.
2. Top still clearly **smaller** than bottom (**5/12 vs 7/12**), not a horizontal half-split.
3. No foreign rectangles, masks, or stage-colored bars visible on the purple stage.
4. Variants **E** and **F** both use the same join language.

---

## Suggested next approach (for the next model — not prescribed as the only way)

Prefer **ink geometry** over compositing tricks:

- Keep angular lobe split + butt caps.
- Tune join gap so the empty chord ≈ dominant stroke height (square aspect in the thick bar) **and** stays visually tight at hero scale.
- Optionally draw join end-caps / first-last segment ends so the notch matches day-segment gap sizing (`segmentGapMax` / `segmentGapRatio` language already in the proto).
- If a punch is ever needed again: it must be **invisible** (true mask-to-transparency matching the stage, or clip paths that don’t read as bars). Last attempt failed this test — treat overlays as last resort and verify in a screenshot before claiming success.

---

## Files

- Proto: `index.html`, `README.md`
- This note: `HANDOVER.md`
- App source: **not** edited; scratch-only experiment.
