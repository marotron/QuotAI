# Codex 5h exhausted — wait / cooldown icon variants

Concept: stopwatch (time until reset) + **revealing pie cutout** in the ring, with a break motif nestled in the gap.

Inspired by coffee-break stopwatch glyph language and yoga / cool-down icon refs ([Adobe yoga](https://stock.adobe.com/search?k=yoga+icon), [Flaticon yoga](https://www.flaticon.com/free-icon/yoga_9289728), [mindful cool-down set](https://stock.adobe.com/ar/images/mindful-cool-down-icons-outline-icon-set-of-mindful-cool-down-at-home-meditation-pose-deep-breathing-neck-massage-foam/1547505631)).

## Coffee break

| File | Notes |
| --- | --- |
| `wait-coffee-break-v1.jpg` | Closest to the reference: cup in lower-right pie gap |
| `wait-coffee-break-v2.jpg` | Takeaway cup + straw in ring gap |
| `wait-coffee-break-v3.jpg` | Alternate cup nesting |
| `wait-coffee-break-dual.jpg` | Light + dark pair |
| `wait-coffee-pie-fill-v1.jpg` | Face pie wedge + cup in reveal |

## Zen / yoga

| File | Notes |
| --- | --- |
| `wait-zen-yoga-v1.jpg` | Lotus in lower-right pie gap |
| `wait-zen-yoga-v2.jpg` | Lotus with arms raised; V pie notch in ring |
| `wait-zen-yoga-v3.jpg` | Lotus + zen halo / breath arcs |
| `wait-zen-yoga-dual.jpg` | Light + dark pair |
| `wait-zen-pie-fill-v1.jpg` | Face pie wedge + lotus in reveal |

## Waiting / cooling down

| File | Notes |
| --- | --- |
| `wait-cooldown-v1.jpg` | Forward stretch cool-down + breath lines |
| `wait-cooldown-v2.jpg` | Seated wait + ellipsis + pie sector |
| `wait-cooldown-v3.jpg` | Rest + breeze / cool motif |
| `wait-cooldown-dual.jpg` | Light + dark pair |
| `wait-cooldown-pie-fill-v1.jpg` | Face pie wedge + wait/hourglass reveal |

## Timer composites · big motif (wired in proto as G)

Face: **no hands / no ticks**. Inner used ring only (full circle, APP `usedStroke` / usedR) — outer elapsed dropped. Motif scaled to fill the circle.

| Motif-only (transparent) | Full composite preview | Source |
| --- | --- | --- |
| `motif-coffee-v1.png` | `timer-coffee-v1.jpg` | `wait-coffee-break-v1` |
| `motif-coffee-v3.png` | `timer-coffee-v3.jpg` | `wait-coffee-break-v3` |
| `motif-yoga-dual.png` | `timer-yoga-dual.jpg` | `wait-zen-yoga-dual` |
| `motif-yoga-cooldown-v2.png` | `timer-yoga-cooldown-v2.jpg` | `wait-cooldown-v2` |
| `motif-yoga-pie-fill.png` | `timer-yoga-pie-fill.jpg` | `wait-zen-pie-fill-v1` |
| `motif-yoga-breath.png` | `timer-yoga-breath.jpg` | zen breath-halo (v3 arcs) |

Live dial uses motif PNGs inside real quota/elapsed rings; the proto also draws SVG composites with the same metrics + stopwatch crown.

## Picks for product trial

Strongest cutout language for a menu-bar / panel mark:

1. Coffee → `wait-coffee-break-v1` (or dual)
2. Zen → `wait-zen-yoga-v1` (or dual)
3. Cool-down → `wait-cooldown-v1` or `wait-cooldown-v2`
