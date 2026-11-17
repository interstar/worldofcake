# Shared settings for the Strudel distribution scripts. Sourced, not run.
#
# This folder is World of Cake's Strudel distribution (for-distribution/strudel in the WoC
# repo). It builds WoC from this same checkout. GoldenPond is fetched by prepare.sh into a
# temporary folder at the commit in upstream.lock (GOLDENPOND_SHA), built and applied from
# there, and deleted afterwards: nothing needs to be installed or cloned by hand.
#
# Overrides (environment variables):
#   STRUDEL_URL      upstream Strudel git repo, for scripts/update.sh
#   GOLDENPOND_ROOT  use this GoldenPond checkout (the repo root containing current/haxe)
#                    instead of the pinned temporary clone, e.g. to try uncommitted
#                    GoldenPond work. A site built that way doesn't match the published
#                    source, so don't deploy it.

WOCSTRUDEL="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WOC_DIR="$(cd "$WOCSTRUDEL/../.." && pwd)"

STRUDEL_URL="${STRUDEL_URL:-https://codeberg.org/uzu/strudel.git}"
GOLDENPOND_URL_DEFAULT="https://github.com/interstar/golden-pond.git"

STRUDEL_DIR="$WOCSTRUDEL/strudel"          # generated working tree; never edit by hand
LOCK_FILE="$WOCSTRUDEL/upstream.lock"
MASTERS="$WOCSTRUDEL/woc4strudel"           # our files, mirrored onto the Strudel tree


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

# Set GOLDENPOND_DIR (and GP_HAXE, GP4STRUDEL, STRUDEL_EDIT, GOLDENPOND_VERSION): the
# GOLDENPOND_ROOT checkout if set, otherwise a fresh shallow clone of GOLDENPOND_URL at
# GOLDENPOND_SHA in a temporary folder, deleted when the calling script exits.
goldenpond_checkout() {
  if [[ -n "${GOLDENPOND_ROOT:-}" ]]; then
    GOLDENPOND_DIR="$(cd "$GOLDENPOND_ROOT" 2>/dev/null && pwd)" || die "GOLDENPOND_ROOT not found: $GOLDENPOND_ROOT"
    GOLDENPOND_VERSION="$(tree_version "$GOLDENPOND_DIR") (local GOLDENPOND_ROOT: don't deploy)"
  else
    local url sha
    url="$(lock_get GOLDENPOND_URL)"
    sha="$(lock_get GOLDENPOND_SHA)"
    GOLDENPOND_DIR="$(mktemp -d "${TMPDIR:-/tmp}/woc-goldenpond.XXXXXX")"
    # shellcheck disable=SC2064
    trap "rm -rf '$GOLDENPOND_DIR'" EXIT
    step "GoldenPond: fetch $sha into a temporary folder"
    git init --quiet "$GOLDENPOND_DIR"
    git -C "$GOLDENPOND_DIR" fetch --quiet --depth 1 "$url" "$sha" \
      || die "can't fetch GoldenPond $sha from $url (is it pushed?)"
    git -C "$GOLDENPOND_DIR" checkout --quiet --detach FETCH_HEAD
    GOLDENPOND_VERSION="$sha (from $url)"
  fi
  GP_HAXE="$GOLDENPOND_DIR/current/haxe"
  GP4STRUDEL="$GP_HAXE/for-distribution/strudel/gp4strudel"
  STRUDEL_EDIT="python3 $GP4STRUDEL/strudel_patch.py"
  [[ -d "$GP4STRUDEL" ]] || die "GoldenPond's gp4strudel not found at $GP4STRUDEL"
  # Our insertions use GoldenPond's strudel_patch.py, which older GoldenPond commits lack.
  [[ -f "$GP4STRUDEL/strudel_patch.py" ]] \
    || die "GoldenPond $GOLDENPOND_VERSION has no gp4strudel/strudel_patch.py; pin a newer commit (push GoldenPond, then scripts/update.sh --goldenpond)"
}
