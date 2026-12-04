# Codex power icon

Experiment: every composition of Codex knot + power mark as a review matrix.

**Not shipped.** No `assets.xcassets` change, native wiring, RC bump, or Unreleased note until a variant and when-to-show are chosen.

## Open

```sh
open .scratch/quotai/window-prototypes/experiments/codex-power-icon/index.html
```

## Sources

- `codex.svg` — copy of `QuotAI/Assets.xcassets/CodexAvatar.imageset/codex.svg`
- `ref-power-button.png` — power reference used for layout
- Cutout contract (later wiring): black body + clear holes; `BarIcon.drawAvatar` tints body only

## Variants

| ID | File | Layout |
| --- | --- | --- |
| A | `A-power-disk-codex.svg` | Codex at 50% grey (`#808080`), masked by power-button silhouette |
| B | `B-power-ring-codex.svg` | Broken power ring + stem; Codex nested inside |
| C | `C-codex-power-badge.svg` | Full Codex; small power disk+⏻ badge BR |
| D | `D-codex-in-power-ring.svg` | Full Codex inside thin broken power ring |
| E | `E-union-glyph.svg` | Thick ⏻ + Codex as one glyph |
| F | `F-codex-power-stem.svg` | Codex + power stem through top gap |

## After review

Pick one composition ID + when-to-show (`always` / `lockout-only` / `both`), then wire that single asset.
