## Install

1. Download the `QuotAI-*-arm64.dmg` below for Apple Silicon Macs.
2. Open the disk image — the window shows drag-to-Applications plus Keychain / Gatekeeper notes.
3. Drag **QuotAI** → **Applications**, then open QuotAI from Applications. Menu bar only — no Dock icon by default.
4. When Keychain asks for your login password, enter it and press **Always Allow**.
5. If Gatekeeper blocks the first open, follow the optional steps on the DMG (or below).

## Keychain prompt

QuotAI stores LLM API keys in the macOS **Keychain**. Expect this after each new install / version. macOS asks for your **login** password the first time the app reads them. That is normal — not a Gatekeeper block. Choosing **Always Allow** means you will not see this prompt on every launch.

## macOS Gatekeeper (unsigned builds)

**This DMG is unsigned/ad-hoc unless the release workflow had `QUOTAI_SIGN_IDENTITY` and `QUOTAI_NOTARY_PROFILE` repository secrets set.** On other Macs, Gatekeeper may still show *“QuotAI Not Opened”* / *“was blocked to protect your Mac”* on first launch. Skip this section if QuotAI opens fine.

**Bypass (once):**

1. In the block dialog click **Done** (not Move to Bin).
2. Open **System Settings → Privacy & Security**.
3. Press **Open Anyway**, confirm, then unlock with **Touch ID** or an administrator **password**.

On older macOS, right-click **QuotAI** → **Open** → confirm may still work.

Notarized builds (Developer ID + Apple notarization) will remove this step when signing secrets are configured.

## Requirements

- Apple Silicon Mac with macOS 14+
- Cursor signed in on this Mac, or a token under Settings → Account
