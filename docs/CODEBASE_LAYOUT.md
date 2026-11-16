# Codebase Layout (target) and Reorganisation Plan

> Status: **ready to execute**. Nothing has been moved yet. Decisions settled:
> SDK caches → `cache/` (gitignored); `quantumlab` → `apps/quantum/quantumlab/`
> (app-specific, stays in the app); harness package rename deferred to commit 3.
> The pure-rename steps are scripted in `reorganise-codebase.sh` (repo root).
> Remaining before the move: commit the current WIP as a clean baseline (Phase 0).

## 1. Goal and principles

The codebase becomes two symmetric top-level groupings:

- **`apps/<app>/`** — one vertical slice per app: its behaviour, its native
  runner, its target shells, its tests.
- **`core/`** — shared across all apps, using the *same* subdirectory keys.

The shared platform does **not** move into any app. Haxe package names and C++
namespaces are **unchanged in the first commit** (pure `git mv`). A later,
separate commit renames the per-app harness package (`worldofcake.bridge.<App>Harness`
→ `<app>.<App>Harness`) so the harnesses can then live in `apps/<app>/haxe/`.

Principles:

- App = the open axis (the "type"); target = the closed-but-not-frozen axis (the
  "operation"). Neither axis dominates; the intersection is generated.
- `generated/<target>/` stays a per-target column of gitignored build output.
- The shared native registry (`WorldOfCakeControlIds.h`) stays in `core/native/`
  as the one deliberate cross-app coupling.
- App-specific helper libraries (e.g. `quantumlab`) live inside their app; only
  genuinely shared code goes to `core/`.

## 2. Target tree

```
worldofcake/
├── apps/
│   └── <app>/
│       ├── app.edn  openfl.edn/.layla  juce.edn/.layla  rack.edn/.layla  README.md
│       ├── haxe/                  # behaviour + harness     ← Source/<app>/ (+ <App>Harness in commit 3)
│       ├── native/                # C++ runner              ← bridge/native/<App>ControlRunner.*
│       ├── openfl/                # project.xml             ← derivatives/openfl/project-<app>.xml
│       ├── juce/                  # JUCE plugin shell       ← derivatives/juce/<app>/
│       ├── rack/                  # Rack module shell       ← derivatives/vcvrack/<app>/
│       └── test/                  # app tests (haxe/, native/, *.hxml)
│
├── core/
│   ├── haxe/                      # framework + shared harness ← Source/worldofcake/, Source/platform/, bridge/haxe/
│   ├── native/                    # shared C++ bridge core  ← bridge/native/ (minus per-app runners)
│   ├── openfl/                    # shared OpenFL infra     ← derivatives/openfl/Assets/
│   ├── juce/                      # shared JUCE infra       ← derivatives/juce/common/, CMakeLists, build script
│   ├── rack/                      # shared Rack infra       ← derivatives/vcvrack/common/, build scripts
│   └── test/                      # cross-app tests (haxe/, native/, *.hxml)
│
├── laylagen/                      # the EDN→code generator (unchanged)
├── vendor/                        # JAR, fonts (committed)
├── cache/                         # fetched SDK/toolchain caches (Rack-SDK-*, JUCE-*) — gitignored
├── generated/<target>/            # gitignored generated output (unchanged)
├── docs/  website/  docker/  issues/  panel-editor/          # unchanged
└── (top-level build scripts)      # unchanged in location; path edits only (§5)
```

`Source/`, `bridge/`, `derivatives/` disappear. SDK caches move from
`derivatives/` to `cache/` (see §7), so nothing remains under `derivatives/`.

## 3. Canonical subdirectory keys

The same keys appear under `apps/<app>/` and `core/`:

| Key | Meaning | In `core/` | In `apps/<app>/` |
|---|---|---|---|
| `haxe/` | Haxe source | framework + shared `SequencerHarness` | the app's behaviour (+ harness after commit 3) |
| `native/` | C++ bridge | shared C++ core | the app's C++ runner |
| `openfl/` `juce/` `rack/` | per-target shells | shared target infra | this app's target shell |
| `test/` | tests | cross-app tests | this app's tests |

`haxe/` and `native/` are *language layers*; `openfl`/`juce`/`rack` are *targets*.
The **keys** are the same in both places, which is what makes the layout symmetric;
the **contents** are not equally sized (`core/openfl/` is sparse today — only an
`Assets/.gitignore` — because shared OpenFL infra is minimal). That asymmetry is
expected, not a defect.

## 4. Complete move map

### 4.1 Shared core → `core/`

**`core/haxe/`** (classpath root `core/haxe/`; packages unchanged):

- `Source/worldofcake/**` → `core/haxe/worldofcake/**`
  (includes `ui/`, `visuals/`, `audio/`, `README.md`)
- `Source/platform/**` → `core/haxe/platform/**`
- `bridge/haxe/worldofcake/bridge/**` → `core/haxe/worldofcake/bridge/**`
  — the whole `worldofcake.bridge` package moves together (shared
  `SequencerHarness.hx` **and** the per-app `<App>Harness.hx` files). The per-app
  harnesses are split out to `apps/<app>/haxe/` only in commit 3 (package rename).

**`core/native/`** (C++ include root `core/native/`; C++ only):

- `bridge/native/ControlRunnerBase.h`
- `bridge/native/ControlThread.cpp`, `ControlThread.h`
- `bridge/native/HarnessControlRunner.h`
- `bridge/native/HaxeRuntimeBoot.h`
- `bridge/native/NoteOutputScheduler.h`
- `bridge/native/SpscRingBuffer.h`
- `bridge/native/StatePersistence.h`
- `bridge/native/WorldOfCakeBridgeTypes.h`
- `bridge/native/WorldOfCakeControlIds.h`
- `bridge/native/WorldOfCakeOutputMapping.h`
- `bridge/native/audio/**` → `core/native/audio/**`

(`bridge/native/worldofcake/` is empty — nothing to move.)

**`core/openfl/`**:

- `derivatives/openfl/Assets/.gitignore` → `core/openfl/.gitignore`

**`core/juce/`**:

- `derivatives/juce/common/**` → `core/juce/**`
- `derivatives/juce/CMakeLists.txt` → `core/juce/CMakeLists.txt`
- `derivatives/juce/build-windows.ps1` → `core/juce/build-windows.ps1`

**`core/rack/`**:

- `derivatives/vcvrack/common/**` → `core/rack/**`
- `derivatives/vcvrack/build_all.sh`, `build_module.sh`, `install_linux_local.sh`
- `derivatives/vcvrack/build-all-rack-windows.ps1`, `build-rack-windows.ps1`
- `derivatives/vcvrack/check_rack_metadata.sh`
- `derivatives/vcvrack/collect_rack_diagnostics.sh`, `collect_rack_postmortem.sh`
- `derivatives/vcvrack/generate_rack_layout.sh`, `generate_rack_metadata.sh`
- `derivatives/vcvrack/run_rack_under_gdb.sh`
- `derivatives/vcvrack/CRASH_FREEZE_INVESTIGATION.md`, `PLAN.md`, `vcvrack.md`

### 4.2 Per-app → `apps/<app>/`

For every app `<app>` in
`gbloink, kdiagram, tileland, timeslider, zewp, goldenpond, galileo, quantum, sandsonify`:

- `Source/<app>/**` → `apps/<app>/haxe/**` (package `<app>.*` unchanged)
- `bridge/native/<App>ControlRunner.cpp` → `apps/<app>/native/<App>ControlRunner.cpp`
- `bridge/native/<App>ControlRunner.h` → `apps/<app>/native/<App>ControlRunner.h`
- `derivatives/openfl/project-<app>.xml` → `apps/<app>/openfl/project.xml`
- `derivatives/vcvrack/<app>/**` → `apps/<app>/rack/**` (minus gitignored `generated/`)
- `derivatives/juce/<app>/**` → `apps/<app>/juce/**` (where the app has a JUCE target)
- `Source/test/Test<App>*.hx` → `apps/<app>/test/haxe/`
- `hxml/tests/test-<app>-*.hxml` → `apps/<app>/test/`
- `test/native/<App>*` → `apps/<app>/test/native/`
- `Source/quantumlab/**` → `apps/quantum/quantumlab/**` (quantum-only helper)

**The per-app `<App>Harness.hx` is NOT moved here in commit 1.** It stays in
`core/haxe/worldofcake/bridge/` with the shared package until the package rename
(commit 3), at which point it becomes `apps/<app>/haxe/<App>Harness.hx`.

**Irregularities to handle explicitly:**

- **goldenpond** — no `apps/goldenpond/` yet. Create it from
  `layouts/openfl/goldenpond.edn` + `.layla` (→ `app.edn` + `openfl.edn`/`openfl.layla`)
  and `layouts/rack/goldenpond.edn` + `.layla` (→ `rack.edn`/`rack.layla`). Then delete
  `layouts/`.
- **tileland** — has no JUCE target; no `apps/tileland/juce/`.
- **quantum** — no Rack or JUCE target; only OpenFL. Its native test is
  `bridge/native/tests/QuantumEngine_test.cpp` → `apps/quantum/test/native/`.
- **sandsonify** — OpenFL only; no Rack/JUCE/runner. Its native work is the shared
  `core/native/audio/`.
- **galileo / quantum / sandsonify** are still untracked: after Phase 0 commits them,
  these are ordinary `git mv` like everything else.

### 4.3 Tests → `core/test/` vs `apps/<app>/test/`

**`core/test/haxe/`** (cross-app Haxe tests):

- `Source/test/TestWorldOfCake.hx`
- `Source/test/TestSequencerCoreStatus.hx`
- `Source/test/TestRealTime.hx`
- `Source/test/TestSequencePlayerHeadless.hx`
- `Source/test/TestSharedPixelBuffer.hx`

**`core/test/native/`** (cross-app C++ tests):

- `bridge/native/tests/WorldOfCakeControlMetadata_test.cpp`
- `bridge/native/tests/WorldOfCakeCoordinates_test.cpp`
- `bridge/native/tests/NoteOutputScheduler_test.cpp`
- `bridge/native/tests/AudioPublication_test.cpp`

**`core/test/`** (cross-app hxml):

- `hxml/tests/test-realtime-headless.hxml`
- `hxml/tests/test-sequence-player-headless.hxml`
- `hxml/tests/test-sequencer-core-status-headless.hxml`
- `hxml/tests/test-shared-pixel-buffer.hxml`
- `hxml/tests/README.md`

**`apps/goldenpond/test/native/`** (the stress test, explicitly):

- `test/native/GoldenpondRackStress.cpp`
- `test/native/GOLDENPOND_RACK_STRESS.md`
- `test/native/run-goldenpond-rack-stress.sh`

**`apps/gbloink/test/native/`** (explicitly):

- `test/native/GbloinkHarness.cpp`
- `test/native/GbloinkCollisionBridge.cpp`

**`apps/quantum/test/native/`** (explicitly):

- `bridge/native/tests/QuantumEngine_test.cpp`

### 4.4 Stays top-level (moves nowhere; several need path edits — §5)

`docs/`, `website/`, `docker/`, `issues/`, `panel-editor/`, `laylagen/`, `vendor/`,
`generated/` (gitignored), `build/` (gitignored), `MUSHROOM.edn`, `README.md`, and the
top-level scripts (`generate.sh`, `generate.ps1`, `runapp`, `makeweb.sh`,
`rebuild_all_linux.sh`, `rebuild_all_windows.ps1`, `build-headless.ps1`,
`build-audio-tests.ps1`, `run-openfl-preview.ps1`, `run-laylagen.ps1`,
`test-goldenpond-linux.sh`).

### 4.5 Deleted, not moved (already in progress)

- `derivatives/juce/*/haxe/*.hxml` (gbloink, goldenpond, kdiagram, timeslider, zewp)
- `derivatives/vcvrack/*/haxe/*.hxml` (gbloink, goldenpond, kdiagram, tileland, timeslider, zewp)
- `derivatives/vcvrack/inject_panel_title.py`
- `derivatives/vcvrack/panel_titles.json`
- `build-headless-native.cmd`

## 5. Build-file path edits

After the renames, edit these (commit 2). This is the real cost.

1. **Generator** — `laylagen/src/worldofcake/laylagen/core.clj`, `hxml-files`:
   - classpaths `["bridge/haxe" "Source" …]` → `["core/haxe" (str "apps/" (:id application) "/haxe") …]`.
   - This is a content change, so it belongs in commit 2 (not the pure-rename commit).
2. **OpenFL project files** — `apps/<app>/openfl/project.xml`:
   - `<source path="../../Source" />` → `<source path="../../core/haxe" />`
   - add `<source path="../../apps/<app>/haxe" />`.
3. **Rack** — `core/rack/plugin.mk`:
   - recompute `WOC_REPO_ROOT` (module now at `apps/<app>/rack`).
   - `BRIDGE_NATIVE` → `core/native`; add a per-module `WOC_APP_DIR` for
     `$(WOC_APP_DIR)/native/$(WOC_RUNNER_CPP)`.
   - include paths: `bridge/native` → `core/native`; `generated/rack/native` stays.
4. **Rack module Makefiles** — `apps/<app>/rack/Makefile`:
   - `include ../common/plugin.mk` → `include ../../../core/rack/plugin.mk`; set `WOC_APP_DIR`.
5. **JUCE** — `core/juce/CMakeLists.txt`:
   - per-app source dirs `derivatives/juce/<app>` → `apps/<app>/juce`;
   - `bridge/native` → `core/native`; `generated/juce/...` stays.
6. **hxml tests** — `apps/<app>/test/*.hxml` and `core/test/*.hxml`:
   - classpath `Source` → `core/haxe` (+ `apps/<app>/haxe` for app tests).
7. **`generate.sh` / `generate.ps1`**:
   - Rack SVG output `derivatives/vcvrack/<app>/generated/` → `apps/<app>/rack/generated/`.
8. **Top-level scripts** (path edits only):
   - `rebuild_all_linux.sh` / `rebuild_all_windows.ps1`: `bridge/native/tests`,
     `-I bridge/native`, `hxml/tests`, `derivatives/openfl/project-*`,
     `derivatives/vcvrack/build_all.sh`/`install_linux_local.sh`, JUCE script path.
   - `build-headless.ps1`: `hxml/tests`, `-cp Source`, `test.TestGoldenpondScoreCompiler` path.
   - `build-audio-tests.ps1`: `bridge/native`, `bridge/native/tests`, `hxml/tests`,
     `-cp Source`, `test.TestSharedPixelBuffer`.
   - `test-goldenpond-linux.sh`: `-cp Source`, `generated/openfl/haxe`.
   - `run-openfl-preview.ps1`: `bridge/native`, `derivatives/openfl/project-$App.xml`, `Export`.
   - `runapp`: `derivatives/openfl/project-$APP.xml`.
9. **SDK cache locations** — `derivatives/Rack-SDK-*` → `cache/Rack-SDK-*`,
   `derivatives/JUCE-*` → `cache/JUCE-*` (update the fetch scripts and `plugin.mk`).
10. **`.gitignore`**:
    - `derivatives/vcvrack/*/generated/` → `apps/*/rack/generated/`
    - `derivatives/openfl/Export/` → OpenFL `Export/` under `apps/<app>/openfl/`
    - `derivatives/Rack-SDK-*` → `cache/Rack-SDK-*`; `derivatives/JUCE-*` → `cache/JUCE-*`

## 6. Step-by-step ordered plan

Three commits: **(1)** pure renames, **(2)** build-path/generator edits, **(3)** the
harness package rename. `reorganise-codebase.sh` performs Phases 1–5 (commit 1).

### Phase 0 — baseline

1. Commit the current WIP (new apps, audio framework, `.hxml` deletions, doc edits)
   so the tree is clean and every file is tracked.
2. Confirm `generate.sh --check` and the headless/native tests pass on the baseline.

### Phases 1–5 — pure renames (commit 1)

Run `./reorganise-codebase.sh` from the clean tree. It:

- creates the `core/` and per-app skeletons;
- moves shared core (§4.1) and per-app code (§4.2, §4.3);
- migrates `layouts/` → `apps/goldenpond/` and moves `Source/quantumlab` →
  `apps/quantum/quantumlab/`;
- keeps every `worldofcake.bridge` harness under `core/haxe/worldofcake/bridge/`.

Then commit:

```bash
git add -A
git commit -m "Reorganise repo: apps/<app> slices + core/ (pure renames)"
```

### Phase 6 — build-path and generator edits (commit 2)

Apply every edit in §5, regenerate, and fix what the build surfaces. Commit separately.

### Phase 7 — verify

```bash
./generate.sh all all && ./generate.sh all all --check
# headless Haxe tests (example, app = gbloink):
haxe apps/gbloink/test/test-gbloink-headless.hxml
haxe core/test/test-sequencer-core-status-headless.hxml
# native C++ unit tests:
./rebuild_all_linux.sh        # or the per-suite commands it contains
# Rack:
./core/rack/build_all.sh
# OpenFL (example):
lime build apps/gbloink/openfl/project.xml neko
```

### Phase 8 — harness package rename (commit 3, separate)

Rename each per-app harness `worldofcake.bridge.<App>Harness` → `<app>.<App>Harness`,
move it from `core/haxe/worldofcake/bridge/<App>Harness.hx` to
`apps/<app>/haxe/<App>Harness.hx`, update the generator's `:harness-class` convention
and the C++ `_obj` references (`<App>ControlRunner.{h,cpp}`), then re-verify.

### Phase 9 — cleanup

- Delete empty `bridge/`, `Source/`, `derivatives/` — including any leftover
  gitignored `derivatives/vcvrack/<app>/generated/` build output (regenerated,
  not moved).
- Confirm `.gitignore` matches the new paths and re-run `git status --ignored`.
- Update the docs that still reference old paths (`architecture.md`,
  `BUILD_INSTRUCTIONS.md`, `APP_TARGETS.md`, `WRITING_WOC_APPS.md`,
  `GUIDE_ADAPTING_WOC_TO_VCV_RACK.md`, `WINDOWS_DEVELOPMENT*.md`).

## 7. Decisions and risks

- **Harness package** (`worldofcake.bridge`) is the one place the "pure rename" is
  deliberately postponed. Commit 1 keeps all harness Haxe together in
  `core/haxe/worldofcake/bridge/`; commit 3 renames the per-app packages and moves
  them to `apps/<app>/haxe/`. This keeps commit 1 free of content edits and keeps the
  generator + C++ `_obj` churn in its own reviewable commit.
- **`quantumlab`** is quantum-only → `apps/quantum/quantumlab/`. Promote to
  `core/haxe/quantumlab/` later if it becomes shared.
- **Shared native registry** (`core/native/WorldOfCakeControlIds.h`) stays cross-app;
  it is the one file every native target reads from the shared core.
- **`generated/<target>/` stays top-level** — gitignored build output, kept as a
  per-target column.
- **SDK caches** move from `derivatives/` to `cache/` (gitignored), so
  `derivatives/` can be removed entirely. `vendor/` stays committed-only.
- **Symmetry is by key, not by size.** `core/openfl/` is sparse today; that is fine.
