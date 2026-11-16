#!/usr/bin/env bash
# Build every VCV Rack module under apps/<app>/rack/ (Linux): the apps whose manifest lists the
# rack target (core/scripts/apps.sh: stable ones, incubating ones too with WOC_INCUBATING=1; an app
# whose requirements are missing, e.g. Goldenpond without its checkout, is skipped).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
WOC_ROOT="$(cd "$ROOT/../.." && pwd)"
source "$WOC_ROOT/core/scripts/apps.sh"
mapfile -t MODULES < <(woc_apps rack)
for name in "${MODULES[@]}"; do
	echo "=== $name ==="
	"$ROOT/build_module.sh" "$name" "$@"
done
