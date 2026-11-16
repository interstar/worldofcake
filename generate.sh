#!/usr/bin/env bash
# Generate every app's code for each of its targets with the bundled generator JAR (Java 11+ only).
# The apps and their targets come from the app manifests (apps/<app>/manifest.edn, see
# core/scripts/apps.sh): "all" is every stable app (incubating ones too with WOC_INCUBATING=1),
# including those whose requirements are missing, since generating needs none of them. An app
# named explicitly is generated whatever its status. Each app's app.edn plus <target>.edn/.layla overlays are generated
# per target. See docs/APP_TARGETS.md and docs/BUILD_INSTRUCTIONS.md.
#
#   ./generate.sh [app|all] [openfl|juce|rack|web|all] [--check]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
JAR="$ROOT/vendor/layla/worldofcake-laylagen.jar"

APP="all"
TARGET="all"
CHECK=()
positional=()
for arg in "$@"; do
    if [[ "$arg" == "--check" ]]; then CHECK=(--check); else positional+=("$arg"); fi
done
[[ ${#positional[@]} -ge 1 ]] && APP="${positional[0]}"
[[ ${#positional[@]} -ge 2 ]] && TARGET="${positional[1]}"

if [[ ! -f "$JAR" ]]; then
    echo "Missing bundled generator JAR: $JAR" >&2
    echo "Restore it from git (it is committed under vendor/layla)." >&2
    exit 1
fi

# The app list (generated/apps/) is itself generated from the manifests; --check verifies it too.
WOC_ROOT="$ROOT" WOC_JAR="$JAR"
source "$ROOT/core/scripts/apps.sh"
if [[ ${#CHECK[@]} -gt 0 ]]; then
    java -cp "$JAR" clojure.main -m worldofcake.laylagen.apps --root "$ROOT" --check >/dev/null
fi

if [[ "$APP" == "all" ]]; then
    mapfile -t apps < <(woc_apps all --ignore-requirements)
else
    woc_is_app "$APP" || { echo "Unknown app '$APP' (no apps/$APP/manifest.edn)" >&2; exit 1; }
    apps=("$APP")
fi
case "$TARGET" in
    all) targets=(openfl juce rack web) ;;
    openfl|juce|rack|web) targets=("$TARGET") ;;
    *) echo "Unknown target '$TARGET'" >&2; exit 1 ;;
esac

generator() {
    local main="$1"; shift
    java -cp "$JAR" clojure.main -m "$main" "$@"
}

for app in "${apps[@]}"; do
    app_dir="$ROOT/apps/$app"
    for target in "${targets[@]}"; do
        # Only the targets the app's manifest lists.
        woc_app_has_target "$app" "$target" || continue
        # Each target has its own tree; its builds see only that tree.
        HAXE_OUT="$ROOT/generated/$target/haxe"
        NATIVE="$ROOT/generated/$target/native"
        if [[ ${#CHECK[@]} -eq 0 ]]; then
            # Start this app's part of the tree afresh, so files a target no longer generates do not linger.
            rm -rf "$HAXE_OUT/generated/$app" "$NATIVE/worldofcake/generated/$app" \
                   "$NATIVE/worldofcake/generated/juce/$app" "$NATIVE/worldofcake/generated/rack/$app"
        fi

        # The app's code: control IDs, metadata and model data, plus layout constants and composition
        # for targets this generator draws (Rack's rack.edn says :generate-views false). The target
        # also names the build: JUCE and Rack get generated/<target>/haxe/<app>.hxml.
        generator worldofcake.laylagen.main --app "$app_dir" --target "$target" \
            --output "$HAXE_OUT" --native-output "$NATIVE" "${CHECK[@]}"

        if [[ "$target" == "rack" ]]; then
            module_dir="$ROOT/apps/$app/rack"
            from=(--app "$app_dir" --target rack)
            layout_from=("${from[@]}")
            generator worldofcake.laylagen.rack-metadata-generate "${from[@]}" --output "$NATIVE" "${CHECK[@]}"
            generator worldofcake.laylagen.rack-layout-generate "${layout_from[@]}" \
                --output "$module_dir" --native-output "$NATIVE" "${CHECK[@]}"
            if [[ ${#CHECK[@]} -gt 0 ]]; then
                # A visual-only app declares neither `:outputs` nor a `:patch-bay`;
                # there is nothing for the Rack metadata check to validate, so skip it.
                has_outputs=false
                grep -q ':outputs' "$app_dir/app.edn" && has_outputs=true
                grep -q ':patch-bay' "$app_dir/rack.edn" && has_outputs=true
                if $has_outputs; then
                    generator worldofcake.laylagen.rack-metadata-check "${from[@]}" \
                        --module-dir "$module_dir" --generated-root "$NATIVE"
                fi
            fi
        fi
    done
done
