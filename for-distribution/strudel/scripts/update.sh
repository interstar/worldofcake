#!/usr/bin/env bash
# Move upstream.lock to newer upstream commits. Then run scripts/build.sh (or dev.sh) to try
# it; keep the new lock only if it works.
#
#   scripts/update.sh                 # latest Strudel main and latest GoldenPond main
#   scripts/update.sh <sha-or-ref>    # a specific Strudel commit, and latest GoldenPond main
#   scripts/update.sh --goldenpond    # only GoldenPond (latest main); Strudel stays as locked
#
# GOLDENPOND_REF (default main) picks the GoldenPond branch. The GoldenPond commit must be
# pushed: builds fetch it from GOLDENPOND_URL.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

ONLY_GOLDENPOND=false
REF=main
case "${1:-}" in
  --goldenpond) ONLY_GOLDENPOND=true ;;
  "") ;;
  *) REF="$1" ;;
esac

if $ONLY_GOLDENPOND; then
  SHA="$(lock_get STRUDEL_SHA)"
  STRUDEL_URL="$(lock_get STRUDEL_URL)"
else
  if [[ ! -d "$STRUDEL_DIR/.git" ]]; then
    step "Clone Strudel ($STRUDEL_URL)"
    git clone "$STRUDEL_URL" "$STRUDEL_DIR"
  fi
  step "Fetch Strudel"
  git -C "$STRUDEL_DIR" fetch --quiet origin
  SHA="$(git -C "$STRUDEL_DIR" rev-parse --verify "origin/$REF" 2>/dev/null || git -C "$STRUDEL_DIR" rev-parse --verify "$REF")"
fi

GOLDENPOND_URL="$(grep -E '^GOLDENPOND_URL=' "$LOCK_FILE" 2>/dev/null | tail -1 | cut -d= -f2-)" || true
GOLDENPOND_URL="${GOLDENPOND_URL:-$GOLDENPOND_URL_DEFAULT}"
step "Latest GoldenPond ${GOLDENPOND_REF:-main} ($GOLDENPOND_URL)"
GP_SHA="$(git ls-remote "$GOLDENPOND_URL" "refs/heads/${GOLDENPOND_REF:-main}" | cut -f1)"
[[ -n "$GP_SHA" ]] || die "no branch ${GOLDENPOND_REF:-main} at $GOLDENPOND_URL"

cat > "$LOCK_FILE" <<LOCK
# Upstream versions this integration builds. Written by scripts/update.sh.
# STRUDEL_SHA is the Strudel commit scripts/prepare.sh checks out. GOLDENPOND_SHA is the
# GoldenPond commit it fetches into a temporary folder. World of Cake is this repo.
STRUDEL_URL=$STRUDEL_URL
STRUDEL_SHA=$SHA
GOLDENPOND_URL=$GOLDENPOND_URL
GOLDENPOND_SHA=$GP_SHA
UPDATED=$(date -u +%Y-%m-%dT%H:%M:%SZ)
LOCK

echo
cat "$LOCK_FILE"
echo
echo "Next: scripts/build.sh (static site) or scripts/dev.sh (dev server)."
