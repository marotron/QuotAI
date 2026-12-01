# Codex 5h lockout reveal

**Date:** 30 November 2026 · updated 1 December 2026  
**Question:** When the ordinary Codex ≈5-hour quota is exhausted, can the menu-bar dial show lockout recovery as a local clockwise reveal — and still communicate **weekly quota used** + **weekly elapsed** (which keeps advancing while locked)?

## Understanding (for review)

| Fact | Meaning |
| --- | --- |
| Exhausted | Used % ≥ 100 while a future `resetsAt` still exists → blocked until that reset |
| Arc span | Full circle = **remaining time when exhaustion was observed** |
| Progress | Local wall clock only |
| F · Live rings + icon | **Current idea** — outer elapsed stays normal; pie reveals **white** weekly used fill + **dark** Codex mark; center countdown in **critical red** |
| A–E | Earlier pie-over-dial experiments (dim exhausted base, etc.) |
| Weekly used | Frozen while 5h-locked (proto: 37%) |
| Weekly elapsed | Advances with lockout time; proto can exaggerate motion for visibility |
| Timeout timer | Optional compact countdown on top |
| Blocked | Static pale last-read (hatch parked) |

```sh
open .scratch/quotai/window-prototypes/experiments/codex-5h-lockout-reveal/index.html
```

Native shipping Rings menu bar and Panel Preview (`make preview`, Codex → Exhausted) use **F · Live rings + icon** (white pie + dark mark; red countdown).
