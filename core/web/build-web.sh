#!/usr/bin/env bash
# Build the World of Cake web target: build/web/woc.js, a plain-JS bundle
# (no OpenFL) exposing WoC.Gbloink, WoC.KDiagram, WoC.TimeSlider and the
# Canvas2D panel host WoC.Panel. Consumers (e.g. the wocstrudel integration)
# copy build/web/woc.js. Try the panels in a browser: core/web/play.html.
#
#   core/web/build-web.sh               # generate web layouts, build, smoke test
#   core/web/build-web.sh --no-generate # reuse generated/web as it is
#   core/web/build-web.sh --no-test
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

APPS=(gbloink kdiagram timeslider)
GENERATE=true
TEST=true
for arg in "$@"; do
    case "$arg" in
        --no-generate) GENERATE=false ;;
        --no-test) TEST=false ;;
        -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
        *) echo "build-web.sh: unknown option $arg" >&2; exit 1 ;;
    esac
done

if $GENERATE; then
    for app in "${APPS[@]}"; do
        echo "==> Generate $app (web target)"
        ./generate.sh "$app" web
    done
fi

echo "==> Haxe → build/web/woc.js"
mkdir -p build/web
haxe core/web/woc-web.hxml
ls -l build/web/woc.js

if $TEST; then
    echo "==> Smoke test (node)"
    node core/web/test/smoke.cjs build/web/woc.js
fi
