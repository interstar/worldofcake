#!/usr/bin/env bash
# Prepare the combined tree and build the static site (ready to rsync).
#
#   scripts/build.sh [--skip-haxe] [--site-url URL] [--base-path /path] [--out DIR]
#
# --base-path: the URL path the site is served under (e.g. /apps/strudel); omit for a
#   domain root. --site-url: the site's root URL, without the path. --out: where the
#   static site goes (default ./dist). A site that mounts wocstrudel builds into its own
#   --out, so ./dist stays the root build.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

PREPARE_ARGS=()
SITE_URL="${SITE_URL:-}"
BASE_PATH="${BASE_PATH:-}"
DIST="$WOCSTRUDEL/dist"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --skip-haxe) PREPARE_ARGS+=("$1"); shift ;;
    --site-url) SITE_URL="$2"; shift 2 ;;
    --base-path) BASE_PATH="$2"; shift 2 ;;
    --out) DIST="$2"; shift 2 ;;
    *) die "unknown option $1" ;;
  esac
done
if [[ -n "$BASE_PATH" ]]; then
  [[ "$BASE_PATH" == /* ]] || BASE_PATH="/$BASE_PATH"
  BASE_PATH="${BASE_PATH%/}"
fi
mkdir -p "$(dirname "$DIST")"
DIST="$(cd "$(dirname "$DIST")" && pwd)/$(basename "$DIST")"

"$WOCSTRUDEL/scripts/prepare.sh" "${PREPARE_ARGS[@]}"

# Strudel's website/astro.config.mjs reads STRUDEL_BASE (default "/") and STRUDEL_SITE
# (default https://strudel.cc/). Unset variables keep Strudel's defaults.
BUILD_ENV=()
[[ -n "$BASE_PATH" ]] && BUILD_ENV+=("STRUDEL_BASE=$BASE_PATH/")
[[ -n "$SITE_URL" ]] && BUILD_ENV+=("STRUDEL_SITE=$SITE_URL")
step "Build Strudel website (base ${BASE_PATH:-/}${SITE_URL:+, site $SITE_URL})"
(cd "$STRUDEL_DIR" && env "${BUILD_ENV[@]}" pnpm run build)

rm -rf "$DIST"
cp -a "$STRUDEL_DIR/website/dist" "$DIST"
step "Static site in $DIST"
