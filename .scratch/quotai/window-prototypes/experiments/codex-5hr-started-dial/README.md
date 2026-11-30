# Codex weekly dial + 5hr overlays

Draft experiment · 27 November 2026 · corrected reading 27 November 2026 · split lobes 28 November 2026

When the ordinary Codex ≈5-hour window has **started**, how should one status-item dial show both the weekly and short windows?

```sh
open .scratch/quotai/window-prototypes/experiments/codex-5hr-started-dial/index.html
```

## Side crescents (sheet reading)

- **A · Current QuotAI** — separate weekly dial only (no side crescents); 5hr is its own dial when shown.
- **B · Left · used grows** — production `RingIcon` pt; left outer = 5hr elapsed (5×1hr); left inner = 5hr used growing CW; adjustable span (default 75°).
- **C · Menu-bar · left** — B at 22 pt status-item scale.
- **D · Right · battery remaining** — crescents on the right; elapsed still CW; used shown as remaining (starts full, level drops as usage rises).

## Split ring · 5/12 top + 7/12 bottom

One shared ring with a nominal **5/12 top arc for 5-hour quota** and **7/12 bottom arc for weekly quota**. The seams sit 75° and 285° clockwise from 12 o’clock. The arc ends have straight, parallel faces with a total 1 pt gap at each seam in the 22 pt dial geometry. Each band gives up half the gap on either side of a seam, so the quota and elapsed bars meet the same notch edges.

- **E · Split 5/12 · hand + left** — top lobe: cyan bar = 5hr quota **left**; white **hand** = elapsed. Bottom lobe: weekly orange used + a continuous elapsed bar with recessed day divisions.
- **F · Split · twin weekly style** — each lobe has a continuous outer elapsed bar and an inner usage bar. Six grooves divide the week into seven days, and four grooves divide the short window into five hours.

Dropped: thicker-bar and tick-only variants (were too noisy at dial size).

Floating bar or ← / → switches variants. Sliders adjust weekly and 5hr seeds. Idle vs started hides/shows the 5hr chrome. URL keeps the seed.

Blue × handles in the reference PNG are design-tool selection chrome on the outer 5hr arc; the arcs themselves are the proposed product chrome.

Reference: `ref/openai-codex-dial.png`, `ref/sheet-dial.png`. No app source edited. Scratch-only; no version bump.
