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
APPS=(gbloink kdiagram tileland timeslider zewp)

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
rm -rf build generated derivatives/openfl/Export website/site

step "Generate every app for every target"
"$ROOT/generate.sh" all all

step "Verify generated outputs and Rack sources"
"$ROOT/generate.sh" all all --check

step "Run native C++ unit tests"
mkdir -p build/tests
for test in bridge/native/tests/*_test.cpp; do
    name="$(basename "$test" .cpp)"
    echo "--- $name ---"
    g++ -std=c++17 -I bridge/native -I generated/rack/native "$test" -o "build/tests/$name"
    "build/tests/$name"
done

step "Run Haxe headless tests (interpreter)"
for suite in hxml/tests/*.hxml; do
    grep -q '^[[:space:]]*--interp' "$suite" || continue
    echo "--- $(basename "$suite") ---"
    haxe "$suite"
done

step "Run Haxe headless tests (native)"
for suite in hxml/tests/*.hxml; do
    out="$(hxml_value "$suite" -cpp)"
    [[ -n "$out" ]] || continue
    echo "--- $(basename "$suite") ---"
    haxe "$suite"
    # hxcpp names the executable after the main class.
    main="$(hxml_value "$suite" -main)"
    "$out/${main##*.}"
done

step "Build OpenFL Neko apps"
for app in "${APPS[@]}"; do
    echo "--- $app ---"
    haxelib run lime build "derivatives/openfl/project-$app.xml" neko
done

step "Build web previews"
python3 "$ROOT/website/make.py"

step "Clean Rack artifacts"
"$ROOT/derivatives/vcvrack/build_all.sh" clean

step "Build, package, and install Rack modules"
"$ROOT/derivatives/vcvrack/install_linux_local.sh"

step "Complete"
