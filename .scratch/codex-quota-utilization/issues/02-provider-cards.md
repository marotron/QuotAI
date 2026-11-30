# Provider allowance cards

Type: task
Status: done
Blocked by: 01
Branch: feat/codex-quota-utilization-cursor
Spec: [../spec.md](../spec.md) §3, §7 step 2, §8 Visual/Provider/Elapsed/Reset/Limit/Refresh

## Goal

Replace the Cards placeholder with Cursor, Grok Bot and Codex provider cards driven by the existing stores. Shared usage/elapsed/timing/help/notice component with live state derivation.

## Scope

- Equal-width vertical stack: Cursor → Grok → Codex
- Split-color usage bars, segmented elapsed, timing row, disclosures, card notices + contextual Refresh
- Codex 5h above Weekly with hairline divider between window groups
- Stale stripes, reset-pending, missing timing, exhaustion, one block notice in Cards
- PreviewApp seeded fixtures for named B4 states
- Can ship independently of billing dates

## Acceptance

See spec §8 Visual parity through Refresh and errors.

## Comments

- Wired `ProviderQuotaCardsView` + split usage / segmented elapsed / timing. Block notice moves into Codex card in Cards; List keeps panel notice. Preview toolbar adds List/Cards + Chart. Named B4 stale/missing-timing fixtures still thin (Normal/Blocked/Exhausted + live states).
