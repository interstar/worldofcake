# Which apps a build includes, from the app manifests (apps/<app>/manifest.edn). Sourced by the
# build scripts, so that none of them names an app:
#
#   source "$ROOT/core/scripts/apps.sh"
#   for app in $(woc_apps rack); do ...; done
#
# woc_apps TARGET lists the apps with that target that this build includes: stable apps, plus
# incubating ones when WOC_INCUBATING=1, leaving out (with a note on stderr) any whose
# requirements are missing. woc_apps all lists them whatever their targets.
#
# Requirements an app can declare (:requires in its manifest):
#   goldenpond  a GoldenPond checkout: $GOLDENPOND_ROOT (default ../goldenpond/goldenpond beside
#               this repo) containing current/haxe/src/goldenpond. WOC_GOLDENPOND=off turns it off.
#
# The lists come from generated/apps/apps.sh, which the generator writes from the manifests; it is
# rewritten here whenever a manifest is newer.

WOC_ROOT="${WOC_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
WOC_APPS_FILE="$WOC_ROOT/generated/apps/apps.sh"
WOC_JAR="${WOC_JAR:-$WOC_ROOT/vendor/layla/worldofcake-laylagen.jar}"

# Write generated/apps/ from the manifests (fails, listing every problem, if one is wrong).
woc_generate_apps() {
    java -cp "$WOC_JAR" clojure.main -m worldofcake.laylagen.apps --root "$WOC_ROOT" >/dev/null || return 1
    # Unchanged output isn't rewritten; mark it current so the next check doesn't run Java again.
    touch "$WOC_ROOT"/generated/apps/apps.*
}

woc_load_apps() {
    local stale=false manifest
    if [[ ! -f "$WOC_APPS_FILE" ]]; then
        stale=true
    else
        for manifest in "$WOC_ROOT"/apps/*/manifest.edn; do
            [[ "$manifest" -nt "$WOC_APPS_FILE" ]] && stale=true && break
        done
        # An app folder added or removed since.
        [[ "$WOC_ROOT/apps" -nt "$WOC_APPS_FILE" ]] && stale=true
    fi
    if $stale; then woc_generate_apps || return 1; fi
    # shellcheck source=/dev/null
    source "$WOC_APPS_FILE"
}

woc_app_value() { # woc_app_value FIELD APP
    local var="WOC_APP_${1}_${2}"
    echo "${!var:-}"
}

woc_app_has_target() { # woc_app_has_target APP TARGET
    [[ " $(woc_app_value TARGETS "$1") " == *" $2 "* ]]
}

woc_goldenpond_root() {
    echo "${GOLDENPOND_ROOT:-$WOC_ROOT/../goldenpond/goldenpond}"
}

woc_requirement_met() { # woc_requirement_met REQUIREMENT
    case "$1" in
        goldenpond)
            [[ "${WOC_GOLDENPOND:-}" != off && -d "$(woc_goldenpond_root)/current/haxe/src/goldenpond" ]] ;;
        *) return 1 ;;
    esac
}

# Extra haxe arguments a requirement brings (its classpath), for builds and tests of apps
# that need it.
woc_requirement_haxe_args() { # woc_requirement_haxe_args REQUIREMENT
    case "$1" in
        goldenpond) echo "-cp $(woc_goldenpond_root)/current/haxe/src/goldenpond" ;;
    esac
}

# The extra haxe arguments for APP's requirements (word-split them: paths have no spaces here).
woc_app_haxe_args() {
    local req
    for req in $(woc_app_value REQUIRES "$1"); do woc_requirement_haxe_args "$req"; done
}

# The requirements APP lacks, space separated (empty when it can be built).
woc_app_missing() {
    local req missing=()
    for req in $(woc_app_value REQUIRES "$1"); do
        woc_requirement_met "$req" || missing+=("$req")
    done
    echo "${missing[*]}"
}

# woc_apps TARGET|all [--ignore-requirements]: the second form includes apps whose requirements
# are missing (generating an app's code needs none of them; building it does).
woc_apps() {
    local target="$1" ignore="${2:-}" app missing
    for app in "${WOC_ALL_APPS[@]}"; do
        [[ "$target" == all ]] || woc_app_has_target "$app" "$target" || continue
        if [[ "$(woc_app_value STATUS "$app")" == incubating && "${WOC_INCUBATING:-}" != 1 ]]; then
            continue
        fi
        if [[ "$ignore" == --ignore-requirements ]]; then echo "$app"; continue; fi
        missing="$(woc_app_missing "$app")"
        if [[ -n "$missing" ]]; then
            echo "Skipping $app: needs $missing (see core/scripts/apps.sh)" >&2
            continue
        fi
        echo "$app"
    done
}

# Is APP a known app (it has a manifest)?
woc_is_app() {
    [[ " ${WOC_ALL_APPS[*]} " == *" $1 "* ]]
}

woc_load_apps
