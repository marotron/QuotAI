# Mid-window quota reset (extra reset anomaly)

Status: locked for v1 (detect → persist → surface)  
Opened: 2026-12-01  
Related: live Grok Bot cliff in pace chart (used % drop mid-elapsed with continuous series); not Cursor activity discrepancies; not Codex `weeklyResetMidPeriod`

## Problem

Providers sometimes drop used % inside an open billing window (monthly Cursor, weekly Grok/Codex, Codex ≈5h) without QuotAI seeing a clean `periodStart` rollover. That usually means an extra / early reset. Today samples keep appending on the same series, so the chart shows a cliff but nothing is recorded as an anomaly and pace/corridor/stat math treats the drop as ordinary consumption.

## Locked decisions (v1)

1. **Scope:** detect → persist → surface only. No pace/corridor/ratio formula changes.
2. **Trigger:** same meter, same `periodStart` (Cursor/Grok ±1s; Codex ±60s jitter, matching `PaceHistorySampleStore.append`), consecutive samples, `prior.usedPct − next.usedPct ≥ 5.0`.
3. **Not this feature:** Cursor Agent Host discrepancies; Codex scheduled `weeklyResetMidPeriod`; normal series roll when `periodStart` changes beyond jitter.
4. **Persistence:** `mid-window-quota-resets.json` via `MidWindowQuotaResetStore`. Dedup by stable id (meter + account + periodStart + after-timestamp). Retain for active + previous full-resolution periods; Settings → Account history delete clears these too.
5. **Surfaces:** panel notice (“Mid-window quota reset”) only when the event’s meter + `periodStart` match a **current live** quota window (prior retained periods stay in History → Events); Advanced **Resets** tab + amber `quotaResets` chart layer; no OS notification / email in v1.
6. **Backfill:** one-shot on first store load after upgrade, scanning active + previous full-resolution pace history.
7. **Chart region (2026-12-01):** the amber band spans the uncertainty gap — last known reading before the drop → first known reading after (`beforeElapsedPct`…`afterElapsedPct`). Do not pin a single vertical rule to the after sample; the exact reset moment is unknown.

## Follow-up (explicitly out of v1)

- Splitting series, renormalizing used %, or excluding post-drop segments from pace/corridor/ratio stats.
- Treating provider `periodStart` corrections that already roll the series as anomalies.

## Evidence

- 2026-12-01 dogfood: Grok series climbs then drops sharply mid-elapsed while Cards still show time-to-reset for the reported weekly window.
