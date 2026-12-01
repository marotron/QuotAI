#!/usr/bin/env bash
# Read-only: sample recent macos-15 job queue waits (created_at → started_at)
# via GitHub Actions API. Prints p50/p90 and a one-line actions vs local tip.
#
# Usage: Scripts/release/queue-wait.sh [sample_size]
# Requires: gh auth with actions:read (or repo) on this repository.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

SAMPLE="${1:-30}"
if ! [[ "$SAMPLE" =~ ^[1-9][0-9]*$ ]]; then
  echo "error: sample_size must be a positive integer" >&2
  exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
  echo "error: gh CLI required" >&2
  exit 1
fi

OWNER_REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

iso_to_epoch() {
  local iso="$1"
  if date -u -j -f "%Y-%m-%dT%H:%M:%SZ" "$iso" "+%s" 2>/dev/null; then
    return 0
  fi
  date -u -d "$iso" "+%s" 2>/dev/null || true
}

page=1
collected=0
while (( collected < SAMPLE && page <= 5 )); do
  run_ids="$(
    gh api \
      "repos/${OWNER_REPO}/actions/runs?per_page=20&page=${page}" \
      --jq '.workflow_runs[] | select(.status != "queued") | .id'
  )"
  if [[ -z "$run_ids" ]]; then
    break
  fi

  while IFS= read -r run_id; do
    [[ -z "$run_id" ]] && continue
    rows="$(
      gh api "repos/${OWNER_REPO}/actions/runs/${run_id}/jobs" --jq '
        .jobs[]
        | select((.labels // []) | index("macos-15"))
        | select(.started_at != null and .started_at != "" and .created_at != null)
        | [.created_at, .started_at] | @tsv
      ' 2>/dev/null || true
    )"
    [[ -z "$rows" ]] && continue

    while IFS=$'\t' read -r created started; do
      [[ -z "${created:-}" || -z "${started:-}" ]] && continue
      created_s="$(iso_to_epoch "$created")"
      started_s="$(iso_to_epoch "$started")"
      [[ -z "${created_s:-}" || -z "${started_s:-}" ]] && continue
      wait=$((started_s - created_s))
      (( wait < 0 )) && wait=0
      echo "$wait" >>"$tmp"
      collected=$((collected + 1))
      if (( collected >= SAMPLE )); then
        break 2
      fi
    done <<<"$rows"
  done <<<"$run_ids"
  page=$((page + 1))
done

if [[ ! -s "$tmp" ]]; then
  echo "No recent macos-15 jobs with started_at found for ${OWNER_REPO}."
  echo "recommend: actions (no wait sample)"
  exit 0
fi

sorted="$(sort -n "$tmp")"
n="$(wc -l <"$tmp" | tr -d ' ')"

percentile() {
  local p="$1"
  local idx
  idx="$(awk -v n="$n" -v p="$p" 'BEGIN {
    i = int((p / 100.0) * (n - 1) + 0.5)
    if (i < 0) i = 0
    if (i > n - 1) i = n - 1
    print i + 1
  }')"
  echo "$sorted" | sed -n "${idx}p"
}

p50="$(percentile 50)"
p90="$(percentile 90)"

fmt() {
  local s="$1"
  if (( s >= 3600 )); then
    printf "%dh%02dm" $((s / 3600)) $(((s % 3600) / 60))
  elif (( s >= 60 )); then
    printf "%dm%02ds" $((s / 60)) $((s % 60))
  else
    printf "%ds" "$s"
  fi
}

echo "macos-15 queue wait (created→started) for ${OWNER_REPO}"
echo "sample: ${n} recent jobs"
echo "p50: $(fmt "$p50") (${p50}s)"
echo "p90: $(fmt "$p90") (${p90}s)"

if (( p50 >= 900 || p90 >= 1800 )); then
  echo "recommend: local (recent waits high — cancel queued Release, then RELEASE_TAG=vX.Y.Z make release + notes + gh release create)"
else
  echo "recommend: actions (recent waits look fine for hosted Release)"
fi
