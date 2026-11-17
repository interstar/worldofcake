# Anchored insertions into existing Strudel files, applied by scripts/prepare.sh
# after GoldenPond's patch. Sourced (uses STRUDEL_DIR and STRUDEL_EDIT from
# scripts/lib.sh). Rules: only insert, never replace a file; one anchor line
# that must occur exactly once; idempotent. A missing anchor stops the build:
# upstream Strudel changed and the insertion needs updating.
#
# New files live under woc4strudel/strudel/ and are copied, not inserted.

# REPL: load the World of Cake adapter so its functions are globals in the editor.
$STRUDEL_EDIT insert-before "$STRUDEL_DIR/website/src/repl/util.mjs" \
  "return evalScope(settingPatterns, ...modules);" \
  "  modules.push(import('./woc.mjs'));\n"

# REPL options: the driver that advances worlds (editPattern) and the start of
# each evaluation (wraps the existing beforeEval). The spread comes after
# `beforeEval: () => audioReady,` so it overrides it with the wrapped version.
$STRUDEL_EDIT insert-after "$STRUDEL_DIR/website/src/repl/useReplContext.jsx" \
  "import './Repl.css';" \
  "import { wocReplOptions } from './woc-core.mjs';"
$STRUDEL_EDIT insert-after "$STRUDEL_DIR/website/src/repl/useReplContext.jsx" \
  "beforeEval: () => audioReady," \
  "      ...wocReplOptions({ beforeEval: () => audioReady }),"

# The tile strip, under the editor (main REPL layout only).
$STRUDEL_EDIT insert-after "$STRUDEL_DIR/website/src/repl/components/ReplEditor.jsx" \
  "import { useSettings } from '@src/settings.mjs';" \
  "import WocStrip from '@src/repl/WocStrip.jsx';"
$STRUDEL_EDIT insert-before "$STRUDEL_DIR/website/src/repl/components/ReplEditor.jsx" \
  "<UserFacingErrorMessage error={error} />" \
  "      <WocStrip />"

# First visit: a popup saying this is a modified Strudel, by whom, and where its source is
# (AGPL 5a, 13). Main REPL layout only, so pages that embed the REPL in an iframe don't get it.
$STRUDEL_EDIT insert-after "$STRUDEL_DIR/website/src/repl/components/ReplEditor.jsx" \
  "import { useSettings } from '@src/settings.mjs';" \
  "import WocWelcome from '@src/repl/WocWelcome.jsx';"
$STRUDEL_EDIT insert-before "$STRUDEL_DIR/website/src/repl/components/ReplEditor.jsx" \
  "<UserFacingErrorMessage error={error} />" \
  "      <WocWelcome />"

# Welcome tab: say this is a modified Strudel and where its source is (AGPL 5a, 13).
$STRUDEL_EDIT insert-after "$STRUDEL_DIR/website/src/repl/components/panel/WelcomeTab.jsx" \
  "import { useSettings } from '@src/settings.mjs';" \
  "import WocAbout from '@src/repl/WocAbout.jsx';"
$STRUDEL_EDIT insert-before "$STRUDEL_DIR/website/src/repl/components/panel/WelcomeTab.jsx" \
  "<h3>about</h3>" \
  "      <WocAbout />"
