# Codex allowance in the dropdown

Draft experiment · 23 November 2026

Can the dropdown help someone decide when to use their included allowance or understand how much was left at a past reset?

```sh
open .scratch/quotai/window-prototypes/experiments/codex-quota-utilization/index.html
```

Select the reference, **A · Reset hint**, **B · Session planner (outlined labels)**, **B2 · Session planner (split colors)**, **B3 · Session planner (billing timeline)**, **B4 · Session planner (billing usage)**, or **C · Window history**. Use the floating controls or the arrow keys to switch views. The scenario picker includes a weekly-only account, idle and stale observations, an early reset, and short/weekly limit overlap. The URL preserves the layout, fixture and appearance for sharing. An example is [the overlap case in B](index.html?variant=B&sample=reset-overlap&theme=dark).

[Proposal](../../../../codex-quota-utilization/spec.md) · [Research](../../../../codex-quota-utilization/research.md) · [Initial side-by-side comparison](../../../../codex-quota-utilization/comparison.png)

Variant B groups the existing meters into a Cursor card with full-width Models and Other Models bars and one shared elapsed bar and reset countdown, a Grok Bot card for its weekly window, and a Codex card. Cursor and Grok Bot use the seeded 31-day cycle and seven-day window. Codex shows five hourly segments for the 5h window and seven daily segments for the weekly window, including partial segments. The Codex info button toggles the shared-usage explanation. In the late-week fixture, the browser showed 85% and 90% elapsed and verified the disclosure by mouse and keyboard.

In the planner variants, **Show List View** or **Show Card View** in Actions swaps the meter layout. **Settings…** opens a Display preview with the layout picker and a checkbox for the menu switch. The prototype saves both selections in its URL. List keeps the existing per-meter chart filters on the avatar buttons.

[B3 · Billing timeline](index.html?variant=B3&sample=late-week&theme=light&view=cards) extends the split-color cards. The Codex card plots weekly windows and 5-hour windows on separate tracks over a sample 25 October to 25 November subscription cycle. Under the current weekly meter, a usage-bar-height strip plots each 5-hour window as a vertical bar (elapsed-complete gray; height = % used) with **5-hour in weekly** centered in the track (same wording as the heading toggle). Hover a segment to see the window dates. Empty space has no plotted window. The billing dates and history are seeded.

[B4 · Billing usage](index.html?variant=B4&sample=late-week&theme=light&view=cards) overlays both window types on one monthly bar, with five-hour regions in front. Light blue spans the weekly dates. Medium blue shows weekly usage and dark blue shows five-hour usage. Fill rises from the bottom to the seeded end percentage or latest reading. Hover over a region for the dates and exact percentage. Monthly pace compares the dated weekly readings with one full weekly allowance per seven elapsed days. The Halfway through billing cycle scenario shows the same calculation at 50% elapsed. Use Calendar to switch to a Monday–Sunday billing grid. **Days** (`?segment-days=1`) toggles small day-of-month numbers on the continuous or segmented timeline, and on each calendar tile. Segments / Days / Calendar use icon-only header toggles (two open cells · 31 badge · calendar page). The billing date range trails on the right with a **·** before those toggles. Icon board: [billing-toggle-icons.html](billing-toggle-icons.html)?s=s9&d=d2&c=c0. Settings → **Corridor border lines** (`?corridor-borders=1`) draws under/over/100% ticks on usage bars only (±2 pt peek). **Current elapsed mark** (`?current-elapsed=1`) adds a dashed Ideal-pace tick on usage and a solid Now on elapsed / week strip / monthly. The Billing cycle starts Wednesday scenario demonstrates leading blank days.

The chart mirrors the current native control arrangement with the leading inset Used axis, Cursor and Grok corridor icons, hover labels on the burn and discrepancy chips, and icon-only Labels and Icons toggles. The chart and discrepancy band use seeded data.

## Reference and verification

The experiment copies the [maintained dropdown baseline](../../baselines/dropdown/index.html) at repository commit `311f5e7`. Its original HTML SHA-256 was `cdc6baba6800412daf639b896786d222dba662d906c853080cfe6e863dcfd0eb`. Layout and notice placement were checked against the 0.24.1 SwiftUI source. The browser reference retains the baseline chart and sample menu actions. The C disclosure opens inline to show its design alongside the chart. A native implementation would use the existing Advanced popover.

Chrome verified the reference and all three designs across 12 seeded scenarios. Checks included the 470 px panel, a 390 px browser viewport, dark mode, deep links, keyboard switching, and the history disclosure. The side-by-side capture uses the same seeded late-week readings for all three. Live account behavior and native appearance remain unverified.
