# Verify, document, and promote

Type: task
Status: open
Blocked by: 04
Branch: feat/codex-quota-utilization-cursor
Spec: [../spec.md](../spec.md) §7 step 5, §8

## Goal

Run acceptance checks, update product/architecture/Codex contracts with dated evidence, promote the dropdown baseline, and complete the RC/ship workflow when authorized.

## Scope

- `make test` plus Do → Expect on seeded PreviewApp for §8
- Update `docs/pr.md`, `docs/tech-specs.md`, `docs/codex-quota.md`
- Promote dropdown baseline per `docs/agents/ui-prototypes.md` after visual approval
- RC bumps per candidate revision; signed ship only when authorized

## Acceptance

All §8 checks pass with verification evidence recorded in the contracts.

## Comments

- `make test` green on 0.25.0-rc.1 (build 101). Contracts updated with 2026-11-25 decisions.
- Remaining: seeded PreviewApp Do→Expect (§8), visual baseline promotion after approval, ship only when authorized. Continuous/calendar plots still gated on billing dates.
