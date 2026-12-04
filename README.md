# <img src="docs/brand/app-icon-128.png" width="40" height="40" alt="" align="top" /> QuotAI 

macOS menu-bar app for Cursor, Grok Bot, and optional Codex subscription quotas. See usage, reset times and pace in the menu bar.

## Install

**[Download QuotAI-0.27.0.dmg](https://github.com/marotron/QuotAI/releases/download/v0.27.0/QuotAI-0.27.0.dmg)** · [latest release](https://github.com/marotron/QuotAI/releases/latest)

1. Open the disk image (install steps are on the window background).
2. Drag **QuotAI** → **Applications**, then double-click **Open QuotAI** (or open it from Applications). It lives in the menu bar.
3. When Keychain asks for your login password, enter it and press **Always Allow** so QuotAI can read encrypted API keys without prompting every launch.
4. If Gatekeeper blocks the first open, use System Settings → Privacy & Security → **Open Anyway** (optional; skip when the app launches fine).

Release builds are ad-hoc signed unless a Developer ID signing identity and notarization profile are configured for the release.

## Screenshots

Menu bar rings show used % and time to reset. Nested Cursor blinks between Models and Other; a smart pace hit blinks that quota ring. ([Original recording](docs/screenshots/menu-rings.mov).)

![QuotAI menu bar rings](docs/screenshots/menu-rings.gif)

Settings → Display sets menu-bar style and readings. This screenshot shows the earlier Display layout:

![QuotAI Settings — Display](docs/screenshots/settings-display.png)

Settings → Alerts draws the smart pace corridors:

![QuotAI Settings — Alerts](docs/screenshots/settings-alerts.png)

Settings → Menu pins controls which actions appear in the dropdown:

![QuotAI Settings — Menu pins](docs/screenshots/settings-pins.png)

## Features

- **Optional Codex quotas** use browser sign-in and a separate Keychain credential; no Codex installation or helper is required. Reported quota windows appear in the dropdown. Display → Codex controls their menu-bar visibility and can hide the 5-hour window while it is idle. When an ordinary 5-hour window is exhausted, Rings mode shows a lockout reveal with a red countdown until reset. The direct quota endpoint is unofficial; availability can vary by account or provider changes.
- **Experimental Codex 5h→7d ratio** (opt-in under Settings → Account → Codex) estimates the weekly share of a full 5-hour window from saved weekly readings. Ratio details appear under the pace chart in **Advanced → Codex 5-hour windows**.
- **Window panel** in the menu bar offers a meter **List**, provider **Cards**, and an independent pace chart switch. Cards show quota, segmented elapsed time, reset times and optional corridor markers. Codex Cards include a weekly 5-hour usage strip and a monthly billing view anchored by the plan auto-renewal date in Account settings. When the weekly reset falls inside an active 5-hour window, the short-window display calls out the earlier weekly deadline first. Refresh, Settings, About and Quit are available at the bottom of the panel. Click the header version for the in-app changelog. Offline and refresh failures show one notice under the chart that names who failed; failed meters dim and their age badges use amber warning chrome.
- **Pace history** plots Cursor, Grok Bot and Codex, with per-meter filters and two-decimal hover readings. Open **Advanced** for current-week Codex **5-hour windows** (teal bands + list). Discrepancy and mid-window reset archives live under History → **Events**. A mid-window used-% cliff (same billing window, drop ≥ 5 points) shows a panel notice and amber chart marks; pace math is unchanged. Live notices open History → Events on the matching event. Quota strokes use linear interpolation so reading discs sit on the curve; zoom keeps ~5 pt mark spacing on dense history. Saved-reading marks use a quota-colored target disc; end Icons and Labels stagger when tips sit close so series markers do not stack.
- **History, Compare, and Events** browse saved quota windows (including all series together), plot selected windows for comparison, and review Codex 5-hour archives, discrepancies, and mid-window resets against the matching curve. Open history in a separate Quota Chart window or return it to the menu. Header **History** sits beside the pace-chart toggle (List · Cards · Chart · History).
- **Quota history controls** under Settings → Account can pause recording, keep the previous window at full resolution, show storage size, delete recorded history, and trim older Codex history while keeping the current and previous weeks.
- **Optional Cursor discrepancy detection** compares local activity with quota changes and selectively checks detailed billing records for unmatched activity, excluding confirmed Free and custom-key requests. Billing lookups are bounded, cached, and run in the background.
- **Bars and Rings** are the menu-bar styles. Rings can nest the two Cursor meters or combine the Codex 5-hour and weekly windows into one segmented dial. The combined dial can use a full weekly ring while the 5-hour window is idle. Display also controls whether the quota and time rings highlight the amount left.
- **Nested Cursor** blinks between Models and Other. A corridor alert blinks the quota ring that crossed the band; **By pace** uses green, blue, orange, red and grey for on pace, under pace, over pace, exhausted and unavailable readings ([pace chrome order](docs/pace-chrome.md)).
- **Automatic refresh** supports optional quiet hours, a wake refresh switch, and configurable high-usage rules for Cursor, Grok Bot and each Codex window. Manual refresh and opening a stale panel remain available during quiet hours.
- **Dynamic refresh** applies one shared schedule independently to Cursor, Grok Bot and enabled Codex from their reset times. The panel header provides per-provider refresh badges and a refresh-all control, with smooth refresh progress animations.
- **Corridor alerts** use under/over/exhausted bands for optional blink, notifications and email ([pace chrome](docs/pace-chrome.md)).
- **Open Cursor Spending** opens [cursor.com/dashboard/spending](https://cursor.com/dashboard/spending) from the panel.
- **Settings** separate Account from Refresh, with tabs for display, alerts, email, and menu pins. Refresh contains cadence, manual actions, and automatic refresh rules; Account contains Cursor authentication and activity diagnostics plus optional Codex sign-in. Settings → Menu pins also sets the dropdown layout: `Compact` (smaller text, pinned rows in two columns) or `Normal` (regular text, one column).
- **About** shows version, short commit SHA, in-app changelog, and a link to GitHub release notes.

## Requirements

macOS 14 or later. Cursor must be signed in on this Mac, or paste a token under Settings → Account.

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
make dmg        # package only → dist/QuotAI-<version>.dmg
make release    # run tests, then package
```

**GitHub Release:** after a green PR merges, push a **signed** tag `vX.Y.Z` matching `MARKETING_VERSION` (e.g. `v0.13.0` for `0.13.0`). The [Release workflow](.github/workflows/release.yml) builds the DMG, publishes **QuotAI X.Y.Z**, and attaches the disk image (no re-test; trust the PR-green SHA). Notes come from `CHANGELOG.md` plus [`.github/RELEASE_BODY.md`](.github/RELEASE_BODY.md). Optional repo secrets: `QUOTAI_SIGN_IDENTITY`, `QUOTAI_NOTARY_PROFILE`. Busy queue fallback and wait helper: [`docs/agents/ci-cd.md`](docs/agents/ci-cd.md).


GitHub shows **Verified** only for cryptographically signed tags — never use a lightweight `git tag v…` or an unsigned annotated tag for ships.

```bash
git tag -s v0.13.0 -m "0.13.0"   # signed annotated tag → GitHub Verified
git verify-tag v0.13.0            # must succeed before push
git push origin v0.13.0
```

If global signing config is unset, one-shot:

```bash
ssh-add --apple-use-keychain ~/.ssh/id_ed25519_github
git -c gpg.format=ssh -c user.signingkey="$HOME/.ssh/id_ed25519_github" tag -s v0.13.0 -m "0.13.0"
```

Optional local ship (same as CI), once a Developer ID certificate and a notary keychain profile exist:

```bash
export QUOTAI_SIGN_IDENTITY='Developer ID Application: …'
export QUOTAI_NOTARY_PROFILE='quotai-notary'
make dmg
```

Without those, the DMG is ad-hoc signed. If Gatekeeper blocks the first open, use System Settings → Privacy & Security → **Open Anyway** (or right-click QuotAI → Open).

## License

[MIT](LICENSE)
