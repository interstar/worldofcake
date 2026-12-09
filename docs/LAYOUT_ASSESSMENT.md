# Codebase Layout Plan Assessment

> **Historical document.** It predates the November 2026 reorganisation, so its paths are the old ones (`Source/`, `bridge/`, `derivatives/`, `layouts/`, `hxml/tests/`). `CODEBASE_LAYOUT.md` §5 maps them to the current layout.

> Status: **reviewed and resolved**. Each issue and question below records what
> was done in `docs/CODEBASE_LAYOUT.md` in response.

## Assessment

The direction makes sense: grouping each app’s Haxe, native runner, target shells, and tests together should make app ownership easier to see. The plan is thorough about the main moves, but it is **not yet a complete, executable move plan**. Several gaps could leave files behind or break builds.

## Issues to resolve

1. **The generator’s classpaths are missing from the edit list.**
   → **Resolved.** §5 now lists the generator (`laylagen/src/worldofcake/laylagen/core.clj`,
   `hxml-files`) and the classpath change `["bridge/haxe" "Source" …]` →
   `["core/haxe" "apps/<app>/haxe" …]`. It is flagged as a content change belonging
   to commit 2.

2. **The build-path work is broader than §5 lists.**
   → **Resolved.** §5 now covers the top-level scripts and their specific references:
   `rebuild_all_linux.sh` / `rebuild_all_windows.ps1`, `build-headless.ps1`,
   `build-audio-tests.ps1`, `test-goldenpond-linux.sh`, `run-openfl-preview.ps1`,
   and `runapp`.

3. **Some existing tests and test support aren’t accounted for.**
   → **Resolved.** §4.3 now explicitly lists
   `test/native/GoldenpondRackStress.cpp`, `GOLDENPOND_RACK_STRESS.md`,
   `run-goldenpond-rack-stress.sh` → `apps/goldenpond/test/native/`, and
   `test/native/GbloinkHarness.cpp`, `GbloinkCollisionBridge.cpp` →
   `apps/gbloink/test/native/`.

4. **`quantumlab` has a destination but no move step.**
   → **Resolved.** §4.2 now includes `Source/quantumlab/**` →
   `apps/quantum/quantumlab/**`. Decision: quantumlab is app-specific and stays in
   the app; only genuinely shared code moves to `core/`.

5. **The SDK cache plan conflicts with removing `derivatives/`.**
   → **Resolved.** SDK caches move to `cache/` (gitignored); `derivatives/` is
   removed entirely. `vendor/` stays committed-only. `.gitignore` now has `/cache/`.

6. **The plan’s claimed symmetry needs qualification.**
   → **Resolved.** §3 states symmetry is by *key*, not by size: `native/` is C++-only,
   all Haxe (including the bridge harness) lives under `haxe/`, and `core/openfl/`
   being sparse today is expected.

7. **The step-by-step commands need a few fixes before they can be handed off.**
   → **Resolved.** The renames are scripted in `reorganise-codebase.sh`; Phase 7 now
   has concrete commands (e.g. `haxe apps/gbloink/test/test-gbloink-headless.hxml`,
   `./core/rack/build_all.sh`, `lime build apps/gbloink/openfl/project.xml neko`).

8. **The phase and commit wording is inconsistent.**
   → **Resolved.** Three commits, stated once: commit 1 = Phases 1–5 (pure renames),
   commit 2 = build-path/generator edits, commit 3 = harness package rename.

## Questions about intent

- **Should the Goldenpond Rack stress test, its runner script, and its documentation move into `apps/goldenpond/test/native/`?**
  → **Yes.** App-specific, so it moves with the app (§4.3).

- **Should the Rack and JUCE SDK caches stay under a top-level `derivatives/` directory, or do you want that directory removed entirely?**
  → **Removed.** Caches go to `cache/` (gitignored). `vendor/` stays committed-only.

- **Do you want app directories to contain app-specific helper libraries and test support too, as the `quantumlab` note implies, or should some such material stay at the repository level?**
  → **Yes, app dirs contain app-specific helpers.** `quantumlab` →
  `apps/quantum/quantumlab/`. Only genuinely shared code goes to `core/`.

- **Is the shared Haxe harness under `core/haxe/worldofcake/bridge/` intentional, with app harnesses under `apps/<app>/native/`, or would you prefer all Haxe bridge code to have a consistent location?**
  → **Consistent location: all Haxe under `haxe/`.** Commit 1 keeps the whole
  `worldofcake.bridge` package together at `core/haxe/worldofcake/bridge/` (pure
  rename, package unchanged); commit 3 renames the per-app harnesses to
  `<app>.<App>Harness` and moves them to `apps/<app>/haxe/`. The shared base stays
  at `core/haxe/worldofcake/bridge/SequencerHarness.hx`.
