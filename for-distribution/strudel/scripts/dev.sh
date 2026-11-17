#!/usr/bin/env bash
# Prepare the combined tree and run Strudel's dev server (website, hot reload).
# Edits must go in woc4strudel/ (or GoldenPond / WoC); re-run this to re-apply
# them, since ./strudel is rebuilt from scratch.
#
#   scripts/dev.sh [--skip-haxe]
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

"$WOCSTRUDEL/scripts/prepare.sh" "$@"

step "Strudel dev server"
cd "$STRUDEL_DIR/website" && exec pnpm dev
