# Mid-window quota reset (extra reset anomaly)

Status: locked for v1 (detect → persist → surface)  
Opened: 2026-12-01  
Related: live Grok Bot cliff in pace chart (used % drop mid-elapsed with continuous series); not Cursor activity discrepancies; not Codex `weeklyResetMidPeriod`

## Follow-up decision 2026-12-10 (0.29.0 candidate)

This supersedes v1 retention and the exclusion of ordinary Codex weekly window changes. Keep each reset event while its meter, account and original window still have active or compact chart history; deletion and trimming remove events with the affected windows. On launch, recover missed used-% cliffs only from original retained readings, not compact cells. Previously deleted events without original readings cannot be reconstructed reliably.

An ordinary Codex weekly schedule whose new start falls inside the previous reported schedule produces an event on the earlier window. A ≥5-point drop between original readings on either side of the new start, observed before the old scheduled end, supports **Early reset**; otherwise show **Possible reset**. Overlap alone does not establish a reset or its exact time. Existing raw readings and reported boundaries are unchanged. Only a provider-reported end, corroborated by original readings or saved observations for legacy summaries, can establish the old scheduled end.

In History and History → Events → Resets, shade the old window from the new reported start to the old scheduled end. The shading represents the overlap, not an uncertainty interval or the actual reset duration. Identify that old range as **Scheduled** and label the event **Early reset** or **Possible reset**. Existing same-window used-% drop bands continue to span the two actual reading timestamps.

Acceptance:
- [ ] An observed early weekly reset and an uncertain overlap both select the old window and shade its overlap; adjacent weekly schedules do not create an event.
- [ ] Browse the old window in History and select its event under Events → Resets; the scheduled end remains distinct from an actual reset time.
- [ ] A Grok used-% cliff keeps its reading-to-reading band and its event after the associated window is compacted.
- [ ] Delete or trim history, relaunch, and verify only events whose windows remain are retained; check account separation.

Status: candidate implementation. `make test` passed on 2026-12-10, including compact retention, account adoption, observed and possible overlaps, adjacent windows, and legacy evidence checks. Native visual and live-account acceptance remain pending.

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
