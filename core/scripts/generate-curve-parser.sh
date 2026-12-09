#!/usr/bin/env bash
# Regenerates core/haxe/worldofcake/curve/CurveExprParser.hx from core/grammar/curve.peg.
# The generated parser is committed, so building WoC doesn't need this; run it only after
# changing the grammar. Needs a haxtraparse checkout
# and the Clojure CLI. Usage: HAXTRAPARSE=/path/to/haxtraparse core/scripts/generate-curve-parser.sh
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
: "${HAXTRAPARSE:?Set HAXTRAPARSE to the haxtraparse checkout}"
OUT="$ROOT/core/haxe/worldofcake/curve/CurveExprParser.hx"
mkdir -p "$(dirname "$OUT")"
cd "$HAXTRAPARSE"
clj -M:run "$ROOT/core/grammar/curve.peg" -c CurveExprParser -p worldofcake.curve -o "$OUT" -f peg
echo "Wrote $OUT"
