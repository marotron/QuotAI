## Agent skills

### Issue tracker

Issues live as markdown under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.
When recording a feature proposal, check existing GitHub issues, including closed issues, for duplicates and related work; link relevant issues and avoid creating duplicates.

### CI/CD

PR runs `make test`; tag `v*` runs DMG → GitHub Release. See `docs/agents/ci-cd.md`.

### Glossary

`docs/glossary.md` defines Lab → Quota → Window → Meter (agent/docs vocabulary; no UI renames). Use it when talking about Cursor, Codex, Grok, or future integrations.

### Application specifications

`docs/pr.md` is the application-wide product contract; `docs/tech-specs.md` records architecture and technical boundaries. Detailed behavior contracts (including `docs/cursor-discrepancies.md`) are linked from both.

When behavior changes, update the relevant specifications in the same change set. Record agreed decisions and dates; distinguish locked targets pending implementation from behavior that is implemented and verified. Keep acceptance checks with the detailed contract and update its status only with verification evidence. Research and historical tickets support the specs rather than override them; record any change to a locked requirement explicitly.

### Versioning

Use the shared RC-first workflow at `~/.cursor/skills/release-versioning/SKILL.md` and the QuotAI mapping in `.cursor/rules/versioning.mdc`. Open `X.Y.Z-rc.1` when product work starts; each candidate product/test/Unreleased revision bumps RC and build together. Apple marketing version stays numeric; About/panel show the RC label. Keep notes under Unreleased and public README downloads on the shipped version. On authorized ship, clear candidate to 0, increment build, promote dated notes and update the full relevant README.

Ship tags must be **signed** via `Scripts/release/sign-tag.sh vX.Y.Z` (verify, then `--push`). Uses the GitHub-registered SSH signing key and a temp public-key allowlist; never Forgejo/auth-only keys, never global git config for one-shot ships. Do not retag unless the user explicitly asks.

After bumping version, run `python3 ~/dev/scripts/update-dev-index.py` to refresh `~/dev/INDEX.md` if that script exists.


### UI prototypes

Before changing UI, use the corresponding window/element baseline and create an experiment copy. After the change is approved, implemented and verified, update that baseline to match the app. See `docs/agents/ui-prototypes.md` for the catalog, coverage and promotion workflow.
