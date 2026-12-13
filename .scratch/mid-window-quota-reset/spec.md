# Mid-window quota reset (extra reset anomaly)

Status: locked for v1 (detect → persist → surface)  
Opened: 2026-12-01  
Related: live Grok Bot cliff in pace chart (used % drop mid-elapsed with continuous series); not Cursor activity discrepancies; not Codex `weeklyResetMidPeriod`

## Follow-up decision 2026-12-10 (0.29.0 candidate)

This supersedes v1 retention and the exclusion of ordinary Codex weekly window changes. Keep each reset event while its meter, account and original window still have active or compact chart history; deletion and trimming remove events with the affected windows. On launch, recover missed used-% cliffs only from original retained readings, not compact cells. Previously deleted events without original readings cannot be reconstructed reliably.

An ordinary Codex weekly schedule whose new start falls inside the previous reported schedule produces an event on the earlier window. A ≥5-point drop between original readings on either side of the new start, observed before the old scheduled end, supports **Early reset**; otherwise show **Possible reset**. Overlap alone does not establish a reset or its exact time. Existing raw readings and reported boundaries are unchanged. Only a provider-reported end, corroborated by original readings or saved observations for legacy summaries, can establish the old scheduled end.

In History and History → Events → Resets, mark the reset boundary on the old window with a short amber band spanning the last plotted reading of the old window to the first plotted reading of the successor window (original readings for full-resolution traces; grid-reconstructed plotted timestamps for compact traces, display only), with a rule at the new reported start when an event is selected; when a trace is unavailable, collapse onto the new reported start. Shade the remainder from the new reported start to the old scheduled end neutral gray as superseded scheduled time that the old window no longer lived. Neither mark is the actual reset duration: the amber band is boundary uncertainty, the gray remainder is un-lived scheduled time. Identify that old range as **Scheduled** and label the event **Early reset** or **Possible reset**. Existing same-window used-% drop bands continue to span the two actual reading timestamps.

Acceptance:
- [ ] An observed early weekly reset and an uncertain overlap both select the old window, mark its short amber boundary band, and shade the superseded remainder gray; adjacent weekly schedules do not create an event.
- [ ] Browse the old window in History and select its event under Events → Resets; the scheduled end remains distinct from an actual reset time.
- [ ] A Grok used-% cliff keeps its reading-to-reading band and its event after the associated window is compacted.
- [ ] Delete or trim history, relaunch, and verify only events whose windows remain are retained; check account separation.

Status: candidate implementation. `make test` passed on 2026-12-10, including compact retention, account adoption, observed and possible overlaps, adjacent windows, and legacy evidence checks. Native visual and live-account acceptance remain pending.

Display amendment 2026-12-11 (0.29.1 candidate): back-to-back dogfood supersessions (30 Nov → 2 Dec window, then 2 Dec → 3 Dec window) showed full-overlap amber shading covering 73–85% of short-lived windows and reading as a multi-day reset duration. This supersedes only the shading clause above: short amber boundary band plus gray superseded remainder; detector, evidence labels, and retention are unchanged.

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
