# <img src="docs/brand/app-icon-128.png" width="40" height="40" alt="" align="top" /> QuotAI 

macOS menu-bar app for Cursor, Grok Bot, and optional Codex subscription quotas. See usage, reset times and pace in the menu bar.

## Install

**[Download QuotAI-0.29.6-arm64.dmg](https://github.com/marotron/QuotAI/releases/download/v0.29.6/QuotAI-0.29.6-arm64.dmg)** · [latest release](https://github.com/marotron/QuotAI/releases/latest)

1. Open the disk image (install steps are on the window background).
2. Drag **QuotAI** → **Applications**, then double-click **Open QuotAI** (or open it from Applications). It lives in the menu bar.
3. When Keychain asks for your login password, enter it and press **Always Allow** so QuotAI can read encrypted API keys without prompting every launch.
4. If Gatekeeper blocks the first open, use System Settings → Privacy & Security → **Open Anyway** (optional; skip when the app launches fine).

Release builds are ad-hoc signed unless a Developer ID signing identity and notarization profile are configured for the release.

## Screenshots

Menu-bar Rings with nested Cursor, Grok, and combined Codex dials. Nested Cursor blinks between Models and Other.

![QuotAI menu bar rings](docs/screenshots/menu-rings-compact.png)

![QuotAI menu bar rings with beside readings](docs/screenshots/menu-rings-beside.png)

Window panel **Cards** with pace chart, provider refresh badges, and a live discrepancy notice:

<img src="docs/screenshots/panel-cards.png" alt="QuotAI window panel — Cards" width="334" />

Same panel in **List** view:

<img src="docs/screenshots/panel-list.png" alt="QuotAI window panel — List" width="425" />

**History → Compare** overlays saved windows; **Open chart window** detaches into a Dock-visible Quota Chart:

<img src="docs/screenshots/history-compare.png" alt="QuotAI History — Compare" width="512" />

**History → Events** reviews Codex 5-hour archives, discrepancies, and mid-window resets on the matching curve:

<img src="docs/screenshots/history-events.png" alt="QuotAI History — Events" width="512" />

<img src="docs/screenshots/quota-chart-window.png" alt="QuotAI Quota Chart window — Events" width="512" />

Settings → Display (menu-bar style, Codex dials, Cards markers):

<img src="docs/screenshots/settings-display.png" alt="QuotAI Settings — Display" width="357" />

Settings → Refresh (Dynamic schedule and manual actions):

<img src="docs/screenshots/settings-refresh.png" alt="QuotAI Settings — Refresh" width="357" />

Settings → Alerts (corridor dials):

<img src="docs/screenshots/settings-alerts.png" alt="QuotAI Settings — Alerts" width="357" />

Settings → Menu pins (Compact layout; Refresh all and Open Cursor Spending):

<img src="docs/screenshots/settings-pins.png" alt="QuotAI Settings — Menu pins" width="357" />

## Features

Version links open that release’s notes on GitHub.

- **Optional Codex quotas** use browser sign-in and a separate Keychain credential; no Codex installation or helper is required. Reported quota windows appear in the dropdown. Display → Codex controls their menu-bar visibility and can hide the 5-hour window while it is idle (including tiny first uses that still report 0% used once the countdown shortens under ≈5h). When an ordinary 5-hour window is exhausted, Rings mode shows a lockout reveal with a red countdown until reset: the dial shows a red mug whose coffee level sinks from full to empty and whose steam fades away as the wait runs down, with a monospaced countdown beside it that drops zero padding when both stacked values are single-digit. Display → Codex picks the exhausted look: **Mug + countdown** (default), **Mug only**, or **Ordinary dial** (no motif while exhausted). The direct quota endpoint is unofficial; availability can vary by account or provider changes. · since [0.21.0](https://github.com/marotron/QuotAI/releases/tag/v0.21.0); hide idle [0.25.0](https://github.com/marotron/QuotAI/releases/tag/v0.25.0); lockout reveal [0.25.1](https://github.com/marotron/QuotAI/releases/tag/v0.25.1); idle countdown start [0.27.4](https://github.com/marotron/QuotAI/releases/tag/v0.27.4); mug wait motif [0.29.2](https://github.com/marotron/QuotAI/releases/tag/v0.29.2); wait-motif picker + zero-drop countdown [0.29.3](https://github.com/marotron/QuotAI/releases/tag/v0.29.3)
- **Experimental Codex 5h→7d ratio** (opt-in under Settings → Account → Codex) estimates the weekly share of a full 5-hour window from saved weekly readings. Ratio details appear under the pace chart in **Advanced → Codex 5-hour windows**. · since [0.24.0](https://github.com/marotron/QuotAI/releases/tag/v0.24.0)
- **Window panel** in the menu bar offers a meter **List**, provider **Cards**, and an independent pace chart switch. Cards show quota, segmented elapsed time, reset times and optional corridor markers. **Highlight remaining** also drives Cards usage/elapsed fills and timing labels; **Wash unused usage track** tints the dim span on either highlight mode. When one Codex window is exhausted, sibling Cards windows that still have allowance use blocked hazard chrome (grey used + yellow leftover and a scrolling legend); the exhausted window’s elapsed track fills remaining time-to-reset in solid tape yellow with a **Resets in … at …** chip. Codex Cards include a weekly 5-hour usage strip and a monthly billing view anchored by the plan auto-renewal date in Account settings. When the weekly reset falls inside an active 5-hour window, the short-window display calls out the earlier weekly deadline first. Refresh, Settings, About and Quit are available at the bottom of the panel. Click the header version for the in-app changelog. Offline and refresh failures show one notice under the chart that names who failed; failed meters dim and their age badges use amber warning chrome. · since [0.15.0](https://github.com/marotron/QuotAI/releases/tag/v0.15.0); List/Cards [0.25.0](https://github.com/marotron/QuotAI/releases/tag/v0.25.0); offline notice [0.24.0](https://github.com/marotron/QuotAI/releases/tag/v0.24.0); weekly-deadline callout [0.25.1](https://github.com/marotron/QuotAI/releases/tag/v0.25.1); Cards highlight / blocked sibling [0.27.2](https://github.com/marotron/QuotAI/releases/tag/v0.27.2); Cards monochrome lab icons [0.27.4](https://github.com/marotron/QuotAI/releases/tag/v0.27.4)
- **Pace history** plots Cursor, Grok Bot and Codex, with per-meter filters and two-decimal hover readings. Open **Advanced** for current-week Codex **5-hour windows** (teal bands + list). Discrepancy and mid-window reset archives live under History → **Events** (discrepancy hover-tip rows appear there, not on Live pace). A mid-window used-% cliff (same billing window, drop ≥ 5 points) shows a panel notice and amber chart marks; pace math is unchanged. History also identifies observed or possible early Codex weekly window resets, highlighting the remaining scheduled portion of the old window. Live notices open History → Events on the matching event. Quota strokes use linear interpolation so reading discs sit on the curve; zoom keeps ~5 pt mark spacing on dense history. Saved-reading marks use a quota-colored target disc; end Icons and Labels stagger when tips sit close so series markers do not stack. · since [0.15.0](https://github.com/marotron/QuotAI/releases/tag/v0.15.0); Codex series [0.22.0](https://github.com/marotron/QuotAI/releases/tag/v0.22.0); mid-window cliffs [0.26.0](https://github.com/marotron/QuotAI/releases/tag/v0.26.0); Events move [0.27.0](https://github.com/marotron/QuotAI/releases/tag/v0.27.0); Events discrepancy tip [0.27.4](https://github.com/marotron/QuotAI/releases/tag/v0.27.4); early Codex weekly resets [0.29.0](https://github.com/marotron/QuotAI/releases/tag/v0.29.0)
- **History, Compare, and Events** browse saved quota windows (including all series together), plot selected windows for comparison, and review Codex 5-hour archives, discrepancies, and mid-window resets against the matching curve. Events tabs share the History mode-switcher chrome; **Resets** opens a hosting curve on tab click; Compare’s **Add window** matches the row remove pill. Open history in a separate Quota Chart window or return it to the menu. Header **History** sits beside the pace-chart toggle (List · Cards · Chart · History). · since [0.26.1](https://github.com/marotron/QuotAI/releases/tag/v0.26.1); all series [0.26.2](https://github.com/marotron/QuotAI/releases/tag/v0.26.2); Events [0.27.0](https://github.com/marotron/QuotAI/releases/tag/v0.27.0); Events/Compare polish [0.27.3](https://github.com/marotron/QuotAI/releases/tag/v0.27.3)
- **Quota history controls** under Settings → Account can pause recording, keep the previous window at full resolution, show storage size, delete recorded history, and trim older Codex history while keeping the current and previous weeks. · since [0.25.1](https://github.com/marotron/QuotAI/releases/tag/v0.25.1)
- **Optional Cursor discrepancy detection** compares local activity with quota changes and selectively checks detailed billing records for unmatched activity, excluding confirmed Free and custom-key requests. Billing lookups are bounded, cached, and run in the background. · since [0.18.0](https://github.com/marotron/QuotAI/releases/tag/v0.18.0); selective billing [0.19.3](https://github.com/marotron/QuotAI/releases/tag/v0.19.3)
- **Bars and Rings** are the menu-bar styles. Rings can nest the two Cursor meters or combine the Codex 5-hour and weekly windows into one segmented dial. The combined dial can use a full weekly ring while the 5-hour window is idle. Display → **Highlight remaining** controls whether quota and time readings emphasize what is left on Rings and on Cards. Display → **Menu bar text size** offers **Small** (10pt) or **Large** (12pt) for the text beside the dials in Rings; beside readings print in monospaced light with capital time units, a uniform gap before units and `%`, and dimmed unit letters. · since [0.6.0](https://github.com/marotron/QuotAI/releases/tag/v0.6.0); Codex combine [0.25.0](https://github.com/marotron/QuotAI/releases/tag/v0.25.0); Cards highlight [0.27.2](https://github.com/marotron/QuotAI/releases/tag/v0.27.2); text size + unified beside print [0.29.3](https://github.com/marotron/QuotAI/releases/tag/v0.29.3)
- **Nested Cursor** blinks between Models and Other. A corridor alert blinks the quota ring that crossed the band; **Color mode** uses green, blue, orange, red and grey for on pace, under pace, over pace, exhausted and unavailable readings ([pace chrome order](docs/pace-chrome.md)). · since [0.6.0](https://github.com/marotron/QuotAI/releases/tag/v0.6.0); corridor blink [0.7.0](https://github.com/marotron/QuotAI/releases/tag/v0.7.0); pace colors [0.25.0](https://github.com/marotron/QuotAI/releases/tag/v0.25.0); Color rename [0.29.3](https://github.com/marotron/QuotAI/releases/tag/v0.29.3)
- **Automatic refresh** supports optional quiet hours, a wake refresh switch, and configurable high-usage rules for Cursor, Grok Bot and each Codex window. While a quota is exhausted and waiting on a known reset, that family slows to every 15 minutes (the usual short pull after reset still runs). Manual refresh and opening a stale panel remain available during quiet hours. · since [0.20.0](https://github.com/marotron/QuotAI/releases/tag/v0.20.0); Codex high-usage [0.21.0](https://github.com/marotron/QuotAI/releases/tag/v0.21.0); exhausted slowdown [0.27.2](https://github.com/marotron/QuotAI/releases/tag/v0.27.2)
- **Dynamic refresh** applies one shared schedule independently to Cursor, Grok Bot and enabled Codex from their reset times. The panel header provides per-provider refresh badges and a refresh-all control, with smooth refresh progress animations. · since [0.8.0](https://github.com/marotron/QuotAI/releases/tag/v0.8.0); per-family [0.14.0](https://github.com/marotron/QuotAI/releases/tag/v0.14.0); Codex + badges [0.21.0](https://github.com/marotron/QuotAI/releases/tag/v0.21.0)
- **Corridor alerts** use under/over/exhausted bands for optional blink, notifications and email ([pace chrome](docs/pace-chrome.md)). · since [0.4.0](https://github.com/marotron/QuotAI/releases/tag/v0.4.0)
- **Cursor Rankings and Favourites** cards show a CursorBench score × cost scatter with family legend pills (Show → Connect → Hide → Off per vendor; Hide removes the lab from the chart entirely), and a favourites list with a Best overall reference. Click a Rankings dot to select a model, drag to zoom the cost axis, or double-click empty plot to reset zoom. The Cursor card groups both controls under **Models:**; legend states persist across relaunches. The bundled top-80 list refreshes on the Display interval, and forcing a refresh summarises what changed (new, dropped and moved models) in a dismissible strip. When a Cursor model deal is active, both cards show a **Deals** block listing the CursorBench score range across that model's effort variants (lowest → highest), and matching chart points and favourited rows carry the green deal badge. · since [0.28.0](https://github.com/marotron/QuotAI/releases/tag/v0.28.0); header and persistence [0.28.1](https://github.com/marotron/QuotAI/releases/tag/v0.28.1); deals [0.29.0](https://github.com/marotron/QuotAI/releases/tag/v0.29.0); Hide state and refresh summary [0.29.4](https://github.com/marotron/QuotAI/releases/tag/v0.29.4)
- **Deal countdown** can appear beside the menu-bar rings as text or a green tag with one or two time values; the tag lettering reveals the menu bar. Active deals also have a Cursor card button and countdown. · since [0.29.1](https://github.com/marotron/QuotAI/releases/tag/v0.29.1)
- **Optional Cursor model deal detection** (Settings → Account → Cursor activity, off by default) checks Cursor's model picker catalog about hourly for new models and temporary free offers, surfacing them as a panel notice and an optional macOS notification. It reads picker metadata only and never runs a model. · since [0.29.0](https://github.com/marotron/QuotAI/releases/tag/v0.29.0)
- **Open Cursor Spending** opens [cursor.com/dashboard/spending](https://cursor.com/dashboard/spending) from the panel. · since [0.2.0](https://github.com/marotron/QuotAI/releases/tag/v0.2.0)
- **Settings** separate Account from Refresh, with tabs for display, alerts, email, and menu pins. Display → **Reduce transparency** uses solid app backgrounds and chart tips. Refresh contains cadence, manual actions, and automatic refresh rules; Account contains Cursor authentication and activity diagnostics plus optional Codex sign-in. Settings → Menu pins also sets the dropdown layout: `Compact` (smaller text, pinned rows in two columns) or `Normal` (regular text, one column). · since [0.4.0](https://github.com/marotron/QuotAI/releases/tag/v0.4.0); Menu pins [0.17.0](https://github.com/marotron/QuotAI/releases/tag/v0.17.0); Account/Refresh [0.20.0](https://github.com/marotron/QuotAI/releases/tag/v0.20.0); Codex sign-in [0.21.0](https://github.com/marotron/QuotAI/releases/tag/v0.21.0); Reduce transparency [0.28.1](https://github.com/marotron/QuotAI/releases/tag/v0.28.1)
- **About** shows version, short commit SHA, in-app changelog, and a link to GitHub release notes. · since [0.11.0](https://github.com/marotron/QuotAI/releases/tag/v0.11.0)

## Requirements

Apple Silicon Mac with macOS 14 or later. Cursor must be signed in on this Mac, or paste a token under Settings → Account.

## Troubleshooting

- **Empty meters.** Sign in to Cursor, then choose **Refresh** on the QuotAI menu. Or Settings → Account → **Re-auth from Cursor**.
- **Auth error.** The menu says “Auth error — re-auth or paste token”. Use **Re-auth from Cursor** or **Paste token…**. Tokens stay in Keychain.
- **Refresh failed.** The menu keeps the last meters and shows the error (offline, timeout, or HTTP). **Refresh** again when the network is back. A sign-in failure replaces the menu-bar icon until you re-auth.

## Build

For contributors:

```bash
make project   # xcodegen generate
make test      # QuotAICore unit tests
open QuotAI.xcodeproj
```

The app is `QuotAI/` and `QuotAICore/`. Paths under `.scratch/` are not part of the build.

**Specifications:** [product behavior](docs/pr.md), [technical architecture](docs/tech-specs.md), and [Cursor activity diagnostics](docs/cursor-discrepancies.md). Update the relevant specs alongside behavior changes.

**CI:** pull requests run `make test` on GitHub Actions ([workflow](.github/workflows/ci.yml)). Full where/when map: [`docs/agents/ci-cd.md`](docs/agents/ci-cd.md).

## Release

**Versioning (0.x):** QuotAI uses SemVer (`MAJOR.MINOR.PATCH`). While the app is `0.x`, a breaking change bumps **MINOR** (e.g. `0.17.2` → `0.18.0`) and is listed under `### Breaking` in `CHANGELOG.md`.

Development uses `X.Y.Z-rc.N` candidates. Each product/test/Unreleased update increments RC and build together; About and the panel show the candidate label. Notes stay under Unreleased and public download links stay on the shipped version. Shipping clears the candidate to zero, increments build, promotes the notes, and updates the relevant README claims. See [versioning](.cursor/rules/versioning.mdc).

```bash
make dmg        # package only → dist/QuotAI-<version>-arm64.dmg
make release    # run tests, then package
```

**GitHub Release:** after a green PR merges, push a **signed** tag `vX.Y.Z` matching `MARKETING_VERSION` (e.g. `v0.13.0` for `0.13.0`). The [Release workflow](.github/workflows/release.yml) builds the DMG, publishes **QuotAI X.Y.Z**, and attaches the disk image (no re-test; trust the PR-green SHA). Notes come from `CHANGELOG.md` plus [`.github/RELEASE_BODY.md`](.github/RELEASE_BODY.md). Optional repo secrets: `QUOTAI_SIGN_IDENTITY`, `QUOTAI_NOTARY_PROFILE`. Busy queue fallback and wait helper: [`docs/agents/ci-cd.md`](docs/agents/ci-cd.md).


GitHub shows **Verified** only for cryptographically signed tags — never use a lightweight `git tag v…` or an unsigned annotated tag for ships.

```bash
Scripts/release/sign-tag.sh v0.13.0        # sign + local verify (GitHub signing key)
Scripts/release/sign-tag.sh v0.13.0 --push # push only after verify succeeds
```

The helper uses `~/.ssh/key_marotron` (must also be uploaded under GitHub → Settings → SSH and GPG keys → **Signing keys**). Local verify uses a temp `allowed_signers` file with the matching **`.pub` only** — never commit private keys or change global git signing config for a one-shot ship. Auth/Forgejo keys are not ship-signing keys.

Optional local ship (same as CI), once a Developer ID certificate and a notary keychain profile exist:

```bash
export QUOTAI_SIGN_IDENTITY='Developer ID Application: …'
export QUOTAI_NOTARY_PROFILE='quotai-notary'
make dmg
```

Without those, the DMG is ad-hoc signed. If Gatekeeper blocks the first open, use System Settings → Privacy & Security → **Open Anyway** (or right-click QuotAI → Open).

## License

[MIT](LICENSE)
