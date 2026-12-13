#!/usr/bin/env bash
# Sign a ship tag with the GitHub-registered SSH signing key, verify locally, optionally push.
# Never writes private keys; allowlist is public keys only in a temp file.
# Does not change global git config.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: Scripts/release/sign-tag.sh vX.Y.Z [--push]

  Signs an annotated tag with ~/.ssh/key_marotron (GitHub SSH signing key).
  Verifies via a one-shot gpg.ssh.allowedSignersFile (public key only).
  Pass --push only after verify succeeds and you intend to publish the tag.

Env overrides:
  QUOTAI_SSH_SIGNING_KEY   path to private key (default: ~/.ssh/key_marotron)
  QUOTAI_SSH_ALLOWED_ID    principals line identity (default: marotron@gmail.com)
EOF
}

if [[ $# -lt 1 ]] || [[ "${1:-}" == "-h" ]] || [[ "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

TAG="$1"
PUSH=0
if [[ "${2:-}" == "--push" ]]; then
  PUSH=1
elif [[ $# -gt 1 ]]; then
  echo "error: unknown argument: $2" >&2
  usage >&2
  exit 2
fi

if [[ ! "$TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "error: tag must be plain vX.Y.Z (got $TAG)" >&2
  exit 2
fi

KEY="${QUOTAI_SSH_SIGNING_KEY:-$HOME/.ssh/key_marotron}"
PUB="${KEY}.pub"
IDENTITY="${QUOTAI_SSH_ALLOWED_ID:-marotron@gmail.com}"
MSG="${TAG#v}"

if [[ ! -f "$KEY" ]]; then
  echo "error: signing key missing: $KEY" >&2
  exit 1
fi
if [[ ! -f "$PUB" ]]; then
  echo "error: public key missing: $PUB" >&2
  exit 1
fi

if git show-ref --verify --quiet "refs/tags/$TAG" && [[ "$PUSH" -eq 0 ]]; then
  echo "error: tag already exists locally: $TAG (delete only with explicit retag authorization)" >&2
  exit 1
fi

ALLOWED="$(mktemp)"
cleanup() { rm -f "$ALLOWED"; }
trap cleanup EXIT

# allowed_signers format: principals + public key material (never the private key)
printf '%s %s\n' "$IDENTITY" "$(cat "$PUB")" >"$ALLOWED"

if git show-ref --verify --quiet "refs/tags/$TAG"; then
  if [[ "$(git rev-parse "refs/tags/$TAG^{commit}")" != "$(git rev-parse HEAD)" ]]; then
    echo "error: $TAG points to a different commit. Check out the ship commit before pushing." >&2
    exit 1
  fi
else
  ssh-add --apple-use-keychain "$KEY" 2>/dev/null || true
  git -c gpg.format=ssh -c user.signingkey="$KEY" tag -s "$TAG" -m "$MSG"
fi
git -c gpg.ssh.allowedSignersFile="$ALLOWED" verify-tag "$TAG"
echo "verified: $TAG"

if [[ "$PUSH" -eq 1 ]]; then
  git push origin "$TAG"
  echo "pushed: origin $TAG"
else
  echo "not pushed (re-run with --push when ready)"
fi
