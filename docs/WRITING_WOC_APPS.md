# Writing WorldOfCake Apps

This is the definitive guide to writing a WorldOfCake (WoC) app: the model, how an app is described (EDN and Layla), what the generators make from that description, how each target presents it, how Rack panels are made (including their text), and how everything is built. Other documents go deeper on one part and are linked where relevant; where they disagree with this guide, this guide wins and they should be corrected.

| Topic | Deeper reference |
| --- | --- |
| Core contracts, threading, native boundary | [`architecture.md`](architecture.md), [`threading.md`](threading.md) |
| Optional audio capability and implementation status | `AUDIO_FRAMEWORK_IMPLEMENTATION.md`, on the `incubator` branch (§3a) |
| Why apps and targets are shaped this way | [`APP_TARGETS.md`](APP_TARGETS.md) |
| Where everything lives in the repository | [`CODEBASE_LAYOUT.md`](CODEBASE_LAYOUT.md) |
| Pop-ups (e.g. the curve editor) | [`POPUPS.md`](POPUPS.md) |
| Toolchains and exact build commands | [`BUILD_INSTRUCTIONS.md`](BUILD_INSTRUCTIONS.md), [`WINDOWS_DEVELOPMENT.md`](WINDOWS_DEVELOPMENT.md) |
| Rack C++ pitfalls (hxcpp, `process()`, Makefiles) | [`GUIDE_ADAPTING_WOC_TO_VCV_RACK.md`](GUIDE_ADAPTING_WOC_TO_VCV_RACK.md) |

---

## 1. Principles

These decide every question below.

1. **Anything that can be in Haxe is in Haxe.** The model, its rules, its state, its event generation and conversions (e.g. 0..1 to MIDI CC) are Haxe. C++ is for host glue and audio-rate work only.
2. **Metadata decides structure and shape at build time.** What controls exist, how many lanes, colours, labels, ranges and layout come from EDN and Layla, rendered by generators. Code does not hard-code them.
3. **Models work in an abstract space, never in panel geometry.** A model knows lane values 0..1, or a fixed world size declared in `app.edn`; it never imports generated layout classes. Views map between their panel and the model's space.
4. **Panels are MVC views.** They read the model (or its snapshot) and send commands; they hold no musical state of their own.
5. **One look.** Light chrome, the same component styles, red/green/blue for an app's first three voices, across OpenFL, JUCE and Rack.
6. **JUCE follows OpenFL** as closely as possible. Rack differs where Rack's conventions require (sockets, size, no MIDI).
7. **Layla stays static.** No templating or overlays in Layla; variation lives in EDN overlays and in one `.layla` per target that needs it.
8. **Saved state is per target.** A target with a different shape (e.g. 4 lanes rather than 8) loads what fits.
9. **Audio is an optional WoC capability.** Instruments and effects use the same Haxe control/model framework, EDN/Layla descriptions, UI conventions and native runner lifecycle as control-signal apps. They add native audio processing; they do not require a parallel application framework or sample-processing methods on `ISequencer`. Pixel-buffer sonification is one optional reusable capability, not a requirement for audio apps.

---

## 2. Anatomy of an app

Everything an app is lives in `apps/<app>/`; core never names an app. Drop a folder with a manifest into `apps/` and every build script picks it up; remove the folder and it is gone.

```text
apps/<app>/manifest.edn          which targets the app is built for (see §4.0)
apps/<app>/haxe/<app>/           Haxe model (sequencer) and OpenFL views
apps/<app>/haxe/worldofcake/bridge/<App>Harness.hx   the model's surface for native hosts
apps/<app>/native/               <App>ControlRunner.{h,cpp}: control thread, queues, snapshots;
                                 <App>BridgeTypes.h: its snapshot structs;
                                 <App>ControlIds.h: its control IDs (generated ones plus aliases)
apps/<app>/app.edn, *.edn, *.layla   the app's description, per-target overlays and layouts
apps/<app>/openfl/project.xml    OpenFL desktop build
apps/<app>/juce/                 JUCE editor and processor; plugin.cmake adds the plugin target
apps/<app>/rack/                 Rack module: src/, plugin.json, Makefile, generated/<Slug>.svg
apps/<app>/web/                  web (Strudel) world class and its smoke test
apps/<app>/test/                 the app's tests: *.hxml suites, native/*_test.cpp
core/haxe/worldofcake/           shared core: SequencerCore, ISequencer, Event, ControlOutput, UI widgets
core/haxe/worldofcake/bridge/    SequencerHarness.hx, shared by every harness
core/native/                     shared native code: ControlThread, WorldOfCakeBridgeTypes.h (points,
                                 commands, events), output mapping
core/scripts/apps.sh, Apps.ps1   which apps a build includes, read from the manifests
generated/<target>/              generated code per target, and <app>.hxml for JUCE/Rack (build output)
generated/apps/                  the app lists generated from the manifests (build output)
```

One exception remains: the harnesses of the six apps that predate this layout (Gbloink, Goldenpond, K-Diagram, TileLand, TimeSlider, Zewp) still sit in `core/haxe/worldofcake/bridge/`. A new app puts its harness in its own `apps/<app>/haxe/worldofcake/bridge/`, as above. Moving the old ones (and renaming their package) is listed in `CODEBASE_LAYOUT.md`, *Not done yet*.

---

## 3. The model (Haxe)

A model is a class extending `worldofcake.SequencerCore`, implementing `ISequencer` and `ISequencerControl`.

- **Time.** The host calls `advanceTime(delta)` with the real seconds that elapsed; `SequencerCore` calls the model's `advanceModel(step)` override. Movement is per second, never per call. A model whose physics is discrete (collisions, look-ahead) sets `maxStepSeconds` (e.g. `PHYSICS_STEP_SECONDS`, 1 ms) and long deltas are split into equal steps no larger than that, so behaviour does not depend on the host's tick rate.
- **Controls in.** Every interactive control has a generated control ID. The model handles `newValue(uid, value)`, `mouseDown/Dragged/Up(uid, LocalPoint)` (in the control's own space), `textSubmitted(uid, text)`, `buttonPressed`, `keyPressed`, and `reset()`. Pause and mute are flags owned by `SequencerCore` (`setPaused`, `setMuted`): the model calls `bindLifecycleControls(pauseUid, muteUid)` once, and passes `newValue` through `applyLifecycleValue(uid, value)` first, so the panel's toggles read and change the model's flags through `controlValue(uid)` and hold no state of their own.
- **Events out.** Notes and CCs are `worldofcake.Event` values with an `EventType` (`NoteOn`, `ControlChange`, `NoteOff`), queued for the host to schedule. `emitNote(time, channel, note, velocity, duration)` queues a note-on and schedules its note-off.
- **Control outputs.** Continuous values 0..1, declared in EDN `:outputs` and published with `setControlOutput(index, value)`. `SequencerCore` sends a MIDI CC (on the output's channel and CC number) whenever the 7-bit value changes. Hosts also present each output as a VST parameter (JUCE) or 0..10 V CV (Rack).
- **State.** `exportStateJson()` / `importStateJson()` with a `"v"` version. Persist model values, never control IDs or panel pixels. When the shape changes, bump the version and convert old states on import.
- **Abstract space.** Anything spatial is in the model's own coordinates: a TimeSlider lane is 0 (bottom) .. 1 (top) and a click arrives as (travel-time fraction, target); Zewp's world is `:world-width` × `:world-height` units, declared in `app.edn`'s `:model` and generated into the model data. The model may import its generated *control IDs* and *model data* (e.g. `TimeSliderTracksGenerated`), never a `*LayoutGenerated` or composition class.

Native hosts reach the model only through `<App>Harness` and `<App>ControlRunner`: the runner owns the Haxe object on its control thread; audio and UI threads exchange bounded commands, snapshots and events with it. See `architecture.md` §11 and `threading.md`.

---

## 3a. Authoring audio generators and effects

These decisions were agreed on 2026-10-28 and supersede the earlier assumptions in `consolidate_woc_and_audio.md` that audio generators need a parallel framework or that SandSonify's simulation must remain C++. The rules here describe the intended architecture.

> The audio framework (`core/native/audio/`, the shared pixel buffer) and the apps that use it (SandSonify, Galileo, Quantum) are developed on the `incubator` branch, not `main`. `AUDIO_FRAMEWORK_IMPLEMENTATION.md` on that branch says what is implemented.

### Responsibilities and lifecycle

- **Haxe owns the control model.** Keep simulation, musical rules, control semantics, editable settings and versioned project state in Haxe. A falling-sand simulation may run on the control thread; native DSP does not require a native simulation.
- **C++ owns sample processing.** Put oscillators, filters, delay lines, voice rendering and other hard-real-time processing in a native engine. Keep its processing contract independent of JUCE and Rack; target adapters translate host buffers, events and clocks. `core/native/audio/AudioEngine.h` (on the `incubator` branch) is the initial optional contract: preparation, reset and processing of non-owning audio buffers with context and sample-offset notes. Instruments may have no audio input; effects consume input as well as produce output.
- **Reuse WoC presentation.** Use the same components, semantic metadata, generated layouts, coordinate mapping and chrome. OpenFL supplies the reference/model preview; JUCE and Rack present native controls. Audio apps do not embed OpenFL in a plugin to obtain widgets.
- **The editor does not own execution.** The simulation/control owner and native engine belong to the application or processor lifetime. Closing an editor must not stop simulation or audio. Stop/join the control runner and stop readers before destroying shared storage.
- **Keep state ownership explicit.** Haxe owns editable model state; native code owns live DSP state such as oscillator phase and delay history. Define which native state is restored, reset or rebuilt on load. Persist values and stable semantic identities, never pointers, buffer-slot indices or generated numeric control IDs.
- **Define the audio meaning of lifecycle controls.** Document simulation pause, musical mute, host transport stop, effect bypass and tail behavior separately. Do not assume a sequencer pause should stop processing an effect's incoming audio. Keep any additional bypass/tail policy explicit rather than silently changing `SequencerCore` semantics.

The audio callback must never enter Haxe/hxcpp, access managed objects or UI state, allocate/free storage, serialize, take a control/UI mutex, or wait for the producer. Allocate and prepare outside processing. A Haxe GC pause may delay new control data; the audio engine must continue with valid previously published data. Prefer preallocated grid/scratch storage and avoid per-cell/per-tick temporary allocations in simulations.

### Shared data and publication

The common boundary publishes **app-defined native data**, not arbitrary Haxe objects. Define an explicit schema and native layout, with Haxe access through a bridge/delegate; do not assume Haxe object layout matches a C++ struct. Choose a payload for the app: pixels, a frequency table, synthesis parameters, a score or another prepared structure. Pixel data is not the universal audio-engine interface.

- **Latest-value snapshots:** use the shared native `SnapshotExchange<T>` when obsolete intermediate states may be skipped. Fully initialize the producer's payload before publication. Include generation/change information and, where needed, schema version, logical time and a reset/discontinuity epoch. Change detection does not itself protect storage lifetime.
- **Ownership:** the current exchange has one producer and one consumer. The audio owner acquires once at the start of a block and lends the same immutable view to all engines processing that block. A borrowed view expires at the consumer's next acquisition. The writer must never reclaim a slot still held by the reader; use the common exchange rather than an ad hoc atomic-index scheme.
- **Additional readers:** a GUI or independent worker needs its own copy/publication path or an explicitly supported multi-reader protocol. It must not become a second consumer of the single-consumer exchange. Multiple sonifiers called by the same audio owner can borrow that owner's acquired view.
- **Ordered events:** notes, triggers and sequence segments that must all be heard use bounded queues/scheduling. A latest-value snapshot may skip frames; it must not silently discard required musical events. Define overflow and reset behavior.
- **Timed inputs:** preserve sample offsets for incoming MIDI and timed parameter changes. Host automation or audio-rate modulation that needs immediate native processing must not depend on a round trip through the Haxe control tick; define how its authoritative value is reflected back into the control model and UI.

Reuse these mechanisms across apps. Add shared interfaces/helpers when the capability is reusable; keep simulation rules and payload-specific musical interpretation in app code.

### Pixel-buffer apps

Use `ISharedPixelBuffer` and the `SharedPixelBuffer` delegate in the Haxe model, backed by the native `PixelExchange`. The current format is RGBA8, top-to-bottom rows with straight alpha, dimensions and byte stride. Native storage is allocated up front and remains valid independently of Haxe collection. The control writer supplies a **complete frame** before publishing, with generation, simulation time and reset epoch. The audio consumer reads a stable native pointer without copying pixels across the language boundary. Dispose explicitly only after all readers have stopped.

Sonifiers may scan the acquired image directly or consume prepared analysis/waveforms derived from it. Preserve that choice per engine and measure callback cost before moving full-image analysis into audio processing. Motion-sensitive engines need elapsed frame time and discontinuity handling: clearing/loading a scene is not ordinary physical motion. A stopped or delayed producer leaves the last complete frame available; it does not stop native synthesis.

### Sequence-driven instruments

Reuse `SequenceNote`, `SequenceSnapshot` and `LoopingNotePlayer`, the shared playback core already used by Goldenpond. An app-specific compiler converts its simulation into notes; the shared player handles playback; a native instrument renders the resulting timed events. Keep compiler/simulation behavior out of host wrappers.

Quantum establishes a concrete pattern: ordinary MIDI note values encode white-key scale degrees relative to C3, and the instrument maps those degrees to the Quantum spectral frequencies. MIDI channel 1 selects electron fade-in and channel 2 positron fade-out; photons remain silent. Keep scale mathematics in Haxe and publish the frequency table to native synthesis. This does not require frequency-valued notes or a new player. Other apps may define their own instrument mappings.

Declare whether a compiler produces a finite looping score or an evolving stream. A finite loop is not equivalent to continuously evolving simulation. Implement any needed incremental sequence publication through shared playback infrastructure, preserving musical boundaries, note lifetimes and event order.

### Validation and migration

Test publication with concurrent producers/consumers in their declared roles, slow readers, repeated publication, unchanged generations, resets and shutdown. Exercise real hxcpp access across forced collection; interpreter tests alone do not verify native ownership. Test sample-offset input, note release, block-size/sample-rate changes, and state restoration. Verify that audio keeps running with the editor closed and when the control producer stalls. Publish meters/playheads/previews back through a safe audio-to-UI path.

When porting an existing app, create its WoC implementation without changing the original project unless explicitly requested. Preserve its musical behavior and controls, compare against fixtures, and record incomplete parity. A model/visual preview or standalone DSP test does not establish a finished VST/Rack audio port. Build and exercise each claimed audio target before calling it supported.

---

## 4. Describing an app: `apps/<app>/`

```text
apps/<app>/
  manifest.edn     which targets the app is built for, its status and requirements
  app.edn          what the app is, for every target
  openfl.edn       OpenFL overlay (desktop geometry, presentation)
  openfl.layla     OpenFL panel layout
  juce.edn         usually {:extends :openfl} plus VST-only differences
  juce.layla       only if the VST needs a different layout
  rack.edn         Rack overlay: model shape, :generate-views false, Rack panel schema
  rack.layla       Rack panel layout (millimetres)
  web.edn          web overlay
  README.md        what differs between targets, and why
```

### 4.0 `manifest.edn`

```clojure
{:id "gbloink"                  ; = the folder name; lower case letters, digits, underscores
 :name "Gbloink"
 :description "Balls bounce around a play area and play notes when they collide."
 :status :stable                ; or :incubating (built only with WOC_INCUBATING=1)
 :requires #{}                  ; e.g. #{:goldenpond}: needs a GoldenPond checkout
 :targets {:openfl {}
           :juce {:plugin "Gbloink"}             ; CMake target WorldOfCakeGbloink
           :rack {}
           :web {:class "gbloink.web.GbloinkWeb"}}}
```

The generator checks every manifest against the app's files (each target's required files exist, the web class has its source, ids are valid) and writes `generated/apps/apps.{sh,json,cmake}`, which the build scripts read through `core/scripts/apps.sh` (bash) and `core/scripts/Apps.ps1` (PowerShell), and which `core/juce/CMakeLists.txt` includes. Build lists include stable apps, add incubating ones when `WOC_INCUBATING=1`, and skip (with a note) any app whose requirements are missing. Generation ignores requirements, since generated code needs none of them. The lists are regenerated whenever a manifest changes, or by hand:

```bash
java -cp vendor/layla/worldofcake-laylagen.jar clojure.main -m worldofcake.laylagen.apps --root .
```

### 4.1 `app.edn`

```clojure
{:generator-version 1
 :application {:id "timeslider" :package "timeslider" :generated-package "generated.timeslider"
               :composition-kind :timeslider
               :composition-class "TimeSliderCompositionGenerated"
               :layout-class "TimeSliderLayoutGenerated"}
 :model {:lanes 4}                                   ; model shape; overlays may change it
 :palettes {:lanes ["0xD4473D" "0x2F9A48" "0x3A74D0" ...]}
 :outputs [{:repeat :lanes :id "lane{n}" :label "Lane {n}" :channel 1 :cc :n}]
 :components {"lane{n}track" {:repeat :lanes :kind :timeslider-track :colour [:palette :lanes] ...}
              "reset" {:kind :button :label "Reset"}
              ...}}
```

`app.edn` holds the musical meaning: components with their ranges, defaults, labels, tooltips and choices; outputs; model parameters; sequencer constants. It holds no pixel geometry.

### 4.2 Overlays and merging

A target's effective config is `app.edn` deep-merged with its overlay chain (`:extends` first):

- maps merge key by key (so an overlay can change one property of one component);
- vectors and scalars replace;
- `nil` removes (e.g. Rack's `"lane{n}channel" nil` drops the MIDI channel selectors);
- `:extends :openfl` makes JUCE start from OpenFL's overlay.

### 4.3 Repetition

An entry with `:repeat :lanes` is expanded once per `n = 1 .. (:lanes :model)`, after merging, so overlays address the template key (`"lane{n}track"`). In each copy, `{n}` in any string becomes `n`, the value `:n` becomes the number, and `[:palette :lanes]` becomes the n-th colour of `:palettes :lanes` (cycling). Copies carry `:repeat-index`. Layla is not templated: each target's `.layla` lists its lanes explicitly.

### 4.4 The model's world and constants

Numbers in `:model` and the lists in `:palettes` become model constants on every target: `<App>ModelGenerated.hx` (`WORLD_WIDTH`, `TILE_SIZE`, `PALETTE_CURSORS`, ...) for Haxe and `metadata::<app>::model` (`kWorldWidth`, `kPaletteCursors`, ...) in `<App>ControlMetadataGenerated.h` for C++. A model with a world of its own (Zewp, TileLand) declares its size there and reads it from `<App>ModelGenerated`, never from a layout:

```clojure
:model {:world-width 600 :world-height 600 :tile-size 50}
:palettes {:cursors ["0xD4473D" "0x2F9A48" "0x3A74D0"]}
:components {"playarea" {:kind :play-area :local-width [:model :world-width] :local-height [:model :world-height]} ...}
```

A component value `[:model k]` is replaced by the model's `k`, so the play area's local space is the model's world without repeating the numbers. Each view maps its own rectangle onto that world (OpenFL's `PlayArea`, Rack's `Play` widget via `metadata::<app>::model`).

### 4.5 Model-only targets

`:generate-views false` (Rack) generates only model code for that target: control IDs, control metadata and model data, from the resolved config without a layout. Control IDs are then in *model order*: plain components by ID, then repeated components lane by lane. Control IDs may therefore differ between targets; they never cross targets.

---

## 5. Layla layouts

A `.layla` file is a tree of rows and columns with relative weights:

```text
[ ... ]            column: children stacked top to bottom
< ... >            row: children left to right
id/kind            a leaf: component id (must exist in the EDN) and a Layla kind
(w)                weight, relative to siblings; fractions allowed: (31/4)
%label             names a container so the EDN can configure it (e.g. as a :box)
```

Example (TimeSlider OpenFL, abbreviated):

```text
<
  [lane1label/textinput(28) lane1track/timeslidertrack(454) lane1channel/semanticselect(26) lane1cc/semanticselect(26)]
  ...
  [controls-gap/spacer(10) reset/button pause/toggle](32)
>
```

Rules:

- Every leaf id needs an EDN component; every EDN component must appear in the layout (or be a labelled container). The generator reports both.
- Spacers are components too (`{:kind :spacer}`).
- Geometry comes from the EDN `:geometry`: `:panel-width/:panel-height`, `:outer-padding` or per-side `:padding-*`, `:root-gap`, `:nested-gap`, `:gaps-by-depth`. Rack layouts are in millimetres; desktop layouts in panel units (the window scales them).
- **Pop-ups are pages.** A Layla pages document (`{main: [...] mypopup: [...]}`) has the panel as its first page and pop-ups after it; the EDN configures each under `:pages` and a component opens one with `:opens`. Shared pop-ups (the curve editor) are in `core/popups/`. See [POPUPS.md](POPUPS.md).

---

## 6. Components (desktop targets: OpenFL and JUCE)

| `:kind` | What it is | Common keys |
| --- | --- | --- |
| `:play-area` | the model's interactive world | `:local-width :local-height` (or `:local-min/max-x/y`) |
| `:knob` | rotary value | `:minimum :maximum :default :mapping (:linear/:logarithmic) :colour :label :show-label :tooltip`; or, instead of `:mapping`, `:curve "pow(x, 2)"` (a curve expression, see `core/haxe/worldofcake/curve/Curve.hx`) with `:default-position` (0..1, where the knob starts) |
| `:slider` | linear value | `:minimum :maximum :default :vertical :colour` |
| `:semantic-select` | one of a set of choices | `:choices [{:value :label :colour}]` or `:choice-range {:from :to :format}`, `:default-index`, `:presentation "compact"` |
| `:button` | momentary | `:label :icon :colour` |
| `:toggle` | on/off | `:label :icon :default` |
| `:text-input` | text the model keeps | `:label :default :tooltip` |
| `:curve-button` | a picture of a curve; opens the curve editor | `:opens` (a `:curve-editor` pop-up page, normally the core `"curveeditor"`, see [POPUPS.md](POPUPS.md)) `:label :colour :tooltip`. The sequencer must implement `worldofcake.curve.ICurveSource`; the curve arrives as text through `textSubmitted` |
| `:timeslider-track` | a TimeSlider lane | `:colour :label-control :channel-control :cc-control :curve-control` |
| `:text` | static panel text | `:text :colour` |
| `:spacer` | empty space | |
| `:box` | (labelled containers only) a card behind a group | `:fill :fill-alpha :border :border-alpha :padding` |

Icons (`:icon` = `:reset :pause :mute :walls :rotate-cw :rotate-ccw :lozenge`) come from one shared set in the generator, drawn identically by OpenFL, JUCE and the Rack SVG. `:view-hook` names an OpenFL view method that builds a custom widget for a component (e.g. TimeSlider's `addChannelSelect`).

`:outputs` entries: `{:id :label :channel 1..16 :cc 0..127}`.

---

## 7. What the generator makes

The generator is a Clojure program whose source lives in this repository under `laylagen/`; it is vendored as `vendor/layla/worldofcake-laylagen.jar` (it includes the Layla parser) so consumers need only a Java 11+ runtime. For each app and target it writes into `generated/<target>/`:

| File | Language | Used by |
| --- | --- | --- |
| `<App>ControlIdsGenerated.hx` / `.h` | Haxe / C++ | model, harness, hosts: one ID per interactive component |
| `<App>ControlMetadataGenerated.h` | C++ | JUCE and Rack: labels, ranges, choices, colours, outputs (`kControlOutputs`), icons, lanes (`kLanes`) |
| `<App>ModelGenerated.hx` | Haxe | model: `:model` numbers (world size, counts) and `:palettes` |
| model data, e.g. `TimeSliderTracksGenerated.hx` | Haxe | model: lane count, track IDs, colours, constants |
| `<App>LayoutGenerated.hx`, `<App>CompositionGenerated.hx` | Haxe | OpenFL views only: rectangles and widget construction |
| `juce/<app>/LayoutGenerated.h` | C++ | JUCE editor: rectangles, boxes, lane regions |
| `rack/<app>/<App>RackLayoutGenerated.h` | C++ | Rack widget: play area, control centres, socket positions |
| `rack/<app>/<App>RackOutputsGenerated.h` | C++ | Rack: output count and labels |
| `apps/<app>/rack/generated/<Slug>.svg` | SVG | Rack panel artwork |

Everything generated is deterministic; `-Check` verifies without writing. Generated files are never edited by hand.

---

## 8. Views per target

- **OpenFL** (`apps/<app>/haxe/<app>/`): a View built from the generated composition, drawing from the model; widgets in `core/haxe/worldofcake/ui/` (Chrome, Knob, Button, Toggle, SemanticSelect, TextInput, PanelBox, PanelText, IconPainter, CurveButton).
- **JUCE** (`apps/<app>/juce/`): the editor positions JUCE components from `LayoutGenerated.h` and labels them from the metadata, styled by `core/juce/common/WocJuceEditorSupport.h` to match OpenFL. It polls snapshots on a timer (60 Hz for animated play areas, 30 Hz for TimeSlider and Goldenpond) and sends runner commands. Control outputs become VST parameters (`WocJuceControlOutputs.h`) and MIDI CCs.
- **Web** (`apps/<app>/web/haxe/<app>/web/`): the OpenFL composition with the Canvas2D widgets of `core/web/haxe/worldofcake/web/ui/`, and a view that draws the play area from a plain-data snapshot (`APP_TARGETS.md` §8a).
- **Rack** (`apps/<app>/rack/src/`): panel artwork is the generated SVG; the C++ widget adds Rack params, sockets and the play-area widget at generated positions, draws the play area from the visual snapshot, and maps outputs to voltages. See §9.

---

## 9. Rack panels

### 9.1 Sources

`rack.edn` carries, besides the model overlay (`:model`, `:generate-views false`, removals), Rack's panel schema:

```clojure
:module {:slug "Gbloink" :plugin "WorldOfCake-Gbloink" :panel {:width-mm 243.84 :height-mm 128.5 :fill "#f1efea"}}
:geometry {:panel-width 243.84 :panel-height 128.5 :outer-padding 4.0 :root-gap 2.0 :nested-gap 0.0}
:rack-components {"title"    {:kind :title :text "GLR : Gbloink!" :font-size-mm 3.8}
                  "playarea" {:kind :play-area}
                  "red"      {:kind :box :fill "0xD4473D" :fill-alpha 0.16 :border "0xD4473D" :border-alpha 0.55}
                  "redspeed" {:kind :knob :label "Red speed"}
                  "reset"    {:kind :button :label "Reset" :caption-position :below :font-size-mm 2.1}
                  "speed-heading" {:kind :text :text "Speed" :font-size-mm 2.7}
                  "patchbay" {:kind :patch-bay}
                  ...}
:patch-bay {:title "Outputs" :bounds-mm {...} :columns [...] :groups [{:label "Red ball" :outputs [...]}]}
```

- Panel height is always 128.5 mm (3U); width a multiple of 5.08 mm (1 HP).
- `rack.layla` lays out the panel in millimetres: `title`, `playarea`, control groups, `patchbay`, spacers.
- Sockets: each patch-bay output has `:cpp-id`, `:socket-mm`, `:config-label` and a `:voltage-law` (`:gate-10v-pulse`, `:pitch-1v-oct`, `:velocity-10v`, `:midi7-unipolar-10v`, ...). The generator doesn't read the voltage law; the module's C++ applies it (see `APP_TARGETS.md`, *Rack outputs and voltages*).
- Rack lanes and voices are CV, not MIDI: Rack overlays remove MIDI-only controls (channel/CC selectors).

### 9.2 C++ widget conventions

- Positions come from `<App>RackLayoutGenerated.h` (`kPlayarea`, `k<Control>Center`, `kOutputPositions`); never hard-code millimetres.
- Colours come from the generated metadata (e.g. `kLanes[i].track->colour`).
- `static_assert` that socket counts and lane counts agree with the metadata.
- Text that changes at run time (TimeSlider lane labels, values) is a Rack widget (`ui::TextField`, nanovg) fed from snapshots. Static panel text is never drawn in C++: see §9.3.

### 9.3 Panel text: flattened to SVG paths at build time

**Decision.** All static Rack panel text (titles, headings, control captions, patch-bay headers, group labels) is converted to vector outlines by the generator and written into the panel SVG as `<path>` elements. Rack modules contain no C++ for static text, and the result does not depend on any font installed on the user's machine.

**Why.** Rack renders panels with nanosvg, which draws shapes and ignores `<text>`. Commercial and VCV modules ship text already converted to outlines (Inkscape's *Object to Path*). Our generator does the same conversion automatically, so labels stay in the EDN and the SVG stays the complete panel. Drawing text at run time with nanovg (the interim `:native-labels` approach used by Gbloink) works, but needs a `draw` override per module and keeps part of the artwork outside the SVG.

**Font.** DejaVu Sans, the font Rack itself uses for its UI, so panels match Rack and the look approved for Gbloink. The file is vendored at `vendor/fonts/DejaVuSans.ttf` with its licence (`vendor/fonts/DejaVuSans-LICENSE.txt`, copied from the Rack SDK's `res/fonts/`) and a `.sha256` like the generator JAR. The generator loads that file only; it never asks the system for a font.

**How the generator converts a label.** In the Rack layout generator:

1. Load the font once: `java.awt.Font/createFont Font/TRUETYPE_FONT` from the vendored file, then `deriveFont` to a **fixed reference size of 1000 units**, with `TextAttribute/KERNING` on and ligatures off. Run with `java.awt.headless=true`.
2. Lay out the text with `Font.layoutGlyphVector` and a `FontRenderContext` with an identity transform, antialiasing on and fractional metrics on. Working at 1000 units keeps outlines free of hinting and pixel rounding; generating directly at 2–4 mm would distort them.
3. Measure: advance width from the glyph vector's logical bounds; cap height from the outline bounds of `"H"` (computed once per font).
4. Place: scale = `font-size-mm / 1000`. Horizontal anchor from the label's `:anchor` (`:middle` by default; `:start` for titles and beside-captions unless the EDN says otherwise; WoC panels give their title `:anchor :middle`, centred between the screws), so `x0 = x - width × scale` × {0, ½, 1}. Vertically, labels are positioned by their visual centre: `baseline = y + capHeight × scale / 2`.
5. Get the outline with `GlyphVector.getOutline`, apply the `AffineTransform` (scale, translate to `x0`, `baseline`), and walk it with a `PathIterator` (no flattening): `SEG_MOVETO` → `M`, `SEG_LINETO` → `L`, `SEG_QUADTO` → `Q`, `SEG_CUBICTO` → `C`, `SEG_CLOSE` → `Z`.
6. Format coordinates with `Locale/ROOT` and **3 decimals** (0.001 mm), so output is byte-identical on every machine.
7. Emit one element per label: `<path id="text-<component-id>" data-text="Red ball" fill="#3a3f48" d="M…Z"/>`, inside `<g id="panel-text">`. `fill-rule` is the default (nonzero), which matches TrueType outlines and nanosvg.
8. If the font lacks a glyph for a character (`Font.canDisplayUpTo`), generation fails with the label and character, rather than drawing a box.

**What becomes path text.** Every label the Rack schema defines: `:title` (`:text`, `:font-size-mm`, `:anchor`), `:text` components, control captions (`:label` with `:caption-position`, default beside, `:below` under the control), patch-bay `:title`, column `:label`s and group `:label`s. Colours: `#3a3f48` by default. Per label, `:text-colour` overrides the colour and `:anchor` (`:start`, `:middle`, `:end`) the alignment. A control with `:show-label false` gets no caption; give a knob a `:text` heading row above it instead (captions beside a knob would sit under it). Buttons and toggles use `:caption-position :below` with `:font-size-mm 2.1`.

**What it replaces.** The generated SVG contains no `<text>` elements. `:native-labels` and the `kPanelLabels` table are retired, and Gbloink's `GbloinkWidget::draw` label loop is deleted. A generator test asserts that no Rack SVG contains `<text`, and that a known label produces the same path data twice.

**Status.** Implemented for every Rack panel: all generated panel SVGs carry outlined text, and no Rack module draws static text in C++. The vendored font and its licence/checksum are required build inputs; installed modules need only the generated SVG.

---

## 10. Building

Every build is **generate, then compile**, and each target compiles against its own generated tree.

```powershell
.\generate.ps1 -App all -Target all          # or -App timeslider -Target rack
.\generate.ps1 -Check                        # verify generated files are current
.\build-headless.ps1 -Target interp          # core's tests and each included app's
.\run-openfl-preview.ps1 -App <app> -BuildOnly
.\core\juce\build-windows.ps1 -App <app>
.\core\rack\build-rack-windows.ps1 -Module <app> -Install
```

`generate.sh` and the Linux scripts mirror these. The generator JAR changes only when the generator does; a new JAR is committed together with its `.sha256`. Exact toolchains and outputs: [`BUILD_INSTRUCTIONS.md`](BUILD_INSTRUCTIONS.md).

---

## 11. Adding a new app: order of work

1. **Manifest**: `apps/<app>/manifest.edn` with `:status :incubating` and the targets that exist so far (add each target as it lands).
2. **Model**: `apps/<app>/haxe/<app>/<App>Sequencer.hx` on `SequencerCore`, in an abstract space; headless tests in `apps/<app>/test/` (a `*.hxml` there is run by every test runner; `test/native/*_test.cpp` likewise). Use `core/test/haxe/test/RealTimeCheck.hx` for a real-time test.
3. **Description**: `apps/<app>/app.edn`, `openfl.edn` + `openfl.layla`; generate; build the OpenFL preview with its View.
4. **Native surface**: `apps/<app>/haxe/worldofcake/bridge/<App>Harness.hx`; in `apps/<app>/native/`, `<App>ControlRunner`, `<App>BridgeTypes.h` (snapshots carry what views draw) and `<App>ControlIds.h`.
5. **VST**: `juce.edn` (`{:extends :openfl}`), editor and processor from generated layout and metadata; `juce/plugin.cmake` calls `juce_add_plugin(WorldOfCake<Plugin> ...)`, adds its sources and calls `woc_juce_plugin(WorldOfCake<Plugin> <app>)`.
6. **Rack**: `rack.edn` (model overlay, `:generate-views false`, panel schema) + `rack.layla`; module `src/` using generated positions; panel text in EDN, never in C++.
7. **Stable**: set `:status :stable` when it is ready to ship.
8. **Docs**: `apps/<app>/README.md` (target differences), `OUTPUTS.md` beside the Rack module.

For audio apps, also follow §3a: define the native processing/payload contract, prove publication and DSP headlessly, then connect the common runner and target audio adapter. Reuse existing sequence playback for note-driven instruments. Add the shared pixel delegate only for apps that publish images. Describe audio I/O, parameters and lifecycle policy alongside the app/target metadata; do not invent unsupported generator keys or duplicate semantic tables in host code. Verify audio and persistence in the actual host in addition to the OpenFL model preview.

---

## 12. Checklist of rules

- [ ] Nothing outside `apps/<app>/` names the app: no core header, script or test lists it.
- [ ] No model code imports `*LayoutGenerated` or composition classes.
- [ ] No hard-coded control IDs, counts, colours, labels or millimetres in host code; use generated headers.
- [ ] Persisted state stores model values with a version; old versions convert.
- [ ] First three voices are red `0xD4473D`, green `0x2F9A48`, blue `0x3A74D0`.
- [ ] Static Rack text lives in `rack.edn` and reaches the panel as SVG paths.
- [ ] Generated output is never edited; `generate -Check` passes before a build is called done.
- [ ] Audio apps reuse WoC controls/layouts and the common control runner; native DSP is an optional capability (§3a).
- [ ] Audio processing has no Haxe calls, managed references, allocation, blocking or UI access.
- [ ] Shared payload schemas, publication ownership, change/reset detection and reader lifetime are explicit; pixels use the common helper only where needed.
- [ ] Ordered musical events retain their timing; native instruments reuse the shared sequence player where applicable.
- [ ] Pause/mute/bypass/tails, editor-independent execution, safe restore and audio-to-UI feedback are defined and verified for each claimed audio target.
