# QuotAI 0.26.3 UI inventory

Reference **0.26.3 (273)** at commit `f64a633`. Dropdown Cards HTML frozen **~86% accurate** on 2026-12-06 (app tip `5358576`); full catalog still pending. The browser uses sample data and simulated actions. A review state is a useful preset; controls offer additional combinations.

### Dropdown lock (2026-12-06)

User directed freeze of the HTML dropdown Cards review as the current design blueprint (~86%). Treat [Cards](dropdown/index.html?state=cards) as the locked visual target for further app work until a later re-open.

**In for this freeze:** matrix header spacing + history control; black card avatars; split usage rails; Codex header toggles + help; week strip; monthly billing header (info, Segments/Days/Calendar, hairline Divider, pace footer); 5h→Weekly hairline.

**Still open (~14%):** elapsed-track segment fidelity vs native `QuotaElapsedSegmentBar` (day/hour counts, fill, Now mark); monthly plot detail (segment day lines / calendar tiles vs live); remaining spacing/chrome nits; native light/dark parity pass.

Do not treat this as full catalog lock or a `baselines/dropdown` fingerprint promotion — only the review Cards surface is frozen.

**Experiment (not locked):** [Other Models Rankings](../../experiments/other-models-rankings/index.html?state=cards) — Cursor card Rankings → CursorBench cost×score scatter (HTML only).

| Surface | Native entry points | Review states |
| --- | --- | --- |
| Menu bar | [QuotAIApp.swift](../../../../../QuotAI/QuotAIApp.swift), [BarIcon.swift](../../../../../QuotAI/BarIcon.swift), [RingIcon.swift](../../../../../QuotAI/RingIcon.swift) | [Bars](menu-bar/index.html?state=bars), [Separate rings](menu-bar/index.html?state=rings), [Nested Cursor](menu-bar/index.html?state=nested-cursor), [Split Codex](menu-bar/index.html?state=split-codex), [Idle · full weekly](menu-bar/index.html?state=idle-weekly), [5-hour lockout](menu-bar/index.html?state=lockout), [Unavailable](menu-bar/index.html?state=unavailable) |
| Dropdown | [MenuBarWindowPanel.swift](../../../../../QuotAI/MenuBarWindowPanel.swift), [PaceHistoryChart.swift](../../../../../QuotAI/PaceHistoryChart.swift), [ProviderQuotaCardsView.swift](../../../../../QuotAI/ProviderQuotaCardsView.swift) | [List](dropdown/index.html?state=list), [Cards](dropdown/index.html?state=cards), [Chart hidden](dropdown/index.html?state=chart-hidden), [Discrepancy notice](dropdown/index.html?state=advanced-discrepancies), [5-hour windows](dropdown/index.html?state=advanced-codex), [Reading points](dropdown/index.html?state=readings), [Zoom](dropdown/index.html?state=zoom), [Menu pins](dropdown/index.html?state=pins), [Missing duration](dropdown/index.html?state=missing), [Offline / stale](dropdown/index.html?state=stale), [Blocked](dropdown/index.html?state=blocked), [Exhausted](dropdown/index.html?state=exhausted) |
| Quota Chart | [QuotaHistoryView.swift](../../../../../QuotAI/QuotaHistoryView.swift), [QuotaHistoryModel.swift](../../../../../QuotAI/QuotaHistoryModel.swift), [LiveQuotaHistoryChart.swift](../../../../../QuotAI/LiveQuotaHistoryChart.swift) | [History](quotas/index.html?state=history), [All series](quotas/index.html?state=history-all), [No readings](quotas/index.html?state=history-empty), [Previous window](quotas/index.html?state=embedded-previous), [Archived window](quotas/index.html?state=embedded-archived), [Compare](quotas/index.html?state=compare), [Empty Compare](quotas/index.html?state=compare-empty), [Events · Discrepancies](quotas/index.html?state=events-discrepancies), [Events](quotas/index.html?state=events), [Detached History](quotas/index.html?state=detached-history), [Detached Compare](quotas/index.html?state=detached-compare), [Detached empty Compare](quotas/index.html?state=detached-compare-empty), [Detached Events](quotas/index.html?state=detached-events) |
| Settings | [SettingsView.swift](../../../../../QuotAI/SettingsView.swift), [CodexQuotaViews.swift](../../../../../QuotAI/CodexQuotaViews.swift), [CursorAuthActions.swift](../../../../../QuotAI/CursorAuthActions.swift) | [Display](settings/index.html?state=display), [Rings](settings/index.html?state=display-rings), [Combined Codex](settings/index.html?state=display-combined), [Account](settings/index.html?state=account), [Disconnected](settings/index.html?state=account-disconnected), [Codex disabled](settings/index.html?state=account-disabled), [Renewal date missing](settings/index.html?state=account-no-renewal), [Paste token dialog](settings/index.html?state=account-token), [Trim history dialog](settings/index.html?state=account-trim), [Delete history dialog](settings/index.html?state=account-delete), [Refresh](settings/index.html?state=refresh), [Fixed refresh](settings/index.html?state=refresh-fixed), [Quiet hours](settings/index.html?state=refresh-quiet), [Alerts](settings/index.html?state=alerts), [Grok corridor](settings/index.html?state=alerts-grok), [Notifications](settings/index.html?state=alerts-notifications), [Email](settings/index.html?state=email), [Menu pins](settings/index.html?state=menu-pins) |
| About | [QuotAIAboutView.swift](../../../../../QuotAI/QuotAIAboutView.swift), [AboutWindowHost.swift](../../../../../QuotAI/AboutWindowHost.swift) | [About](about/index.html?state=default) |
| Changelog | [QuotAIAboutView.swift](../../../../../QuotAI/QuotAIAboutView.swift), [AboutWindowHost.swift](../../../../../QuotAI/AboutWindowHost.swift), [CHANGELOG.md](../../../../../CHANGELOG.md) | [Default size](changelog/index.html?state=default), [Minimum size](changelog/index.html?state=minimum) |

## App-owned and external surfaces

- The menu bar item opens the dropdown; Settings, About and Quota Chart can open separately. History is available in the panel and can detach into Quota Chart. About opens Changelog.
- Settings includes Codex account sign-in and disconnect, the app-owned token entry alert, and confirmations for trimming Codex history and deleting quota readings. Settings also owns the refresh and corridor configuration controls.
- The dropdown owns the Live pace tooltip (no discrepancy event rows), current-week Codex 5h Advanced, below-chart discrepancy notices, and pin controls. Quota Chart owns History | Compare | Events; Events → Discrepancies shows soft purple bands and hover tip unattributed/unbilled rows. Its elapsed axis stays fixed; zoom belongs to Live pace.
- Browser sign-in, Cursor Spending, GitHub release notes, Keychain and permission sheets are external. Show their app entry points in the prototype.

## Comparison coverage

- Seeded native renders are available in both appearances for the six Settings tabs, the Bars and Rings status item, Dropdown List and Cards, embedded quota History, detached History and Compare, About and Changelog.
- The HTML approximates SwiftUI materials, focus and hover treatments, and title-bar chrome. Native and browser fixtures can produce different readings and row heights. The dropdown card timing marks, compact Actions layout, chart axis labels and legend styling, menu bar meter drawing and Settings dial drag behavior use browser approximations. Keep any corrections to layout and state behavior in this review copy until the full set is approved.
- Use the inspector for measurements or adjustments. Record side-by-side mismatches and additional review feedback before promoting the full catalog.

The menu bar and Dropdown use the app’s provider assets. Settings tabs, Dropdown and Quota Chart controls share local masks rendered from the SF Symbol names in the Swift views. The Cards glyph follows the app’s custom two-card drawing.
