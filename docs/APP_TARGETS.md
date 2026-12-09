# Apps, Targets and Per-Target Variation

This document describes how one WorldOfCake app (TimeSlider, Gbloink, …) is defined once and built for several targets (OpenFL, JUCE/VST3, VCV Rack) that are allowed to differ, and the build architecture that follows from it. `BUILD_INSTRUCTIONS.md` describes how to run the builds; this document explains why they have this shape. The practical guide to writing an app is [`WRITING_WOC_APPS.md`](WRITING_WOC_APPS.md).

## 1. Decision

- Each app has one **app definition** (`apps/<app>/app.edn`): what the app *is*, for every target.
- Each target has an **overlay** (`apps/<app>/<target>.edn`) that is deep-merged over the app definition, and a **layout** (`apps/<app>/<target>.layla`).
- Targets may differ in **model shape** (e.g. TimeSlider has 4 lanes in Rack and 8 in the VST), **presentation** and **host specifics**.
- The generator runs once **per app and target** and writes into a **per-target generated tree**. Each target's build compiles against its own tree only.
- JUCE and OpenFL are kept as close as possible: the JUCE overlay `:extends` the OpenFL overlay and normally inherits its layout.
- Layla is unchanged. Overlays, inheritance and repetition belong to the EDN layer and the generator, not to the layout language.
- The price of variation is that **saved state is not portable between targets** whose model shapes differ. A conversion script can be written later if it is ever needed.

## 2. Why

### Where we were

(Before `apps/`; these paths no longer exist.)

| Source | Drove |
| --- | --- |
| `layouts/openfl/<app>.layla` + `.edn` | the OpenFL panel; the JUCE panel (borrowed); every control ID; the C++ control metadata (also used by Rack for knob ranges); control outputs; TimeSlider's track list |
| `layouts/rack/<app>.layla` + `.edn` | the Rack panel, patch bay and socket labels, in a different EDN schema |

The OpenFL EDN was doing three jobs: describing the app, describing OpenFL's layout, and (by default) describing JUCE's. Everything generated from it went to one shared place (`Source/generated/<app>/`, `bridge/native/worldofcake/generated/`), so every target got the same model shape. "Rack has 4 TimeSlider lanes, the VST has 8" could not be expressed, and any fix would have been a special case. More differences are coming (lane counts, cursor counts, host-only controls, window sizes), so variation needs a general home.

### The enabling fact

The Haxe model is already **compiled separately for every target**: OpenFL builds it, the JUCE wrapper runs its own hxcpp build, and every Rack module runs its own hxcpp build. So each compile can see different generated code. Generated Haxe keeps its package names (`generated.timeslider`); each target build simply puts its own generated directory on the classpath. The same holds for generated C++ headers and include paths. Maintained Haxe and C++ do not change to support a variant.

## 3. Concepts

| Term | Meaning |
| --- | --- |
| **App** | One sequencer: `gbloink`, `goldenpond`, `kdiagram`, `tileland`, `timeslider`, `zewp`. |
| **Target** | A host family the app is built for: `openfl`, `juce`, `rack`. (The headless test build uses the `openfl` target's generated code.) |
| **App definition** | `app.edn`: control semantics (kind, range, mapping, unit, default, label, tooltip), choices, control outputs, and model parameters with defaults. |
| **Overlay** | `<target>.edn`: what this target changes or adds. |
| **Layout** | `<target>.layla`: the target's spatial arrangement, in plain Layla. |
| **Resolved config** | App definition + overlay chain, deep-merged and with repetition expanded. This is what the generator renders. |

What a target may vary:

- **Model shape**: `:model` parameters such as `:lanes` or `:cursors`, and therefore which repeated controls and outputs exist.
- **Presentation**: colours, `:show-label`, icons, boxes, padding, presentation styles, window/panel size.
- **Host specifics**: Rack's patch bay, sockets and voltage laws; which outputs become VST parameters; transport policy.

## 3a. The targets

| Target | What it is | Panel | Output | Shared code | Per app | Builds on |
| --- | --- | --- | --- | --- | --- | --- |
| `openfl` | The reference UI: a desktop (Neko, native) or HTML5 app, used to prototype interaction | generated from `openfl.layla` | MIDI events to a monitor (preview mode prints them) | `core/haxe/worldofcake/ui/`, `core/openfl/` | `apps/<app>/haxe/`, `apps/<app>/openfl/project.xml` | Linux, Windows |
| `juce` | VST3 MIDI-effect and standalone plugins for DAWs | the OpenFL panel (`juce.edn` extends `openfl`), drawn with JUCE components | MIDI notes and CCs; control outputs as host parameters | `core/juce/`, `core/native/` | `apps/<app>/juce/`, `apps/<app>/native/` | Windows |
| `rack` | VCV Rack 2 modules | its own: `rack.layla` and the Rack schema in `rack.edn`, generated as an SVG | voltages on output sockets (below) | `core/rack/`, `core/native/` | `apps/<app>/rack/`, `apps/<app>/native/` | Linux, Windows |
| `web` | A plain-JS bundle, no OpenFL, for web pages and Strudel | the OpenFL panel with Canvas2D widgets | JS event objects and output values, for the host page to play | `core/web/` | `apps/<app>/web/` | anywhere with Haxe and Node |

The model (`apps/<app>/haxe/`, on `core/haxe/`) is the same Haxe code everywhere. The OpenFL and web targets run it in-process. JUCE and Rack compile it with hxcpp and run it on a control thread behind the native runner (`architecture.md` §11). Each app's `manifest.edn` lists which targets it has.

### Rack outputs and voltages

Rack has no MIDI inside a patch, so a Rack module turns the model's output into voltages on sockets. WoC defines `Event`s and control outputs, not jacks, so each module decides its jacks and documents them.

- **Panel size:** 128.5 mm high; width in HP (1 HP = 5.08 mm), wider when a module needs more sockets or controls. The generator draws the panel from `rack.edn` (`:geometry`, `:patch-bay`).
- **Sockets are declared in `rack.edn`.** Each patch-bay output has a `:cpp-id`, `:socket-mm`, `:config-label` and a `:voltage-law`. The generator emits the labels (`<App>RackOutputsGenerated.h`) and positions (`<App>RackLayoutGenerated.h`). `--check` verifies the module's `OutputIds`, `configOutput` labels and socket coordinates against them.
- **The voltage law is applied by hand.** The generator does not read `:voltage-law`; the module's C++ applies it with the helpers in `core/rack/common/WocRackVoltage.hpp` (on `core/native/WorldOfCakeOutputMapping.h`). Keep the two in agreement.

The laws in use:

| `:voltage-law` | Voltage | Helper | Used by |
| --- | --- | --- | --- |
| `:midi7-unipolar-10v` | a 7-bit value 0..127 → 0..10 V | `midi7ToUnipolar10V` | TimeSlider lanes, TileLand cursor X/Y, Zewp X |
| `:inverted-midi7-unipolar-10v` | as above, inverted (127 → 0 V) | | Zewp Y |
| `:unipolar-10v` | a 0..1 value → 0..10 V | | K-Diagram cursor X/Y |
| `:pitch-1v-oct` | MIDI note → 1 V/oct, middle C (note 60) = 0 V | `midiNoteToOneVoltPerOctave` | Gbloink, K-Diagram, Goldenpond |
| `:velocity-10v` | note velocity 0..127 → 0..10 V | `midi7ToUnipolar10V` | Gbloink |
| `:gate-10v-pulse` | note gate: 10 V while the voice's notes sound (the model's note length), dropping low for 1 ms when a new note starts on a high gate | `RetriggerGate`, `gate10V` | Gbloink, K-Diagram, Goldenpond |
| `:gate-10v-level` | 10 V while a condition holds | `gate10V` | Zewp "in front" gates |

`:gate-10v-pulse` is a historical name: since notes gained lengths, these gates are held for the note, not pulsed.

The general Rack norms the laws follow are: CV 0..10 V unipolar (or ±5 V bipolar), gates and triggers at 10 V, audio around ±5 V. Control outputs (`architecture.md`, *Control outputs*) go out as `10 V × value`. Pitch and gate are held between notes.

**Every Rack module documents its jacks** in `apps/<app>/rack/OUTPUTS.md`, which is the contract for the panel and for testing in Rack. It lists:

- each output in jack order, with its label, gate or CV, voltage range and law;
- how the model's events or control outputs map onto it (`Event.type`, `data1`..`data3`, or the output index);
- gate behaviour (held, retriggered).

## 4. Source layout

```text
apps/
  timeslider/
    app.edn          ; what TimeSlider is, for every target
    openfl.edn       ; OpenFL overlay
    openfl.layla
    juce.edn         ; {:extends :openfl ...}
    juce.layla       ; optional: inherited from openfl when absent
    rack.edn         ; Rack overlay (patch bay, CV sockets, :model {:lanes 4})
    rack.layla
    web.edn          ; {:extends :openfl ...} with the web widgets (§8a)
    manifest.edn     ; which targets the app is built for (§4a)
  gbloink/
    ...
```

The app's code sits beside these files: `haxe/`, `native/`, one folder per target shell (`openfl/`, `juce/`, `rack/`, `web/`) and `test/`; see `CODEBASE_LAYOUT.md`. The old `layouts/openfl/` and `layouts/rack/` sources are gone; every app is in `apps/`. Rack's former EDN schema (`:rack-components`, `:patch-bay`, `:module`) becomes ordinary keys of `rack.edn`.

### App definition (sketch)

```clojure
{:generator-version 2
 :app {:id "timeslider" :package "timeslider"}
 :model {:lanes 4                       ; default; overlays may change it
         :minimum-travel-time 120.0
         :maximum-travel-time 0.5}
 :outputs [{:repeat :lanes :id "lane{n}" :label "Lane {n}" :channel 1 :cc :n}]
 :components
 {"lane{n}track" {:repeat :lanes :kind :timeslider-track :colour [:palette :lanes]
                  :channel-control "lane{n}channel" :cc-control "lane{n}cc" :label-control "lane{n}label"}
  "lane{n}channel" {:repeat :lanes :kind :semantic-select :choice-range {:from 1 :to 16 :format "Ch %d"} ...}
  "reset" {:kind :button :label "Reset" :icon :reset}
  ...}
 :palettes {:lanes ["0x55B7D9" "0xE56B6F" "0x76B947" "0xC58BE8"]}}
```

### Overlay (sketch)

```clojure
;; apps/timeslider/openfl.edn
{:model {:lanes 8}
 :geometry {:panel-width 1200.0 :panel-height 600.0 :outer-padding 6.0 ...}
 :components {"lane{n}label" {:view-hook "addLabelInput"} ...}}

;; apps/timeslider/juce.edn: the VST is the OpenFL panel
{:extends :openfl}

;; apps/timeslider/rack.edn
{:model {:lanes 4}
 :module {:slug "TimeSlider" :plugin "WorldOfCake-TimeSlider" :panel {:width-mm ... :height-mm ...}}
 :patch-bay {...}}
```

### Merge rules

1. Resolve `:extends` first: a target's effective overlay is its parent's effective overlay with its own overlay merged on top. Chains are allowed; cycles are an error.
2. Merge the effective overlay over `app.edn`.
3. Maps merge recursively, key by key. Vectors and scalars from the overlay **replace** the app's value. `:components` merges per component ID, so an overlay can change one property of one control.
4. A component or key whose overlay value is `nil` is **removed** (e.g. a host that cannot offer a text input).
5. `:layout` resolution: `<target>.layla` if present, otherwise the `:extends` parent's layout.

### Repetition

A model parameter such as `:lanes` decides how many copies of a group of controls and outputs exist, so the EDN needs templates:

- An entry with `:repeat :lanes` is expanded once per lane, `n = 1 .. (:lanes :model)`.
- `{n}` in a string (an ID, a label, a control reference) becomes the lane number. `:n` as a value becomes the number itself (e.g. `:cc :n`).
- `[:palette :lanes]` takes the n-th colour from `:palettes :lanes`, cycling.

**Layouts are not templated.** Layla is unchanged, so each target's `.layla` lists its lanes explicitly. That is fine for fixed counts (4 or 8). If explicit layouts become burdensome, a repetition form for Layla can be considered separately; Layla's other consumer (the Canva app in `patterning/canvatest/alchemy_forms`) would then need checking.

Validation runs on the resolved config: every layout leaf and container label must have a component entry (as today), every repeated reference must resolve, and the layout must contain exactly the expanded IDs.

Exceptions to "exactly": a target's layout may leave out **display components** (below), and an overlay may list components its layout deliberately leaves out in `:unplaced` (e.g. Gbloink's `juce.edn` extends `:openfl` but has no "Notes" column, so it lists `"notes-heading"`).

### Display components

A display component is a widget with no input that shows data the model keeps for it. The first is `:pitch-class-wheel` (`{:kind :pitch-class-wheel :channel 1 :colour "0xD4473D" :half-life 10.0}`): which pitch classes a MIDI channel has been playing, as 12 segments (C at the top, sharps on a darker base) lit by how much each was played recently, with the last note's name in the middle.

- **Model (all targets):** declared in `app.edn`, so every target's model has it. The control-ids class gets `DISPLAY_<ID>` indices and `displaySources()`; the app calls `declareDisplaySources(<App>ControlIdsGenerated.displaySources())` once. `SequencerCore` feeds each `worldofcake.DisplaySource` every note-on it outputs (so nothing while muted or paused); `worldofcake.PitchClassProfile` fades its counts with a half-life in model seconds, worked out when read. `ISequencer.getDisplaySources()`; `source.data(time)` is plain data. Not saved with the state.
- **Widgets:** `worldofcake.ui.PitchClassWheel` (OpenFL) and `worldofcake.web.ui.PitchClassWheel` (Canvas2D), same constructor, both drawn from `worldofcake.ui.PitchClassWheelLook`. The composition passes them to the view's `addDisplay` hook. OpenFL views (`ControlValueViewBase`) refresh displays every frame from the live model; web views hand each display `snapshot.displays[index]`, so it shows the same moment as the play area.
- **Not yet:** JUCE and Rack (they need a renderer and the data in the native bridge snapshot).

## 4a. App manifests

Which apps exist, and which targets each is built for, is declared by the apps themselves: `apps/<app>/manifest.edn` (id, name, description, `:status` `:stable`/`:incubating`, `:requires`, and `:targets` with per-target options such as the JUCE plugin name and the web entry class). No core header, build script or core test names an app. `worldofcake.laylagen.apps` validates the manifests and generates `generated/apps/apps.{sh,json,cmake}`; `core/scripts/apps.sh` and `core/scripts/Apps.ps1` apply the inclusion rules (incubating apps only with `WOC_INCUBATING=1`, apps with missing requirements skipped), and `core/juce/CMakeLists.txt` adds each app's `juce/plugin.cmake`. The schema and the order for adding an app are in [`WRITING_WOC_APPS.md`](WRITING_WOC_APPS.md) §4.0 and §11.

## 5. Generated outputs

The generator is invoked per app and target and writes only under that target's tree:

```text
generated/
  openfl/
    haxe/generated/<app>/...            ; layout, composition, control IDs, tracks (Haxe)
    native/worldofcake/generated/<app>/... ; control IDs and metadata (C++), used by headless native tests
  juce/
    haxe/generated/<app>/...
    native/worldofcake/generated/<app>/...  ; control IDs, metadata, LayoutGenerated.h
  rack/
    haxe/generated/<app>/...
    native/worldofcake/generated/<app>/...  ; control IDs, metadata, RackLayoutGenerated.h, RackOutputsGenerated.h
  web/
    haxe/generated/<app>/...            ; as openfl, with the web widgets (§8a)
  apps/apps.{sh,json,cmake}             ; the app registry, from the manifests (§4a)
apps/<app>/rack/generated/<Slug>.svg    ; Rack panel SVG (where Rack's asset loader expects it)
```

Apps whose controls open pop-ups also get their pop-up layouts: `<App>PopupsGenerated` in the Haxe tree and `popup::Layout`s in the C++ control metadata (`POPUPS.md`).

`generated/` and `apps/*/rack/generated/` are gitignored build output.

**Models work in an abstract space; layouts are for views only.** A model never reads generated panel geometry (no `*LayoutGenerated` import in model code). A TimeSlider lane is a value from 0 (bottom) to 1 (top), and a click arrives in the lane's own space: x is the travel-time fraction, y the target. Each view decides where lanes go: OpenFL from the composition's `TRACK_RECTS`, JUCE from `kLaneRegions` in `LayoutGenerated.h`, Rack by spreading its lanes across its play area. The model's own data (lane count, track/channel/CC/label control IDs, colours, travel times) is generated without a layout as `TimeSliderTracksGenerated` (Haxe) and `kLanes`/`kLaneCount` (C++ metadata).

**`:generate-views false`.** A target that draws its panel with a separate generator (Rack: `rack.layla` in Rack's schema) still needs the app's model code: control IDs, control metadata and model data. With `:generate-views false` in its overlay, the generator renders only that, from the resolved config alone, with control IDs in *model order*: plain components by ID, then repeated components lane by lane. No view classes are generated for that tree. Every app's `rack.edn` sets it.

Package and namespace names are identical in every tree (`generated.timeslider`, `worldofcake::metadata::timeslider`), so maintained code is written once; which tree it sees is decided by the build.

## 6. Build architecture

Every build has the same two stages:

1. **Generate**: render each app's resolved config for the target into `generated/<target>/`. Uses the vendored generator JAR (no Clojure checkout needed), or the generator source during generator development. Generation is deterministic; `-Check` verifies the tree is up to date without writing.
2. **Compile**: the target's normal build, with its own generated tree on the Haxe classpath and C++ include path.

| Target | Haxe classpath | C++ include path | Driven by |
| --- | --- | --- | --- |
| OpenFL | `core/haxe`, `apps/<app>/haxe`, `generated/openfl/haxe` | — | `runapp`, `run-openfl-preview.ps1` (`apps/<app>/openfl/project.xml`) |
| Headless tests | `core/haxe`, `apps/<app>/haxe`, `generated/openfl/haxe` | `core/native`, `generated/openfl/native` (native tests) | `core/test/*.hxml`, `apps/<app>/test/*.hxml`; `build-headless.ps1`, `rebuild_all_*` |
| JUCE/VST3 | `core/haxe`, `apps/<app>/haxe`, `generated/juce/haxe` | `core/native`, `apps/<app>/native`, `generated/juce/native` | `core/juce/build-windows.ps1` (generated `generated/juce/haxe/<app>.hxml`) |
| VCV Rack | `core/haxe`, `apps/<app>/haxe`, `generated/rack/haxe` | `core/native`, `apps/<app>/native`, `generated/rack/native` | `core/rack/build_module.sh`, `core/rack/build-rack-windows.ps1` (generated `generated/rack/haxe/<app>.hxml`) |
| Web | `core/haxe`, `core/web/haxe`, `apps/<app>/haxe`, `apps/<app>/web/haxe`, `generated/web/haxe` | — | `core/web/build-web.sh` (`core/web/woc-web.hxml`) |

The generator writes each app's hxcpp build file for JUCE and Rack from its metadata, with that target's tree on the classpath, so the VST compiles against the JUCE tree and the Rack module against the Rack tree. See *Haxe build files* in `BUILD_INSTRUCTIONS.md`.

A single generation entry point covers every combination:

```powershell
.\generate.ps1 -App all -Target all          # generate everything
.\generate.ps1 -App timeslider -Target juce  # one app, one target
.\generate.ps1 -App all -Target all -Check    # verify, write nothing
```

```bash
./generate.sh all all
./generate.sh timeslider juce
./generate.sh all all --check
```

Under the hood each call runs `worldofcake.laylagen.main` from `vendor/layla/worldofcake-laylagen.jar` with `--app apps/<app> --target <target> --output generated/<target>/haxe --native-output generated/<target>/native`; for Rack it also runs the Rack metadata and layout generators, which write the panel SVG into `apps/<app>/rack/generated/`.

## 7. Consequences

- **State is target-specific.** An 8-lane VST patch loaded into a 4-lane build keeps lanes 1–4. TimeSlider already persists lanes by index, not by control ID, so this degrades gracefully.
- **Control IDs may differ per target.** They never cross targets (only persisted state does, and it does not use them).
- **Shared semantics stay shared.** Ranges, labels, tooltips, choices and output definitions live in `app.edn` once; a target changes them only by saying so in its overlay.
- **JUCE ≈ OpenFL by construction.** A JUCE difference is an explicit line in `juce.edn`.
- **More build directories.** Each target build must put its own generated tree on its paths; mixing trees is a build error to avoid. The build scripts own these paths so that day-to-day use is unchanged: generate, then build.
- **The vendored JAR changes** whenever the generator does (it now resolves overlays and repetition). A new JAR is committed together with its checksum.

## 8. Migration

TimeSlider is the pilot. Phases:

1. **Overlays** (done): `apps/<app>/` sources, deep merge and `:extends`, generator `--app/--target`; TimeSlider migrated with identical output.
2. **Per-target trees** (done): `generated/<target>/` outputs for every app; OpenFL, headless, JUCE and Rack builds (each with a generated `.hxml` per app) use their own tree; the shared generated directories are retired.
3. **Repetition** (done): `:repeat`, `{n}`, palettes; TimeSlider's model moves to an abstract 0..1 lane space and becomes 4 lanes in Rack and 8 in the VST (and OpenFL, which the VST follows). State v5 stores lane values; older pixel states convert on load.
4. **Remaining apps**: Gbloink now uses `apps/gbloink/`, including its JUCE-only Visual effects toggle and Rack schema. TileLand and Zewp now use `apps/tileland/` and `apps/zewp/`: each has a fixed world declared in `app.edn` (`:model {:world-width .. :world-height ..}`, generated as `<App>ModelGenerated` and `metadata::<app>::model`) rather than taking its size from the panel, and its Rack panel (controls, sockets, outlined text) is generated. Goldenpond and K-Diagram are in `apps/` too, and `layouts/` is gone (done).
5. **Check** (not yet): the build should fail if model code imports a `*LayoutGenerated` class.

The repository was then reorganised around `apps/<app>/` slices and `core/` (`CODEBASE_LAYOUT.md`), and apps came to declare themselves in manifests (§4a).

## 8a. Web target (plain JS, for Strudel)

A `web` target compiles models to plain JavaScript with **no OpenFL/Lime**, for hosts such as the Strudel integration (`for-distribution/strudel/`). Currently Gbloink, K-Diagram and TimeSlider.

- **Overlay:** `apps/<app>/web.edn` extends `:openfl`, so the web panel follows the OpenFL/VST layout and config (8 TimeSlider lanes, not Rack's 4). It only sets three `:application` keys: `:widget-package "worldofcake.web.ui"` (the composition imports the Canvas2D widgets instead of `worldofcake.ui`'s OpenFL ones, same constructors), `:view-package "<app>.web"` and `:view-class "<App>WebView"`. `./generate.sh <app> web` writes `generated/web/`; apart from the composition's imports it is identical to the OpenFL output (laylagen test `web-panels-use-the-web-widgets-and-view`).
- **Sources:** `core/web/haxe/worldofcake/web/` (shared, `WebSupport`) and `apps/<app>/web/haxe/<app>/web/<App>Web.hx`. Each `<App>Web` extends the app's bridge harness and adds `drainEvents()` (plain JS event objects, note-ons carrying `duration`), `outputs()` (published control output values), and `snapshot()` (plain render state).
- **Build:** `core/web/build-web.sh` generates the web tree, compiles `core/web/woc-web.hxml` to `build/web/woc.js`, and runs `core/web/test/smoke.cjs` in Node.
- **Exports:** only `globalThis.WoC` (`WoC.Gbloink`, `WoC.KDiagram`, `WoC.TimeSlider`, `WoC.Panel`). The bundle keeps Haxe's default function wrapper (no `-D js-classic`, no `shallow-expose`) so it can share a page with other Haxe bundles.
- **Widgets:** `core/web/haxe/worldofcake/web/ui/`: Canvas2D ports of Knob, Toggle, Button, SemanticSelect, Slider, TextInput, PlayArea, PanelBox/Text/Title/Status, drawn with the OpenFL chrome (`Paint`). They reuse `worldofcake.ui.ComponentCommon` for hit testing and mapping and talk to the live model exactly as the OpenFL widgets do. `WebPanelView` is the base view: it takes the composition's hook calls and redraws everything each frame. Panels work in panel space (identity window-to-panel mapper); the host scales the canvas.
- **Views:** `apps/<app>/web/haxe/<app>/web/<App>WebView.hx`, ports of the OpenFL views (Gbloink includes trails and collision ripples). The play area is drawn from a **snapshot** (`<App>Web.snapshot()`, plain data), never from the live model, so a host can show the world at another moment (Strudel shows the audible playhead while the model runs ahead). Ripple and trail ages use model time, so a replayed snapshot draws the same picture.
- **Panel host:** `WoC.Panel` (`core/web/haxe/worldofcake/web/WebPanel.hx`): `new WoC.Panel(element, world)` adds a canvas at the panel's aspect ratio (device-pixel sharp) and routes pointer input to the widgets; `panel.draw(snapshot?)` draws; `panel.destroy()`. It never advances time. Text inputs open a real `<input>` over the canvas while editing.
- **Try it:** after building, open `core/web/play.html` (directly, or via `python3 -m http.server` at the repo root): the three panels, live, with a tiny WebAudio synth.
- **Displays:** every `<App>Web.snapshot()` carries `displays` (`WebSupport.displays`), the display components' data at that moment (see "Display components").
- **Not yet:** keyboard shortcuts (`keyPressed`) aren't routed.

## 9. Open questions

- When the VST needs something OpenFL cannot offer (or vice versa), does that go in `juce.edn` as an exception, or should both inherit from a shared `desktop` overlay?
- Should Rack's hand-placed C++ widgets (e.g. K-Diagram's knobs) move to generated Rack layouts as part of phase 4, or separately?
- Is a state conversion script (e.g. 8-lane VST → 4-lane Rack) worth providing, and if so, which direction?
