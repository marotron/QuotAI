# Pace chrome (ring / bar color + blink)

How QuotAI picks **fill color** and **blink** for each quota meter when Color mode is set to By pace.

**Code:** `PaceChromeResolver` in QuotAICore · tests: `PaceChromeTests`  
**Settings:** Alerts (per-family Cursor | Grok Bot corridor dials + blink toggle)

## Definitions

| Term | Meaning |
|------|---------|
| **Corridor alerts** | Under / over / exhausted / quiet from `PaceAlertBands` (same corridors as the pace history chart). |
| **Quiet** | No corridor alert — usage sits between the under and over lines. |
| **Under** | Below the under-pace corridor (after “Under alerts after”) → projected to finish the period too low. |
| **Over** | Above the over-pace corridor → burning too fast / heading to empty too early. |
| **Exhausted** | That meter’s **used % ≥ 100%** (quota empty). Checked before under/over. |
| **Significant** | Corridor kind is under, over, or exhausted (not quiet) → may blink / notify / email. |
| **Solid vs blink** | Solid = steady fill. Blink = fill pulses when significant *and* “Blink on significant pace” is on. |

## Decision order

```mermaid
flowchart TD
  start["Meter sample: used % + elapsed %"] --> fresh{"Reading available and update succeeded?"}
  fresh -->|no| grey["Tint grey · no blink"]
  fresh -->|yes| alerts{"Corridor alerts on?"}
  alerts -->|no| neutralOff["Tint neutral · no blink"]
  alerts -->|yes| band["Evaluate corridors → quiet / under / over / exhausted"]
  band --> kind{"Kind or unavailable status"}
  kind -->|under| blue["Tint under blue"]
  kind -->|over| orange["Tint over orange"]
  kind -->|exhausted| red["Tint exhausted red"]
  kind -->|quiet| green["Tint green · no blink"]
  kind -->|missing| unknown["Tint neutral · no blink"]
  blue --> blinkOn["Blink if Blink on significant pace is on"]
  orange --> blinkOn
  red --> blinkOn
```

**Short rule**

1. Unavailable readings and failed refreshes use grey (`#9C9CA3`) and keep any last-known amount. Cursor and Grok retain their own failure state until a successful refresh for that family. Codex uses its own refresh status.
2. For available readings with corridor alerts on, quota fills use green (`#79D08E`) on pace, blue (`#69B2FD`) under pace, orange (`#FCBF5E`) over pace and red (`#FC8780`) when exhausted. Significant pace can blink.
3. With corridor alerts off, an available reading uses neutral ink. A reading with timing unavailable also uses neutral ink unless it is exhausted.

Panel meter pace text is always neutral `N%` (no under/over/on-pace words). Notify / email use the same corridor significance, with a cooldown — separate from live blink.

The menu pace history chart can **X-zoom** elapsed % (brush select, ×10 cap, session-only domain on the panel). Y stays 0…100. Corridor fills that spill past the plot box while zoomed stay as context but are washed semi-transparent; inside the box stays full strength. Settings alert-band charts stay fixed full-plane.

## Scenario matrix

| # | Corridor alerts | Corridor kind | Chrome |
|---|-------------|----------------|--------|
| 1 | on | quiet | green solid |
| 2 | on | under | blue blink |
| 3 | on | over | orange blink |
| 4 | on | exhausted | red blink |
| 5 | off | any | neutral solid |
| 6 | on | under, blink off | blue solid |
| 7 | either | failed or unavailable reading | grey solid |
