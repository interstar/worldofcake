# Shared settings for the Strudel distribution scripts. Sourced, not run.
#
# This folder is World of Cake's Strudel distribution (for-distribution/strudel in the WoC
# repo). It builds WoC from this same checkout.
#
# Sources (override with environment variables):
#   STRUDEL_URL      upstream Strudel git repo
#   GOLDENPOND_ROOT  GoldenPond checkout (the repo root containing current/haxe), as for the
#                    rest of WoC; default ../goldenpond/goldenpond beside the WoC checkout.
#                    GOLDENPOND_DIR is accepted too.
# GoldenPond defaults to the local working tree, so uncommitted work is picked up. Point it
# at a clean clone to build a published commit.

WOCSTRUDEL="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WOC_DIR="$(cd "$WOCSTRUDEL/../.." && pwd)"

STRUDEL_URL="${STRUDEL_URL:-https://codeberg.org/uzu/strudel.git}"
GOLDENPOND_DIR="${GOLDENPOND_ROOT:-${GOLDENPOND_DIR:-$(cd "$WOC_DIR/.." && pwd)/goldenpond/goldenpond}}"

STRUDEL_DIR="$WOCSTRUDEL/strudel"          # generated working tree; never edit by hand
LOCK_FILE="$WOCSTRUDEL/upstream.lock"
MASTERS="$WOCSTRUDEL/woc4strudel"           # our files, mirrored onto the Strudel tree

GP_HAXE="$GOLDENPOND_DIR/current/haxe"
GP4STRUDEL="$GP_HAXE/for-distribution/strudel/gp4strudel"
STRUDEL_EDIT="python3 $GP4STRUDEL/strudel_patch.py"

REPL_DIR="$STRUDEL_DIR/website/src/repl"

die() { echo "wocstrudel: error: $*" >&2; exit 1; }
step() { echo; echo "==> $*"; }

# Read KEY from upstream.lock (KEY=value lines).
lock_get() {
  [[ -f "$LOCK_FILE" ]] || die "missing $LOCK_FILE — run scripts/update.sh first"
  local v
  v="$(grep -E "^$1=" "$LOCK_FILE" | tail -1 | cut -d= -f2-)"
  [[ -n "$v" ]] || die "$1 not set in $LOCK_FILE"
  echo "$v"
}

# "SHA" or "SHA+dirty" for a local git working tree.
tree_version() {
  local dir="$1" sha dirty=""
  sha="$(git -C "$dir" rev-parse HEAD 2>/dev/null)" || { echo "not-a-git-repo"; return; }
  [[ -n "$(git -C "$dir" status --porcelain 2>/dev/null)" ]] && dirty="+dirty"
  echo "$sha$dirty"
}

pnpm_or_die() {
  command -v pnpm >/dev/null 2>&1 || die "pnpm not found (Strudel uses pnpm workspaces)"
}
