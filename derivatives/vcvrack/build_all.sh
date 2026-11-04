#!/usr/bin/env bash
# Build every VCV Rack module under derivatives/vcvrack/ (Linux).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
MODULES=(gbloink timeslider kdiagram tileland zewp galileo)
GOLDENPOND_ROOT="${GOLDENPOND_ROOT:-$ROOT/../../../goldenpond/goldenpond}"
# Goldenpond needs its own (external) library checkout; WOC_GOLDENPOND=off skips it.
if [[ "${WOC_GOLDENPOND:-}" != off && -d "$GOLDENPOND_ROOT/current/haxe/src/goldenpond" ]]; then
	MODULES+=(goldenpond)
else
	echo "Goldenpond source not found at $GOLDENPOND_ROOT; skipping Rack Goldenpond module."
fi
for name in "${MODULES[@]}"; do
	echo "=== $name ==="
	"$ROOT/build_module.sh" "$name" "$@"
done
