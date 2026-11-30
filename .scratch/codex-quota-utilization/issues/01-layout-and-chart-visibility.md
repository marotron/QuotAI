# Layout selection and chart visibility

Type: task
Status: done
Blocked by:
Branch: feat/codex-quota-utilization-cursor
Spec: [../spec.md](../spec.md) §2, §7 step 1, §8 Layout/Chart

## Goal

Add shared dropdown preferences and header controls for List / Cards and optional pace chart visibility. Connect Settings → Display and the optional Actions shortcut. Preserve existing List and chart behavior.

## Scope

- Prefs: `quotaView` (`list`|`cards`), `showPaceChart`, Actions pin for layout switch
- Defaults: List, chart visible, Actions shortcut off
- Header icon buttons between freshness and version; 16 pt height; no refresh on toggle
- Panel: List → existing meters grid; Cards → placeholder until issue 02; chart hide remounts and restores session filter/zoom
- Open **0.25.0-rc.1** when product work on this ticket starts

## Acceptance

See spec §8 Layout controls and Chart toggle.

## Comments

- Opened **0.25.0-rc.1** (build 101). Header List / Cards / Pace chart wired; Settings → Display **Window panel**; Actions pin `pinShowQuotaViewSwitch`. Cards is a placeholder until issue 02.
