# Codebase Layout

Where everything in the repository lives, and where new code goes. The layout dates from the
reorganisation of November 2026 (`reorganise-codebase.sh`, commit `bd165c8`), which replaced
`Source/`, `bridge/`, `derivatives/`, `layouts/` and `hxml/tests/`. §5 maps the old paths to the
new ones for reading older documents.

## 1. Principles

The codebase has two symmetric groupings:

- **`apps/<app>/`**: one vertical slice per app. It holds the app's description, behaviour,
  native runner, target shells and tests.
- **`core/`**: everything shared across apps. It uses the *same* subdirectory keys.

The rules:

- App is the open axis (the "type"); target is the closed-but-not-frozen axis (the
  "operation"). Neither dominates; the code where they meet is generated.
- **Core never names an app.** Apps declare themselves in `apps/<app>/manifest.edn`, and every
  build script, test runner and CMake file reads the app list from there (`architecture.md` §2a).
  Adding a folder with a manifest adds the app; removing the folder removes it. (One exception
  remains; see §4.)
- Only genuinely shared code goes in `core/`. A helper library used by one app stays in that app.
- `generated/<target>/` is a per-target column of gitignored build output, outside both groupings.

## 2. The tree

```
worldofcake/
├── apps/
│   └── <app>/
│       ├── manifest.edn             # id, name, :status, :requires, :targets
│       ├── app.edn                  # what the app is, for every target
│       ├── <target>.edn/.layla      # per-target overlays and layouts (openfl, juce, rack, web)
│       ├── README.md
│       ├── haxe/<app>/              # model (sequencer), OpenFL world, view, layout facade
│       ├── native/                  # <App>ControlRunner.{h,cpp}, <App>BridgeTypes.h, <App>ControlIds.h
│       ├── openfl/project.xml       # Lime build (Export/ beside it is build output)
│       ├── juce/                    # plugin.cmake, PluginProcessor, PluginEditor (+ app widgets)
│       ├── rack/                    # Makefile, plugin.json, src/, res/ (generated/ is build output)
│       ├── web/haxe/<app>/web/      # <App>Web (JS surface) and <App>WebView
│       └── test/                    # *.hxml suites, haxe/test/, native/
│
├── core/
│   ├── haxe/
│   │   ├── worldofcake/             # framework: SequencerCore, ISequencer, Event, ControlOutput, …
│   │   │   ├── ui/                  # OpenFL widgets and shell bases
│   │   │   ├── curve/               # curves: Curve, LiveCurve, KnobScale, CurveEditorModel, parser
│   │   │   ├── bridge/              # SequencerHarness (+ the older apps' harnesses, §4)
│   │   │   └── visuals/             # experimental GPU trails (OpenFL only)
│   │   └── platform/                # MonitorInstrument
│   ├── native/                      # shared C++ bridge: ControlThread, ControlRunnerBase, queues,
│   │                                #   persistence, NoteOutputScheduler, bridge types, pop-up layout
│   ├── openfl/Assets/               # shared OpenFL assets
│   ├── juce/                        # CMakeLists.txt, build-windows.ps1, common/ (shared editor helpers)
│   ├── rack/                        # build/install scripts, common/ (plugin.mk, platform .mk, helpers),
│   │                                #   diagnostics scripts and notes
│   ├── web/                         # build-web.sh, woc-web.hxml, haxe/worldofcake/web/, test/, play.html
│   ├── popups/                      # shared pop-up pages (popups.layla, popups.edn; POPUPS.md)
│   ├── grammar/                     # curve.peg (the curve expression grammar)
│   ├── scripts/                     # apps.sh, Apps.ps1 (app inclusion), generate-curve-parser.sh
│   └── test/                        # cross-app tests: *.hxml, haxe/test/, native/
│
├── laylagen/                        # the EDN/Layla → code generator (Clojure source and tests)
├── vendor/                          # committed third-party files: layla/ (generator JAR), fonts/
├── generated/                       # gitignored: <target>/ trees and apps/ (the app registry)
├── cache/                           # gitignored: fetched Rack SDK and JUCE
├── build/                           # gitignored: build output
├── panel-editor/                    # browser editor for app panels
├── website/                         # project website and web previews
├── for-distribution/strudel/        # Strudel with WoC built in
├── docs/  docker/  issues/
└── top-level scripts                # generate.sh/.ps1, runapp, rebuild_all_linux.sh,
                                     # rebuild_all_windows.ps1, build-headless.ps1,
                                     # run-openfl-preview.ps1, run-laylagen.ps1, makeweb.sh
```

## 3. Subdirectory keys

The same keys appear under `apps/<app>/` and `core/`:

| Key | Meaning | In `core/` | In `apps/<app>/` |
|---|---|---|---|
| `haxe/` | Haxe source (classpath root) | the framework (package `worldofcake`) and shared harness | the app's behaviour (package `<app>`) |
| `native/` | C++ bridge (include root) | the shared C++ core | the app's runner and snapshot types |
| `openfl/` `juce/` `rack/` `web/` | per-target shells | shared target infrastructure | this app's target shell |
| `test/` | tests | cross-app tests | this app's tests |

`haxe/` and `native/` are *language layers*; `openfl`, `juce`, `rack` and `web` are *targets*.
The keys match in both places; the contents are not equally sized (`core/openfl/` holds only
`Assets/`). That asymmetry is expected.

Where new code goes:

- Used by one app → `apps/<app>/<key>/`.
- Used by every app, or by any app that wants it (widgets, curves, pop-ups, runner plumbing) → `core/<key>/`.
- Generated → nowhere in the source tree: change the app's EDN/Layla or the generator, and regenerate.

Build paths follow from the keys:

- Haxe classpaths are `core/haxe`, `apps/<app>/haxe` and the target's `generated/<target>/haxe`.
- C++ include paths are `core/native`, `apps/<app>/native`, the target's
  `generated/<target>/native`, and the target's `core/<target>/common`.

## 4. Not done yet

- **Per-app harnesses.** The harnesses of the six older apps (`GbloinkHarness.hx` …
  `ZewpHarness.hx`) still live in `core/haxe/worldofcake/bridge/`, beside the shared
  `SequencerHarness`. This is the one place where core names apps.
  - The plan: move each one to `apps/<app>/haxe/`.
  - The cost: renaming its package (`worldofcake.bridge.<App>Harness` → e.g.
    `<app>.<App>Harness`), the generator's `:harness-class` convention, and the C++ `_obj`
    references in each `<App>ControlRunner`.
  - New apps already put their harness under their own `apps/<app>/haxe/worldofcake/bridge/`.
- **Incubating apps** (Galileo, Quantum, Sandsonify) and the audio framework they use
  (`core/native/audio/`, the shared pixel buffer) are on the `incubator` branch.

## 5. Old paths

For reading older documents (several in `docs/` are historical plans and keep their original
paths):

| Old | New |
|---|---|
| `Source/worldofcake/` | `core/haxe/worldofcake/` |
| `Source/platform/` | `core/haxe/platform/` |
| `Source/<app>/` | `apps/<app>/haxe/<app>/` |
| `Source/test/Test<App>*.hx` | `apps/<app>/test/haxe/test/` |
| `Source/test/` (cross-app) | `core/test/haxe/test/` |
| `bridge/haxe/worldofcake/bridge/` | `core/haxe/worldofcake/bridge/` |
| `bridge/native/` (shared) | `core/native/` |
| `bridge/native/<App>ControlRunner.*` | `apps/<app>/native/` |
| `bridge/native/WorldOfCakeControlIds.h` | per app: `apps/<app>/native/<App>ControlIds.h` |
| `bridge/native/tests/` | `core/test/native/`, `apps/<app>/test/native/` |
| `test/native/<App>*` | `apps/<app>/test/native/` |
| `hxml/tests/` | `core/test/*.hxml`, `apps/<app>/test/*.hxml` |
| `derivatives/openfl/project-<app>.xml` | `apps/<app>/openfl/project.xml` |
| `derivatives/openfl/Export/` | `apps/<app>/openfl/Export/` |
| `derivatives/juce/common/`, `CMakeLists.txt`, `build-windows.ps1` | `core/juce/` |
| `derivatives/juce/<app>/` | `apps/<app>/juce/` |
| `derivatives/vcvrack/common/` | `core/rack/common/` |
| `derivatives/vcvrack/*.sh`, `*.ps1` | `core/rack/` |
| `derivatives/vcvrack/<app>/` | `apps/<app>/rack/` |
| `derivatives/vcvrack/<app>/generated/` | `apps/<app>/rack/generated/` |
| `derivatives/Rack-SDK-*`, `derivatives/JUCE-*` | `cache/` |
| `layouts/openfl/<app>.*`, `layouts/rack/<app>.*` | `apps/<app>/openfl.*`, `apps/<app>/rack.*` |
| `Source/generated/`, `bridge/native/worldofcake/generated/` | `generated/<target>/` |
