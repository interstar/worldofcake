#!/usr/bin/env bash
# Move upstream.lock to the latest upstream Strudel commit, and record which
# GoldenPond version was present. Then run scripts/build.sh
# (or dev.sh) to try it; keep the new lock only if it works.
#
#   scripts/update.sh                 # latest Strudel main
#   scripts/update.sh <sha-or-ref>    # a specific Strudel commit
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

REF="${1:-main}"

if [[ ! -d "$STRUDEL_DIR/.git" ]]; then
  step "Clone Strudel ($STRUDEL_URL)"
  git clone "$STRUDEL_URL" "$STRUDEL_DIR"
fi

step "Fetch Strudel"
git -C "$STRUDEL_DIR" fetch --quiet origin
SHA="$(git -C "$STRUDEL_DIR" rev-parse --verify "origin/$REF" 2>/dev/null || git -C "$STRUDEL_DIR" rev-parse --verify "$REF")"

cat > "$LOCK_FILE" <<EOF
# Upstream versions this integration builds. Written by scripts/update.sh.
# STRUDEL_SHA is what scripts/build.sh checks out. GOLDENPOND_SEEN records which
# GoldenPond version was present when the lock was updated (builds use the working
# tree in GOLDENPOND_ROOT; "+dirty" = uncommitted changes). WoC is this repo.
STRUDEL_URL=$STRUDEL_URL
STRUDEL_SHA=$SHA
GOLDENPOND_SEEN=$(tree_version "$GOLDENPOND_DIR")
UPDATED=$(date -u +%Y-%m-%dT%H:%M:%SZ)
EOF

echo
cat "$LOCK_FILE"
echo
echo "Strudel locked to $SHA ($(git -C "$STRUDEL_DIR" log -1 --format='%cs %s' "$SHA"))"
echo "Next: scripts/build.sh (static site) or scripts/dev.sh (dev server)."
