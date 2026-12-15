# QuotAI CI/CD

Where and when tests run, and how a GitHub Release is created for this repo.

**Stack on runners:** macOS 15, XcodeGen, Swift 5.10, deployment target macOS 14 (`project.yml`).

## Overview

| Path | Trigger | Where | What |
|------|---------|-------|------|
| **CI** | `pull_request` | GitHub Actions `macos-15` | `make test` |
| **CD** | push tag `v*` | GitHub Actions `macos-15` | `make dmg` → notes → GitHub Release + DMG |
| **Local** | you run Make | your Mac | `make test` / `make dmg` / `make release` (no GitHub Release) |

Workflows: [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml), [`.github/workflows/release.yml`](../../.github/workflows/release.yml).

```mermaid
flowchart TB
  subgraph ci [CI]
    PR[pull_request] --> CiTest["macos-15: make test"]
  end
  subgraph cd [CD]
    Tag["push tag v*"] --> Rel["macos-15: make dmg → notes → publish"]
  end
  subgraph local [Local - never publishes]
    Dev["make test / make dmg / make release"]
  end
```

Ship sequence: **PR green → merge → signed tag → Release (DMG only)**. Merges already ran as the PR SHA; there is no CI on `push` to `main`. Trust the PR-green SHA you tag.

## Continuous integration (testing)

### When / where

| Event | Where | Runs `make test`? |
|-------|-------|-------------------|
| While coding | your Mac | only if you run `make test` |
| Open or update a PR | Actions `macos-15` | yes ([`ci.yml`](../../.github/workflows/ci.yml)) |
| Push to `main` | — | no automatic CI |
| Push ship tag `vX.Y.Z` | Release job | no (DMG + publish only; tests already gated on the PR) |
| Local `make dmg` | your Mac | no |
| Local `make release` | your Mac | yes locally; does **not** create a GitHub Release |

### What `make test` is

`xcodegen generate`, then `xcodebuild test -scheme QuotAI -destination 'platform=macOS'`.

CI runs `make test TEST_PROJECT_PREREQUISITE=` against the checked-in Xcode project. Regenerate and include the project when changing `project.yml` or adding source files. Local `make test` regenerates it by default. In-progress runs for the same ref are cancelled (`concurrency`).

## Continuous delivery (GitHub Release)

A GitHub Release is created **only** by the Release workflow after a matching tag is pushed. Merging a PR, pushing `main`, or local `make dmg` / `make release` never publishes.

### Human steps (before Actions)

1. Open the next numeric marketing version as RC 1 on a feature/fix/hotfix branch, increment build and regenerate. Candidate product/test/Unreleased updates increment RC and build together; notes stay under Unreleased and README downloads on the shipped version. For authorized ship, clear `INFOPLIST_KEY_QuotAIReleaseCandidate` to 0, increment build, promote dated notes and update the full relevant README. Commit only after confirmation (see `.cursor/rules/versioning.mdc`).
2. Merge to `main` (PR must be green).
3. On the ship commit, create a **signed** annotated tag matching `MARKETING_VERSION`, verify, push:

```bash
Scripts/release/sign-tag.sh v0.11.0        # ~/.ssh/key_marotron + temp public allowlist
Scripts/release/sign-tag.sh v0.11.0 --push
```

Prefer tagging outside ~08:00–12:00 PT when you can; GitHub-hosted `macos-15` queues are often busiest then.

Tag must be plain `vX.Y.Z` equal to `MARKETING_VERSION`, with candidate 0. `Scripts/release/dmg.sh` rejects candidate identity or mismatching tags before building. Release CI skips tags containing a prerelease suffix. Unsigned / lightweight tags are not ship tags (GitHub Verified needs a signed tag).

### Runner steps (after tag push)

1. Checkout (`fetch-depth: 0`).
2. Install XcodeGen.
3. **`make dmg`** with `RELEASE_TAG` set → `dist/QuotAI-<version>-arm64.dmg`. The packaging script builds and verifies Apple Silicon-only binaries for both CI and local releases. Optional secrets are `QUOTAI_SIGN_IDENTITY` and `QUOTAI_NOTARY_PROFILE` (otherwise ad-hoc sign).
4. **`Scripts/release/notes.sh`** → `dist/RELEASE_NOTES.md` (every CHANGELOG section since the previous tag + [`.github/RELEASE_BODY.md`](../../.github/RELEASE_BODY.md)).
5. **`softprops/action-gh-release`** — full release titled **`QuotAI X.Y.Z`**, attach DMG, `prerelease: false`.

### Busy macOS queue (local publish fallback)

When the Release workflow stays queued and you need to ship now:

1. Cancel the queued/running Actions Release run.
2. On a Mac that can build:

```bash
RELEASE_TAG=vX.Y.Z make release   # or: make dmg if tests already passed locally
Scripts/release/notes.sh
gh release create "vX.Y.Z" \
  --title "QuotAI X.Y.Z" \
  --notes-file dist/RELEASE_NOTES.md \
  dist/QuotAI-*.dmg
```

Check recent hosted-mac wait times (read-only; no cancel/publish):

```bash
Scripts/release/queue-wait.sh
```

### Local packaging (no publish)

```bash
make dmg        # package only
make release    # test then package → dist/QuotAI-<version>-arm64.dmg
```

Optional signing locally:

```bash
export QUOTAI_SIGN_IDENTITY='Developer ID Application: …'
export QUOTAI_NOTARY_PROFILE='quotai-notary'
make dmg
```

## Do not

- Expect a GitHub Release from a PR merge or `main` push without a `v*` tag
- Ship with a lightweight or unsigned tag
- Assume notarization without repo secrets / local notary profile
- Put version bumps for CI/docs-only work (docs/chore → no SemVer bump)
- Expect CI on direct `main` pushes (use a PR if you need the Actions gate)

## Related

- Contributor summary: [README.md](../../README.md) Build / Release
- Versioning / signed tags: [AGENTS.md](../../AGENTS.md), `.cursor/rules/versioning.mdc`
- **2026-12-01:** `main` and ship tags were force-updated to rewrite Bytesnap author identity → `marotron <marotron@gmail.com>`. Old SHAs refer to the pre-rewrite history. If repairing a clone still on that history, first check `git status` and preserve any local changes and commits. Then use `git fetch` and, only from a clean local `main` with any divergent commits backed up, `git reset --hard origin/main`.
