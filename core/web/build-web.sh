#!/usr/bin/env bash
# Build the World of Cake web target: build/web/woc.js, a plain-JS bundle
# (no OpenFL) exposing a world class per app with a web target (WoC.Gbloink,
# WoC.KDiagram, ...: the apps' manifests say which, see core/scripts/apps.sh)
# and the Canvas2D panel host WoC.Panel. Consumers (e.g. the wocstrudel
# integration) copy build/web/woc.js. Try the panels: core/web/play.html.
#
#   core/web/build-web.sh               # generate web layouts, build, smoke test
#   core/web/build-web.sh --no-generate # reuse generated/web as it is
#   core/web/build-web.sh --no-test
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

WOC_ROOT="$ROOT"
source "$ROOT/core/scripts/apps.sh"
mapfile -t APPS < <(woc_apps web)
GENERATE=true
TEST=true
for arg in "$@"; do
    case "$arg" in
        --no-generate) GENERATE=false ;;
        --no-test) TEST=false ;;
        -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
        *) echo "build-web.sh: unknown option $arg" >&2; exit 1 ;;
    esac
done

if $GENERATE; then
    for app in "${APPS[@]}"; do
        echo "==> Generate $app (web target)"
        ./generate.sh "$app" web
    done
fi

# Each app's model and web classpaths, and its entry class.
APP_ARGS=()
for app in "${APPS[@]}"; do
    APP_ARGS+=(-cp "apps/$app/haxe" -cp "apps/$app/web/haxe" "$(woc_app_value WEB_CLASS "$app")")
done

echo "==> Haxe → build/web/woc.js (${APPS[*]})"
mkdir -p build/web
haxe core/web/woc-web.hxml "${APP_ARGS[@]}"
ls -l build/web/woc.js

if $TEST; then
    echo "==> Smoke tests (node): the bundle, then each app's own"
    node core/web/test/smoke.cjs build/web/woc.js
    for app in "${APPS[@]}"; do
        test="apps/$app/web/test/smoke.cjs"
        [[ -f "$test" ]] && node "$test" build/web/woc.js
    done
fi
