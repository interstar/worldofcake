#!/usr/bin/env bash
# Assemble the combined Strudel tree in ./strudel from scratch:
#   1. clean Strudel checkout at the locked commit (+ pnpm install when needed)
#   2. GoldenPond: build goldenpond.js, apply gp4strudel/patch.sh
#   3. World of Cake: build the web bundle (core/web/build-web.sh), copy it in
#   4. our own files and insertions from woc4strudel/
# build.sh and dev.sh run this first. Re-running always starts from a clean tree.
#
#   scripts/prepare.sh [--skip-haxe]   # --skip-haxe: reuse existing goldenpond.js / woc.js builds
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

SKIP_HAXE=false
for arg in "$@"; do
  case "$arg" in
    --skip-haxe) SKIP_HAXE=true ;;
    *) die "unknown option $arg" ;;
  esac
done

pnpm_or_die
[[ -d "$GP4STRUDEL" ]] || die "GoldenPond's gp4strudel not found at $GP4STRUDEL (set GOLDENPOND_ROOT)"
[[ -f "$WOC_DIR/core/web/build-web.sh" ]] || die "World of Cake web target not found in $WOC_DIR"

SHA="$(lock_get STRUDEL_SHA)"

# 1. Clean Strudel at the locked commit.
if [[ ! -d "$STRUDEL_DIR/.git" ]]; then
  step "Clone Strudel ($STRUDEL_URL)"
  git clone "$STRUDEL_URL" "$STRUDEL_DIR"
fi
if ! git -C "$STRUDEL_DIR" cat-file -e "$SHA^{commit}" 2>/dev/null; then
  git -C "$STRUDEL_DIR" fetch --quiet origin
fi
step "Reset Strudel to $SHA"
git -C "$STRUDEL_DIR" checkout --quiet --force --detach "$SHA"
# Remove every change and untracked file from previous patching; keep ignored
# files (node_modules), which the patches never touch.
git -C "$STRUDEL_DIR" reset --quiet --hard
git -C "$STRUDEL_DIR" clean --quiet -fd

STAMP="$STRUDEL_DIR/node_modules/.wocstrudel-lock"
if [[ ! -f "$STAMP" ]] || ! cmp -s "$STAMP" "$STRUDEL_DIR/pnpm-lock.yaml"; then
  step "pnpm install"
  (cd "$STRUDEL_DIR" && pnpm install --frozen-lockfile)
  cp "$STRUDEL_DIR/pnpm-lock.yaml" "$STAMP"
fi

# 2. GoldenPond.
if ! $SKIP_HAXE || [[ ! -f "$GP_HAXE/out/js/goldenpond.js" ]]; then
  step "GoldenPond: haxe js-site.hxml → out/js/goldenpond.js"
  (cd "$GP_HAXE" && haxe js-site.hxml)
fi
step "GoldenPond: gp4strudel/patch.sh"
STRUDEL_ROOT="$STRUDEL_DIR" bash "$GP4STRUDEL/patch.sh"
cp "$GP_HAXE/out/js/goldenpond.js" "$REPL_DIR/goldenpond-runtime.js"

# 3. World of Cake web bundle.
if ! $SKIP_HAXE || [[ ! -f "$WOC_DIR/build/web/woc.js" ]]; then
  step "World of Cake: core/web/build-web.sh"
  "$WOC_DIR/core/web/build-web.sh"
fi
cp "$WOC_DIR/build/web/woc.js" "$REPL_DIR/woc-runtime.js"

# 4. Our files.
step "woc4strudel: copy files and apply insertions"
(cd "$MASTERS/strudel" && find . -type f) | while read -r rel; do
  rel="${rel#./}"
  mkdir -p "$(dirname "$STRUDEL_DIR/$rel")"
  cp "$MASTERS/strudel/$rel" "$STRUDEL_DIR/$rel"
  echo "  cp -> $rel"
done
# shellcheck source=../woc4strudel/patch-insertions.sh
source "$MASTERS/patch-insertions.sh"
# What WocAbout.jsx shows: the Strudel commit and the build date (AGPL 5a asks for a
# notice of modification with a relevant date).
printf "// Written by scripts/prepare.sh.\nexport const strudelCommit = '%s';\nexport const built = '%s';\n" \
  "$SHA" "$(date -u +%Y-%m-%d)" > "$REPL_DIR/woc-build-info.mjs"

step "Prepared $STRUDEL_DIR"
echo "  Strudel    $SHA"
echo "  GoldenPond $(tree_version "$GOLDENPOND_DIR")"
echo "  WoC        $(tree_version "$WOC_DIR")"
