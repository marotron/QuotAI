# QuotAI glossary (labs / quotas / windows / meters)

Canonical **agent and docs** vocabulary. Do not rename user-facing UI copy to “lab.”

Tree: **Lab → Quota → Window → Meter**

```text
Lab (integration + auth)
  └─ Quota (product / allowance we track)
       └─ Window (billing / reset period)
            └─ Meter (what we plot, refresh, and alert on)
```

## Definitions

| Term | Meaning |
| --- | --- |
| **Lab** | An integration QuotAI plugs into: its own auth + quota API surface. Often one paid subscription that bundles several quotas. Not every brand that can appear as a model id inside Cursor. |
| **Quota** | A product / allowance under a lab (e.g. Cursor Models, Grok Bot, Codex). Bundled under the lab’s subscription when that lab sells them as one plan. |
| **Window** | One usage/reset period for a quota (Cursor billing cycle, Grok period, Codex ≈5h / weekly, …). Not the same as the subscription invoice month unless the API says so. |
| **Meter** | The concrete series QuotAI samples, charts, and alerts on for a window (maps to `PaceHistoryMeterId` and panel rows). |

**Family / refresh group** is separate: poll and alert grouping (today Cursor vs Grok). One lab can have multiple refresh groups.

## Current inventory

### Lab: Cursor

Auth: Cursor Keychain / `state.vscdb` (Connect).

**Subscription:** one Cursor plan (e.g. the monthly Pro-style seat). Models, Other Models, and Grok Bot are included quotas on that same subscription—not three separate Cursor bills.

| Quota | Window | Meter id (typical) |
| --- | --- | --- |
| Cursor Models | Shared Cursor billing cycle | `cursor` |
| Other Models | Same billing cycle as Models | `other` |
| Grok Bot | Grok’s own reported period | `grok` |

One subscription ≠ one window. Models and Other share the Cursor billing-cycle window; Grok still reports its own period. Models and Other nest in the menu bar when Rings + Show Other Models + Nest are on. Grok refreshes as its own family.

### Lab: Codex

Auth: separate Codex OAuth Keychain.

| Quota | Window | Meter id (typical) |
| --- | --- | --- |
| Codex (subscription) | ≈5-hour (and other short windows the API returns) | `codex(<windowID>)` |
| Codex (subscription) | Weekly (and other long windows the API returns) | `codex(<windowID>)` |

One Codex **quota**, multiple **windows**. Do not collapse 5h and weekly into a single leaf when discussing dials, lockout, week-strip, ratio, or history.

## Anti-confusion

- **Lab ≠ UI card.** Cards layout shows provider allowance cards; those are presentation, not the lab tree.
- **Lab ≠ every AI brand.** BYOK Gemini / similar under Cursor activity stay external activity, not a Cursor meter and not a new lab until QuotAI has a dedicated integration.
- **Quota is overloaded in casual speech** (used %, period, product name, app name). In specs and agent chat, prefer this tree: product = Quota, period = Window, plotted series = Meter.
- **“Provider”** in older docs often means quota or refresh family. Prefer Lab / Quota / Window / Meter when writing new text; leave shipped UI strings alone unless a product change asks for them.
- Future labs (Perplexity, Gemini, …) mean *their own QuotAI integration*, not model ids that only appear inside another lab’s traffic.

## Related contracts

- Product contract: [pr.md](pr.md)
- Architecture: [tech-specs.md](tech-specs.md)
- Codex windows / display: [codex-quota.md](codex-quota.md)
