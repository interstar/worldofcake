#!/usr/bin/env bash
# Clean, regenerate, test, build, and install every World of Cake output on Linux, starting from a
# fresh clone: generated code, C++ and Haxe tests, OpenFL Neko apps, web previews and VCV Rack
# modules (built, packaged and installed into the local Rack plugin folder). The Linux counterpart
# of rebuild_all_windows.ps1; the JUCE plugins are Windows-only.
#
# Installed once beforehand (see docs/BUILD_INSTRUCTIONS.md, "Build everything"):
#   Java 11+, Haxe 4.3.x (with haxelib set up) and Neko, g++, make, curl, unzip, jq, zstd, tar,
#   xxd, Python 3.
# Fetched by the scripts when missing: hxcpp/lime/openfl haxelibs, the Rack SDK.
#
# Not covered: anything that needs a development checkout outside this repository. Layla is not
# needed (the generator is the vendored JAR); Goldenpond, which needs its own library checkout, is
# skipped (WOC_GOLDENPOND=off).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
export WOC_GOLDENPOND=off
# The apps come from their manifests (core/scripts/apps.sh): stable ones; WOC_INCUBATING=1 adds
# the incubating ones.
WOC_ROOT="$ROOT"
source "$ROOT/core/scripts/apps.sh"
mapfile -t APPS < <(woc_apps all)
mapfile -t OPENFL_APPS < <(woc_apps openfl)
# Every Haxe test suite: core's, then each included app's ("suite|app").
SUITES=()
for suite in core/test/*.hxml; do SUITES+=("$suite|"); done
for app in "${APPS[@]}"; do
    for suite in "apps/$app/test/"*.hxml; do [[ -f "$suite" ]] && SUITES+=("$suite|$app"); done
done
# Run haxe on a "suite|app" entry, with the classpaths the app's requirements bring.
haxe_suite() {
    local suite="${1%|*}" app="${1#*|}"
    # shellcheck disable=SC2046
    haxe "$suite" $( [[ -n "$app" ]] && woc_app_haxe_args "$app" )
}

step() {
    printf '\n=== %s ===\n' "$1"
}

# The value following FLAG in an hxml file.
hxml_value() {
    sed -n "s/^[[:space:]]*$2[[:space:]]\+\([^[:space:]]\+\).*/\1/p" "$1" | head -n 1
}

step "Check prerequisites"
missing=()
for tool in java haxe haxelib neko g++ make curl unzip jq zstd tar xxd sha256sum python3; do
    command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
done
if [[ ${#missing[@]} -gt 0 ]]; then
    echo "Missing prerequisites (not on PATH): ${missing[*]}" >&2
    exit 1
fi

step "Haxe libraries"
# Pinned to the verified toolchain; installed if absent (a fresh install becomes the current version).
for lib in hxcpp:4.3.2 lime:8.1.3 openfl:9.3.4; do
    name="${lib%%:*}"
    version="${lib##*:}"
    if ! haxelib list "$name" 2>/dev/null | grep -qF "$version"; then
        haxelib install "$name" "$version" --always
    fi
    if ! haxelib list "$name" 2>/dev/null | grep -qF "[$version]"; then
        echo "warning: $name $version is installed but not current; run: haxelib set $name $version" >&2
    fi
done

step "Clean generated and build outputs"
rm -rf build generated apps/*/openfl/Export website/site
woc_load_apps

step "Generate every app for every target"
"$ROOT/generate.sh" all all

step "Verify generated outputs and Rack sources"
"$ROOT/generate.sh" all all --check

step "Run native C++ unit tests"
mkdir -p build/tests
# Core's, then each app's (apps/<app>/test/native/*_test.cpp; generated code needs no requirement).
NATIVE_TESTS=(core/test/native/*_test.cpp)
for app in $(woc_apps all --ignore-requirements); do
    for test in "apps/$app/test/native/"*_test.cpp; do [[ -f "$test" ]] && NATIVE_TESTS+=("$test"); done
done
for test in "${NATIVE_TESTS[@]}"; do
    name="$(basename "$test" .cpp)"
    app_native="$(dirname "$test")/../../native"
    echo "--- $name ---"
    g++ -std=c++17 -I core/native -I generated/rack/native -I "$app_native" "$test" -o "build/tests/$name"
    "build/tests/$name"
done

step "Run Haxe headless tests (interpreter)"
for entry in "${SUITES[@]}"; do
    suite="${entry%|*}"
    grep -q '^[[:space:]]*--interp' "$suite" || continue
    echo "--- $(basename "$suite") ---"
    haxe_suite "$entry"
done

step "Run Haxe headless tests (native)"
for entry in "${SUITES[@]}"; do
    suite="${entry%|*}"
    out="$(hxml_value "$suite" -cpp)"
    [[ -n "$out" ]] || continue
    echo "--- $(basename "$suite") ---"
    haxe_suite "$entry"
    # hxcpp names the executable after the main class.
    main="$(hxml_value "$suite" -main)"
    "$out/${main##*.}"
done

step "Build OpenFL Neko apps"
for app in "${OPENFL_APPS[@]}"; do
    echo "--- $app ---"
    haxelib run lime build "apps/$app/openfl/project.xml" neko
done

step "Build web previews"
python3 "$ROOT/website/make.py"

step "Clean Rack artifacts"
"$ROOT/core/rack/build_all.sh" clean

step "Build, package, and install Rack modules"
"$ROOT/core/rack/install_linux_local.sh"

step "Complete"
