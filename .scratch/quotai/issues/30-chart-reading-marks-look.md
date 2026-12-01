# ISSUE — Improve pace chart reading mark look

Status: open  
GitHub: https://github.com/marotron/QuotAI/issues/69

## Summary

Reading marks (legend **Readings** chips / target discs on the quota stroke) work
but do not look good enough. Redesign the mid-line discs without changing end tip
markers, hover math, or spacing rules unless the new look requires it.

## Context

- Current: quota-colored plate + thin ring + solid core (`PaceHistoryChart` target
  disc; prototype `experiments/chart-reading-points/`).
- Related: marks are **hidden by default** as of 0.26.1-rc.1; look work is separate.

## Acceptance

- [ ] New reading-mark treatment approved against an experiment baseline
- [ ] End Icons/Labels tips unchanged unless explicitly included
- [ ] Readings legend chip still toggles mid-line marks only
