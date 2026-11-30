# Billing dates and observation history

Type: task
Status: done
Blocked by: 02
Branch: feat/codex-quota-utilization-cursor
Spec: [../spec.md](../spec.md) §6, §7 step 3

## Goal

Establish account-scoped billing-date inputs (or the unavailable fallback) and a Codex window observation store before live monthly metrics.

## Scope

- Investigate authorized billing-date source; document findings. Until approved → **Billing cycle dates unavailable**
- New file-backed Codable observation store (mirror PaceHistorySampleStore / CodexFiveHourWeeklyRatioStore)
- Retain 90 days; account-scoped; purge on disconnect/disable
- Do not invent closes from pace samples or 5h→7d ratio
- Week-strip history may use observations without billing dates
- Fixtures for natural short/weekly transitions; undated/unavailable stay explicit

## Acceptance

See spec §8 Persistence and isolation; monthly numeric views remain gated.

## Comments

- Research note: no approved API billing-date source. **Product decision 25 November 2026:** user-entered plan auto-renewal date → `CodexBillingCycleDates.resolve`.
- Added `CodexWindowObservationStore` (90-day prune, purge via `onHistoryReset`, observe on successful Codex read). Classifier covers stable / rollover / schedule-change / idle + coverage. Does not invent closes from pace or 5h→7d.
