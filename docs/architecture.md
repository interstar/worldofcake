# WorldOfCake Architecture

> How to write an app (model, EDN, Layla, generators, targets, Rack panels and their text) is in [`WRITING_WOC_APPS.md`](WRITING_WOC_APPS.md). This document describes the architecture behind it.

Updated: 2026-12-09

## 1. Purpose and Design Direction

WorldOfCake is a Haxe framework for interactive, experimental music sequencers. The shared sequencer/control logic is written in Haxe so it can be reused across OpenFL/browser-style UIs, VCV Rack modules, and future plugin targets such as JUCE/VST.

Core goals:

- Keep musical state, sequencing, and control behavior in reusable Haxe classes.
- Route UI input through explicit control interfaces using component UIDs and typed payloads.
- Use explicit coordinate-space mapping to reduce input/render mismatch bugs.
- Share host/lifecycle scaffolding without erasing app-specific musical behavior.
- Keep layout moving toward single sources of truth: Layla for spatial layout and companion EDN for component details.

---

## 2. Top-Level Project Layout

The repository has two symmetric groupings, `apps/<app>/` (one vertical slice per app) and
`core/` (everything shared), which use the same subdirectory keys. `CODEBASE_LAYOUT.md` gives the
full tree and the rules for where new code goes.

| Key | In `core/` | In `apps/<app>/` |
| --- | --- | --- |
| (top) | `grammar/` (the curve PEG grammar), `popups/` (shared pop-up pages, `POPUPS.md`), `scripts/` (`apps.sh`, `Apps.ps1`, `generate-curve-parser.sh`) | `manifest.edn` (what the app is built for, §2a), `app.edn` and per-target `<target>.edn` / `<target>.layla` (`APP_TARGETS.md`), `README.md` |
| `haxe/` | the framework, package `worldofcake` (`ui/`, `curve/`, `bridge/`, `visuals/`), and `platform/` (`MonitorInstrument`) | the app's model, view, world and layout facade, package `<app>` |
| `native/` | the shared C++ bridge (`ControlThread`, `ControlRunnerBase`, `HarnessControlRunner`, `SpscRingBuffer`, `StatePersistence`, `NoteOutputScheduler`, `WorldOfCakeBridgeTypes.h`, `WorldOfCakeOutputMapping.h`, `WorldOfCakePopupLayout.h`, `HaxeRuntimeBoot.h`) | the app's control runner (`<App>ControlRunner.*`), snapshot types (`<App>BridgeTypes.h`) and control-ID names (`<App>ControlIds.h`) |
| `openfl/` | `Assets/` | `project.xml` (Lime) |
| `juce/` | `CMakeLists.txt`, `build-windows.ps1`, `common/` (shared JUCE helpers) | `plugin.cmake` and the plugin's processor and editor |
| `rack/` | build scripts (`build_module.sh`, `build_all.sh`, `install_linux_local.sh`, Windows wrappers), `common/` (`plugin.mk`, shared Rack helpers) | the module: `Makefile`, `plugin.json`, `src/`, `res/` |
| `web/` | `build-web.sh`, `woc-web.hxml`, `haxe/worldofcake/web/` (Canvas2D widgets, `WebPanel`), `test/`, `play.html` | `haxe/<app>/web/` (the app's web world and view) |
| `test/` | cross-app tests: `haxe/test/`, `native/*_test.cpp`, `*.hxml` | the app's tests: `haxe/test/`, `native/`, `*.hxml` |

The per-app harnesses (`<App>Harness.hx`) are the one exception: they are still in
`core/haxe/worldofcake/bridge/` beside the shared `SequencerHarness`, until their package is
renamed (`CODEBASE_LAYOUT.md`, *Not done yet*).

Outside those two:

- `generated/`: gitignored generated output. `generated/<target>/` (`openfl`, `juce`, `rack`, `web`) holds Haxe under `haxe/generated/<app>/` and C++ under `native/worldofcake/generated/`; each target's build sees only its own tree (§6). `generated/apps/` is the app registry built from the manifests (§2a). Not hand-edited.
- `laylagen/`: the WorldOfCake EDN→code generator source (Clojure under `src/worldofcake/laylagen/`, tests under `test/`), its `deps.edn`, the `package-worldofcake-laylagen.sh` rebuild script, and the `WorldOfCakeLaylagenMain.java` JAR launcher. Part of this project; tracked in git; see §6a.
- `vendor/`: committed third-party files. `vendor/layla/` holds the prebuilt `worldofcake-laylagen.jar` and its SHA-256, the self-contained distribution form of the generator (Layla parser + WoC generator + Clojure + Instaparse), so consumers need only a Java 11+ runtime. It is rebuilt from `laylagen/` when the generator or the Layla language changes. `vendor/fonts/` holds the panel fonts.
- `cache/`: gitignored downloads the build scripts fetch (the Rack SDK, JUCE on Windows).
- `build/`: gitignored build output. Rack artifacts are isolated under `build/vcvrack/<module>/<platform>/`, JUCE/VST under `build/juce/`, the web bundle under `build/web/`, test executables under `build/tests/` and `build/headless-*/`.
- `panel-editor/`: the browser panel editor for Layla/EDN panels.
- `website/`: the project website and web previews (`website/make.py`).
- `for-distribution/strudel/`: the Strudel integration (WoC panels inside the Strudel REPL).
- `docs/`, `docker/`, `issues/`; top-level scripts (`generate.sh`/`.ps1`, `runapp`, `rebuild_all_linux.sh`, `rebuild_all_windows.ps1`, `build-headless.ps1`, `run-openfl-preview.ps1`, `makeweb.sh`).

Common entry points:

- `./runapp <app>` builds and runs one app's OpenFL preview (`lime test apps/<app>/openfl/project.xml neko`).
- `core/rack/build_module.sh <app>` builds one Rack module; `core/rack/install_linux_local.sh` builds, packages and installs every Rack module into the local Rack plugin folder.
- `BUILD_INSTRUCTIONS.md` has the rest.

## 2a. App manifests

Which apps exist, and which targets each is built for, is declared by the apps themselves in
`apps/<app>/manifest.edn`: id, name, description, `:status` (`:stable` or `:incubating`),
`:requires` (external checkouts the app needs) and `:targets` with per-target options (the JUCE
plugin name, the web entry class). No core header, build script or core test names an app.

- `laylagen/src/worldofcake/laylagen/apps.clj` validates the manifests and writes the registry
  `generated/apps/apps.{sh,json,cmake}`.
- `core/scripts/apps.sh` and `core/scripts/Apps.ps1` apply the inclusion rules for the scripts:
  stable apps always, incubating apps only with `WOC_INCUBATING=1`, and an app whose requirements
  are missing is skipped with a note. Goldenpond `:requires #{:goldenpond}`, a GoldenPond library
  checkout (`$GOLDENPOND_ROOT`, default `../goldenpond/goldenpond`; `WOC_GOLDENPOND=off` turns it off).
- `core/juce/CMakeLists.txt` adds each included app's `juce/plugin.cmake`.

The six stable apps on `main` are Gbloink, Goldenpond, K-Diagram, TileLand, TimeSlider and Zewp.
Incubating apps (Galileo, Quantum, Sandsonify) and the audio framework they use are developed on
the `incubator` branch. The schema and the steps for adding an app are in
`WRITING_WOC_APPS.md` §4.0 and §11.

---

## 3. Core Contracts

The main framework contracts are in `core/haxe/worldofcake/` and `core/haxe/worldofcake/ui/`.

### `ISequencer`

The host-facing sequencer contract:

- `advanceTime(delta)` advances logical time and app state by `delta` seconds of **real elapsed time**; `getLogicalTime()` reports it. See *Time and speed* below.
- `resyncTime(elapsedSeconds)` synchronizes forward to authoritative elapsed transport time; hosts with a monotonic clock call this instead of estimating elapsed time from callback cadence.
- `resetTransport()` starts a new host-transport epoch without resetting musical/editor state: pending events are discarded and logical time returns to zero (used for seeks, loop jumps, and transport restarts). It never changes the explicit pause or mute state.
- `hasEventBefore(timeLimit)` / `getNextEvent()` expose queued musical events.
- `correctInputNote(note, time, previousNote)` corrects an incoming MIDI note at logical sequencer time; sequencers without a harmonic model return the input unchanged.
- `reset()` returns to an app-defined baseline. It calls `resetTransport()`, so a paused sequencer stays paused after reset.
- `exportStateJson()` / `importStateJson(json)` persist recoverable runtime state.
- Three independent gates, each a command plus a query that every sequencer understands:
  - `setPaused(bool)` / `isPaused()`: explicit user pause; stops simulation and logical time.
  - `setMuted(bool)` / `isMuted()`: suppresses musical output while model time and visuals keep running. Adapters that publish outputs other than events (CV derived from snapshots, corrected input notes) must also honour the model's mute.
  - `setTransportRunning(bool)` / `isTransportRunning()`: the host transport gate, separate from the user's pause.

  Pause, mute, and transport stop are output boundaries: sounding notes are released and events prepared before the boundary are discarded.

Note lifetimes belong to the model. Every note-on a sequencer emits is followed by its note-off, either explicitly (Goldenpond's score) or through `SequencerCore.emitNote(time, channel, note, velocity, duration)`, which holds the note-off until model time reaches it and ends an earlier instance of a retriggered note. `CurrentlyPlaying` therefore knows exactly which notes are sounding, and output boundaries release them; `resetTransport()` stamps its releases at the new time origin so they are delivered immediately. Gbloink and K-Diagram expose the duration as a user **Note length** control (default 50 ms), persisted in their state JSON.

The sequencer owns these flags. Panels and host adapters send the commands and present the flags back from the model (§3 `IControlPanel`, §11); they never keep their own copy.
- `getModelStatus()` exposes the stable `{ ready, stateRevision }` lifecycle snapshot used by native adapters; `markStateReplaced()` advances the revision after model restoration.

### Time and speed

All apps define motion in real time, so the same knob position gives the same speed on every platform:

- Hosts pass the real time that elapsed since the previous call, never a nominal step: the native `ControlThread` measures it between wake-ups, OpenFL measures it with `haxe.Timer.stamp()`, and host-clocked runners (JUCE Gbloink, Goldenpond under a DAW) follow the host transport. A single step is capped at 0.25 s so a stall is not replayed at once.
- Each app states its speeds in real units, and its knobs carry those units in the EDN metadata (`:unit`), on logarithmic ranges: Gbloink ball speed in play-area units/s (10–1000, default 120); K-Diagram cursor speed in network units/s (0.05–8, default 0.5); TileLand cursor speed in tiles/s (0.25–40, default 2); Zewp a speed multiplier over 240–480 units/s base speeds (0.1–4, default 1); TimeSlider travel time in seconds (0.5–120, log by click position).
- Physics that needs fine steps declares `maxStepSeconds` (Gbloink and Zewp use `SequencerCore.PHYSICS_STEP_SECONDS`, 1 ms). `advanceTime` splits longer deltas into equal steps no larger than that, so collisions do not depend on the host's tick rate. Apps without collision physics advance analytically (K-Diagram) or split at their own event boundaries (TileLand tiles).
- `core/test/haxe/test/TestRealTime.hx` runs every app for one second at 1 ms, 1/60 s and 100 ms host steps and requires the same result, plus absolute checks (a default Gbloink ball travels 120 units in a second; the fastest TimeSlider glide takes 0.5 s).

Persistence JSON is deliberately app-owned. WoC standardizes the entry point and native/Rack transport, but each app writes its own serializer because generic Haxe JSON serialization of arbitrary structures caused Rack stability problems.

### `IControlPanel`

The control/input contract:

- mouse events use a component/control UID plus a `LocalPoint`.
- value changes use `newValue(uid, value)`.
- buttons and keyboard use explicit UID/key calls.
- `controlValue(uid)` returns the current model value presented by a control, or `null` when the model does not own one. Panels display this value instead of keeping their own state.

The sequencer is expected to know what a UID means inside that app. Panels are views in an MVC relationship with the sequencer: they can read it, it cannot see them.

Lifecycle controls are wired once per app: the constructor calls `bindLifecycleControls(pauseUid, muteUid)` (`SequencerCore`), and `newValue` starts with `if (applyLifecycleValue(uid, value)) return;`. `SequencerCore` then maps those controls to `setPaused` / `setMuted` and answers `controlValue` for them.

### `IControlPanelView`

The redraw contract:

- `redrawDirty()` is called once per OpenFL frame; the view owns its redraw UID policy and decides which components to repaint (typically via private `needsRedraw(uid)` / `redraw(uid)` helpers).

`OpenFLAppBase` no longer knows app-specific redraw UID lists.

### `ISequencerControl`

Combines `ISequencer` and `IControlPanel` for Haxe app models that are both time-advanced sequencers and UI-control targets.

### `ISequencerWorld`

The host-facing world contract used by OpenFL:

- `handleMouseDown/Drag/Up(WindowPoint)`
- `handleKeyPressed(key)`
- `getView()`
- `getSequencer()`
- `resize(width, height)`

The older `IFullApp` split has been removed. `ISequencerWorld` is now the single interface for a host-drivable sequencer world.

### `Event` and `IInstrument`

Musical output crosses the host boundary as `worldofcake.Event`, a plain data record of `timestamp`, `type`, and three data fields (`data1`/`data2`/`data3`). `type` is an `EventType`, an `enum abstract` over `Int`: typed in Haxe, a plain integer at the native bridge (`PreparedEvent::type`, mirrored as `NoteOutputScheduler::kNoteOn` etc.):

| `EventType` | Value | `data1` | `data2` | `data3` |
| --- | --- | --- | --- | --- |
| `NoteOn` | 0 | channel | note | velocity |
| `ControlChange` | 1 | channel | controller | 7-bit value |
| `NoteOff` | 2 | channel | note | — |

`IInstrument.send(e:Event)` is the output-adapter contract; `core/haxe/platform/MonitorInstrument.hx` is the trace-based reference adapter.

### Control outputs

A continuous control a sequencer publishes (a TimeSlider lane, a K-Diagram cursor's X/Y) is **state, not events**: a `ControlOutput` holding a value from 0 to 1 plus its MIDI routing (channel, CC number). Everything about it is decided in Haxe, on the control thread; C++ only copies published values out for hosts that need them at audio or UI rate.

- **Declared once, in EDN** (`:outputs [{:id "cc1" :label "CC 1" :channel 1 :cc 1} ...]`). The generator emits `OUTPUT_<ID>` index constants and a `controlOutputs()` builder in the app's control-IDs class, and a `kControlOutputs` table in the C++ control metadata (VST hosts must declare parameters before the model runs).
- **Set by the app** with `SequencerCore.setControlOutput(index, value)` after `declareControlOutputs(...)`. Apps never build CC events themselves.
- **MIDI CC**: the core emits a `ControlChange` event on the output's channel whenever its 7-bit value changes, while output is open (not paused, muted or transport-stopped). After an output boundary the next value is resent. Changing an output's channel (`ControlOutput.setChannel`) also resends.
- **Published value**: `ControlOutput.published` follows the value while output is open and holds while muted or paused. `ISequencer.getControlOutputs()` exposes the outputs; `SequencerHarness.controlOutputValue(i)` returns the published value.
- **Native**: after every control tick `HarnessControlRunner` copies the published values into a lock-free table (`ControlRunnerBase::controlOutputValue(i)`, up to `kMaxControlOutputs`).
- **Hosts**: JUCE presents each output as an output-only host parameter (`jucehost::ControlOutputParameters`, pushed from a message-thread timer); Rack outputs `10 V × value`; MIDI CC is already in the event stream.

Control **inputs** (host parameters, CV or CC driving the model, e.g. K-Diagram rotation from an LFO) are planned as the mirror image: declared in EDN, 0..1, arriving through the command queue. Many will simply be existing knobs exposed as automatable.

### Other shared Haxe primitives

- `IRandomSource` with `SystemRandomSource` (non-deterministic) and `SeededRandomSource` (deterministic, used by bridges/tests) so a model can be driven reproducibly.
- `CurrentlyPlaying` tracks outstanding note-ons so pause/mute/transport-stop can flush matching note-offs.
- `NoteCalculator` + `Scale` map coordinates to notes within a selected scale.
- `SequenceNote`, `SequenceNoteEvent`, `SequenceSnapshot`, and `LoopingNotePlayer` form the shared, Goldenpond-independent multi-part looping playback model (see §10).
- `LocalRect`, `Utils`, and the point/mapper classes (§7) round out the common geometry utilities.

### Curves (`core/haxe/worldofcake/curve/`)

A curve maps a normalised input `x` (0..1) to a normalised output (0..1). It is written, saved
and sent as a small expression in `x`: `pow(x, 2.5)`, `1 - x`, `steps(x, 8)`,
`smooth((0,0) (0.5,0.8) (1,1))`. The text is the curve's only stored form; the compiled tree is
never persisted, so every host changes a curve by sending text. Turning text into a curve has
three stages:

1. **Parse** (generated). `CurveExprParser.hx` is generated by haxtraparse from the PEG grammar
   `core/grammar/curve.peg` and checked in (see §6a, *Other generated code*). The grammar's rule
   nesting gives the precedence: `Sum` (`+ -`) over `Product` (`* /`) over `Unary` (`Neg` /
   `Power`) over `Primary` (number, point curve, call, name, bracketed group). `^` is
   right-associative and binds tighter than unary minus (`-x^2` is `-(x^2)`). Point curves are
   `interp`, `smooth` or `hold` over `(x,y)` pairs; brackets and commas between pairs are optional.
   Grammar annotations shape the tree: `@skip` drops a match (whitespace, a `y =` prefix,
   punctuation), `@token` keeps it as one text leaf, `@inline` splices its children into the
   parent (so groups leave no node). The parser returns a tree of generic `PNode`s or a
   `ParseError` holding the farthest position reached and what was expected there.
2. **Compile** (hand-written, `Curve.hx`). `Curve.parse` maps the `PNode` tree to a typed
   `CurveNode` enum (`Num X Neg Add Sub Mul Div Pow Fn Points`), folding `+ -` and `* /` left
   and sorting point lists by x. It also checks what the grammar can't: `x` is the only
   variable, `pi` and `e` the only constants, and each built-in function (`log exp sqrt abs
   sin cos tan floor ceil pow min max steps quant clamp mix`, ...) gets its argument count. Every
   failure is a `CurveError` with a message and a character position, for text fields to show.
   Empty text, or a bare `y =`, is the straight curve `x`.
3. **Evaluate**. `map(x)` clamps the input to 0..1, walks the tree, and clamps the result to
   0..1 (a non-number, e.g. `log(0)`, gives 0). `interp` joins points with straight lines,
   `hold` steps, and `smooth` is a monotone cubic (Fritsch-Carlson tangents) that never
   overshoots its points. `sample(n)` gives values for drawing; `points()` / `fromPoints()`
   convert between a point curve and draggable points. Where the 0..1 output goes (CC, volts,
   a knob value) is the user's business, not the curve's.

On top of `Curve`:

- `LiveCurve` holds a curve being edited while music plays: `setText` swaps the curve only when
  the new text compiles; otherwise the old curve keeps playing and `draftText` / `error` are kept
  for the UI. Only `text` (the curve in use) is saved, so saved state always reloads.
- `KnobScale` uses curves for knob response (§14).
- `CurveEditorModel` is the editor's behaviour, laid out from a pop-up page (`docs/POPUPS.md`).

All of this is Haxe in the shared core: OpenFL and web run it directly, JUCE and Rack run the
same code compiled by hxcpp inside the app's control runner. There is no curve parser or
evaluator in C++. Tests: `core/test/test-curve-headless.hxml` and
`core/test/test-curve-editor-headless.hxml`.

---

## 4. Shared Haxe Lifecycle

### `SequencerCore`

`core/haxe/worldofcake/SequencerCore.hx` centralizes common sequencer lifecycle mechanics:

- `currentTime` and event queue storage
- `setPaused()` / `setMuted()` / `setTransportRunning()` and their queries, sharing one `flushOutput()` output-boundary helper
- `bindLifecycleControls()` / `applyLifecycleValue()` / `controlValue()` so panel pause/mute controls read and write the model flags
- finite-positive-delta guard in `advanceTime(delta)`, and splitting into steps no larger than `maxStepSeconds`
- `dirty` flag plus `consumeDirty()`
- `emitEvent()` gating: events are published only while unmuted, unpaused, and transport-running; pause/mute/transport-stop are output boundaries
- `CurrentlyPlaying` note-lifetime tracking so output boundaries flush outstanding note-offs
- event queue helpers (`hasEventBefore` / `getNextEvent` / `clearEvents`)
- `getLogicalTime()`
- `resyncTime()` / `resetTransport()` / `clearEvents()`; `resetTransport()` never changes the explicit pause/mute choices
- `getModelStatus()` / `markStateReplaced()` lifecycle revision tracking

Apps extend `SequencerCore` and implement their own model advancement, JSON schema, input behavior, and note/CC generation.

### `ComponentWorldBase`

`core/haxe/worldofcake/ui/ComponentWorldBase.hx` centralizes OpenFL world mechanics:

- window-to-panel mapper creation
- component list storage
- active component tracking during drags
- mouse down/drag/up routing
- default no-op keyboard handling
- `getView()`
- resize mapper replacement

Concrete worlds still own app composition: creating the sequencer, creating the view, building generated/app-specific components, and returning the concrete sequencer.

### `OpenFLAppBase`

`core/haxe/worldofcake/ui/OpenFLAppBase.hx` centralizes OpenFL `Main` boilerplate:

- extends `Sprite`
- waits for `ADDED_TO_STAGE`
- creates an `ISequencerWorld`
- adds the view sprite to the display list
- sets up `ResponsivePanelHost`
- starts the update timer, advancing by the real time measured between timer events
- advances the sequencer
- drains queued events to `MonitorInstrument`
- wires mouse down/move/up, optional keyboard input, resize, and enter-frame redraw

Per-app `*Main.hx` files are now small hook classes. They create the world, provide panel dimensions, and optionally customize keyboard translation.

---

## 5. OpenFL App Shell Pattern

Current OpenFL apps follow:

```text
*Main extends OpenFLAppBase
  -> creates *World
      -> extends ComponentWorldBase
      -> creates *Sequencer + *View + components
          -> *Sequencer extends SequencerCore
          -> *View implements IControlPanelView
```

Responsibilities:

- `Main`: OpenFL runtime shell only.
- `World`: app composition and component routing.
- `Sequencer`: musical state, timing, control semantics, event generation, state JSON.
- `View`: drawing and redraw UID policy.
- `Layout`: app-local layout facade over generated Layla output.

---

## 6. Layout Sources

Each app is defined once in `apps/<app>/app.edn` and adapted per target by an overlay and a layout (`<target>.edn`, `<target>.layla`); `APP_TARGETS.md` gives the design, the merge rules and the migration status. Within that:

- Layla owns spatial panel composition.
- companion EDN owns component metadata such as ranges, labels, colors, widget hints, target bindings, and behavior-facing labels/defaults. The EDN map key is the semantic identity source; the generator assigns app-local numeric control UIDs in layout order. Essential app controls such as reset, pause, toggles, and rotate buttons are spatial Layla components in the canonical OpenFL layout.
- generated Haxe code lives under `generated/<target>/haxe/generated/<app>/` (composition, layout constants, and control IDs such as `<App>ControlIdsGenerated.hx`; each directory also carries a copy of its placed geometry as `geometry.edn`). The package is `generated.<app>` in every target's tree; the build chooses the tree.
- app-local `*Layout.hx` files wrap generated layout constants and provide a stable app-facing layout API.
- maintained app code should not import `*LayoutGenerated` directly. The intentional exception is the app-local `*Layout.hx` facade. Maintained behavior code may use generated control-ID classes directly or through temporary app-local aliases during migration.
- app `World` classes may import generated `*CompositionGenerated` builders, because worlds are the OpenFL composition boundary.
- pop-ups are Layla pages too: in a pages document the first page is the main panel and the others are pop-ups, configured under `:pages` in the EDN and opened by a control's `:opens`. Shared pop-ups (the curve editor) live once in `core/popups/`. The generator emits each opened page as a `PopupLayout` (Haxe, `<App>PopupsGenerated`) and a `popup::Layout` (C++, in the control metadata); widgets find their parts by kind. See `POPUPS.md`.

### Labelled containers and boxes

A Layla container can be named with a `%label` as its first element, e.g. `<%red redspeed/knob>`. Labels share one namespace with leaf IDs. Layla itself attaches no meaning to a label; it is just a name in the layout.

In the WoC generator a label behaves like a leaf ID in two ways:

- the generator emits its geometry (`<LABEL>_X/_Y/_WIDTH/_HEIGHT` in the Haxe layout class, `k<Label>` in the JUCE layout header), whether or not the EDN mentions it;
- the EDN may give it a component entry. The only component kind allowed on a container is `:box`, a filled, optionally bordered rectangle drawn behind the container's contents. A container entry may also carry `:padding`, which insets the container's children (the box keeps the full rectangle).

```clojure
"red" {:kind :box :fill "0xD4473D" :fill-alpha 0.16 :border "0xD4473D" :border-alpha 0.55 :padding 6.0}
```

Nothing is inherited from a container: every control states its own `:colour`. Grouping one ball's controls in a coloured box is a Gbloink convention written in Gbloink's EDN, not a framework concept.

Targets: OpenFL compositions add a `PanelBox` before any control (so it sits behind them); JUCE layout headers carry a `kBoxes` table that editors paint with `jucehost::paintBoxes`; Rack panel SVGs get one `<rect id="box-<label>">` per box (from `:rack-components`).

### Text, optional knob labels, and icons

- `:text` is a static piece of text in a cell, e.g. a column heading (`{:kind :text :text "Speed"}`).
- A `:semantic-select` may give `:choice-range {:from 0 :to 127 :format "CC %d"}` instead of listing `:choices`: one choice per integer, valued by that integer (so the select sends the number itself). The compact presentation steps on click and scrolls on vertical drag.
- A TimeSlider track names its per-lane controls with `:channel-control`, `:cc-control` and `:label-control`; the generator emits them as `CHANNEL_UIDS`, `CC_UIDS` and `LABEL_UIDS` in track order.
- A knob's `:label` is its name (host parameter name, tooltip). `:show-label false` stops the panel drawing it under the knob; the default is to draw it.
- Buttons and toggles may name an `:icon` (`:reset`, `:pause`, `:mute`, `:walls`). Icons are defined once, as small op lists inside the generator; it copies the op list into the Haxe composition and the C++ control metadata, and turns it into SVG paths for Rack panels. OpenFL draws it with `IconPainter`, JUCE with `jucehost::drawIcon`. A control with an icon shows the icon instead of its label.

Examples:

- `apps/zewp/haxe/zewp/ZewpLayout.hx` wraps `generated.zewp.ZewpLayoutGenerated`.
- `apps/timeslider/haxe/timeslider/TimeSliderLayout.hx` wraps `generated.timeslider.TimeSliderLayoutGenerated` and generated TimeSlider track metadata. TimeSlider track objects store generated UIDs, while persisted state stores stable slot indexes.

Rack uses target-specific Layla/EDN layout variants because Rack panels need different proportions, output sockets, and control idioms. The Rack pair is a second layout source of truth for the Rack panel: the Rack generator emits the panel SVG and native `ModuleWidget` layout from the same geometry. Rack EDN may define output jacks and other Rack-only metadata that has no OpenFL counterpart.

Every Rack module has its Rack Layla/EDN pair (`apps/<app>/rack.edn`, `rack.layla`). Generation (`generate.ps1`/`generate.sh`, target `rack`) writes the panel SVG under `apps/<app>/rack/generated/` and native layout and output headers under `generated/rack/native/worldofcake/generated/rack/`. Rack draws its own panel, so every `rack.edn` sets `:generate-views false` and the generator renders only the app's model code (control IDs, metadata, pop-up layouts, and model data such as TimeSlider's lane count) from the resolved config. The generated SVG includes the Rack title/branding, all static text (as outlined paths) and panel-level visual regions; the native header supplies the geometry every Rack module places its params, sockets and play area from. No Rack module hard-codes panel positions. Rack-only output sockets remain in Rack EDN. Custom playfield drawing remains maintained C++.

All native control/layout C++ is generated from the Layla/EDN sources, never from the Haxe codebase. The generator emits, under each target's `generated/<target>/native/worldofcake/generated/`:

- `<app>/<App>ControlIdsGenerated.h`: numeric control UIDs from Layla (mirrors the same target's Haxe IDs).
- `<app>/<App>ControlMetadataGenerated.h`: semantic ranges, choices, labels, defaults (as values and, for knobs, as positions), units, and whether each knob is curved, from the EDN.
- `juce/<app>/LayoutGenerated.h`: JUCE panel widget geometry from the app's `juce` target (which extends `openfl`).
- `rack/<app>/<App>RackLayoutGenerated.h` and `<App>RackOutputsGenerated.h`: Rack panel geometry and output socket labels from the Rack Layla/EDN variant.

The `generated/` trees are generated output (gitignored, as are `apps/*/rack/generated/`) and are not hand-edited or treated as source. The maintained C++ is the shared bridge in `core/native/` (queues, thread, persistence, POD types, mapping helpers) and each app's runner, snapshot types and control-ID names in `apps/<app>/native/`.

---

## 6a. The Generator (`laylagen/`)

The declarative half of the codebase is *interpreted*, not compiled by hand. The
interpreter is the WorldOfCake generator: a Clojure program whose source lives in
`laylagen/` and whose distribution form is the committed JAR
(`vendor/layla/worldofcake-laylagen.jar`). It reads an app's EDN definition plus a
target overlay and a Layla layout, and emits the per-target Haxe, C++ and SVG that
the build then compiles. `APP_TARGETS.md` §5–§6 describe *what* it emits; this
section describes the code that does it and how a build flows through it.

### What lives in `laylagen/`

| Path | Role |
| --- | --- |
| `src/worldofcake/laylagen/main.clj` | CLI entry (`worldofcake.laylagen.main`): parses `--app`/`--target`/`--output`/`--check`, resolves the `(app, target)` config via `targets`, chooses full vs model-only generation, attaches the target's hxcpp `.hxml`, and writes/checks the output trees. |
| `src/worldofcake/laylagen/targets.clj` | Target resolution: reads `app.edn` + `<target>.edn`, follows the `:extends` chain, deep-merges overlays, expands `:repeat`/`{n}`/`[:palette …]`, and resolves `[:model k]` references. Merges the shared pop-up library (`core/popups/`) under the app's `:pages`. |
| `src/worldofcake/laylagen/core.clj` | The main generator. `parse-and-generate` parses the Layla layout, validates the config (generator version, IDs, boxes, outputs), assigns control UIDs in layout order, and renders Haxe (composition, layout, control IDs, model) plus C++ (control IDs, control metadata, JUCE layout). `generate-model` renders only model/IDs/metadata, for `:generate-views false` targets such as Rack. `resolve-popups` checks and lays out the pop-up pages controls open (`POPUPS.md`). Also emits the hxcpp `.hxml`. |
| `src/worldofcake/laylagen/rack_layout_generate.clj` | Rack panel SVG and native module layout from the Rack Layla/EDN pair. |
| `src/worldofcake/laylagen/rack_metadata_generate.clj` | Rack control/output metadata headers. |
| `src/worldofcake/laylagen/rack_metadata_check.clj` | `--check` pass: verifies generated Rack metadata against the module source. |
| `src/worldofcake/laylagen/svg_text.clj` | Turns panel text into outlined SVG paths for Rack panels. |
| `src/worldofcake/laylagen/apps.clj` | Validates the app manifests and writes the app registry `generated/apps/apps.{sh,json,cmake}` (§2a). |
| `src/worldofcake/laylagen/icons.clj` | Icon op-list definitions, shared by the Haxe, C++ and SVG emitters. |
| `test/worldofcake/laylagen/` | Generator tests (manifests, config resolution, generation, pop-ups, Rack output); run with `clojure -M:test` in `laylagen/`. |
| `deps.edn` | Clojure + Instaparse dependencies (development time only). |
| `WorldOfCakeLaylagenMain.java` | JAR `Main-Class` launcher that delegates to `clojure.main -m worldofcake.laylagen.main`. |
| `package-worldofcake-laylagen.sh` | Rebuilds the JAR from `laylagen/` source + the external Layla checkout + Maven deps. Requires `LAYLA_ROOT`. |

### The generation pipeline

A build pass is two stages, driven by `generate.sh` (Linux) / `generate.ps1` (Windows):

1. **Resolve.** `targets.clj` merges `app.edn` with the target overlay chain
   (`<target>.edn` and its `:extends` ancestors), expands repetition and resolves
   model references, producing one *resolved config* per `(app, target)` pair.
2. **Generate.** `main.clj` dispatches the resolved config to the right generator:

   - OpenFL/JUCE: `core.clj` emits Haxe classes and the native C++ control-ID,
     control-metadata and JUCE-layout headers into `generated/<target>/`.
   - Rack: the OpenFL/JUCE pass runs first with model code only (because
     `rack.edn` sets `:generate-views false`); `generate.sh` then runs
     `rack_layout_generate.clj` (panel SVG into `apps/<app>/rack/generated/`)
     and `rack_metadata_generate.clj` (layout/output headers).

   Generation is deterministic and idempotent; `--check` verifies the tree is up
   to date without writing.

3. **Compile.** Each target's build compiles against only its own generated tree —
   Haxe classpath and C++ include paths point at `generated/<target>/`. See
   `APP_TARGETS.md` §6 for the per-target table and `BUILD_INSTRUCTIONS.md` for
   the exact commands.

### Other generated code

The curve expression parser (§3, *Curves*) is generated by a different tool, haxtraparse, from
`core/grammar/curve.peg`. Unlike the laylagen output it is checked in
(`core/haxe/worldofcake/curve/CurveExprParser.hx`), because it changes only when the grammar
does; builds never run haxtraparse. To regenerate after a grammar change, see
`BUILD_INSTRUCTIONS.md`, *Curve expression parser*.

### Distribution model

The generator source is tracked in this repository. The JAR is its *prebuilt*
form, committed so consumers need only a Java 11+ runtime and never a Clojure
toolchain. The JAR is rebuilt only when the generator source or the generic Layla
language changes (`laylagen/package-worldofcake-laylagen.sh`).

---

## 7. Coordinate System and Mapping

The code uses three explicit point types:

- `WindowPoint`: host/window/design coordinates after OpenFL stage coordinates have been normalized by `ResponsivePanelHost`.
- `PanelPoint`: logical control-panel coordinates.
- `LocalPoint`: coordinates inside a specific component.

Mapping classes:

- `OneDMapper`: linear range map.
- `CoordinateMapper`: 2D map between rectangular spaces.
- `ComposedCoordinateMapper`: mapper composition.

Component input flow:

1. OpenFL `MouseEvent` provides `stageX/stageY`.
2. `ResponsivePanelHost.stageToDesign(...)` returns a `WindowPoint`.
3. `OpenFLAppBase` passes that to `world.handleMouseDown/Drag/Up(...)`.
4. `ComponentWorldBase` asks components to handle the `WindowPoint`.
5. `ComponentCommon` maps `WindowPoint -> PanelPoint -> LocalPoint`.
6. The sequencer receives `uid` plus component-local `LocalPoint`.

This is why component UIDs matter: the sequencer receives a local point whose meaning is scoped by the component that produced it.

---

## 8. Reusable UI Component Model

Defined in `core/haxe/worldofcake/ui/`:

- `IComponent`: common API for coordinate conversion, hit-testing, and input handlers.
- `ComponentCommon`: shared mapping/hit-test implementation used by concrete components via composition.
- `PlayArea`: rectangular interaction region that forwards local mouse input.
- `Slider`: value control that maps local coordinates to numeric ranges and emits `newValue(uid, value)`.
- `Knob`: circular value control for music-software-style parameter editing; targets such as Rack/VST may render the same generated control with native knobs.
- `Button`: momentary command control that emits `buttonPressed(uid)`.
- `Toggle`: binary value control that emits `newValue(uid, 0/1)`. When the sequencer owns the value (`controlValue(uid)` is non-null, e.g. pause/mute) the toggle only displays it, refreshing each frame, and a click requests the opposite of the model's value. Otherwise it keeps a local value.
- `SemanticSelect`: selection control over named choices that emits `newValue(uid, index)`.
- `TextInput`: text entry control that emits `textSubmitted(uid, text)`.
- `PianoRoll`: score/note editing surface.
- `PanelTitle` / `PanelStatus`: static panel chrome.
- `PanelBox` / `PanelText`: a labelled container's `:box`, and static `:text` (§6).
- `Chrome`: the colours and drawing shared by the widgets; `IconPainter` draws the shared icons.
- `CurveButton`: shows a curve the model owns (read through `ICurveSource.curveState(uid)`) and opens a `CurveEditor` over the panel; the editor draws a `worldofcake.curve.CurveEditorModel` laid out from its pop-up page (`POPUPS.md`) and submits curve text.
- `IOverlayOwner`: a component that can open a pop-up over the panel. While the pop-up is open the world sends it every press first, and a press outside closes it.
- `IDisplayWidget` with `worldofcake.DisplaySource`: input-free widgets showing data the model keeps for them (e.g. `PitchClassWheel`, from a `PitchClassProfile`), declared in EDN as display components and refreshed every frame.
- `ControlValueViewBase`: shared base for views that repaint value controls.
- `IValueControl`: common value-control contract implemented by value widgets.
- `ResponsivePanelHost`: scales the design-size panel to the stage (§7).

The web target has Canvas2D ports of these widgets with the same constructors in `core/web/haxe/worldofcake/web/ui/` (§12b). `core/haxe/worldofcake/visuals/` holds an experimental OpenFL-only GPU trail surface (`GpuTrailSurface`).

TimeSlider uses app-local `TimeSliderTrackComponent` instances instead of the generic `Slider`, because its tracks have custom musical semantics: vertical position chooses target CC value and horizontal position chooses travel time.

---

## 9. Sequencer/Event/Redraw Flow

OpenFL runtime flow:

1. `OpenFLAppBase` timer tick calls `world.getSequencer().advanceTime(delta)` with the real elapsed time.
2. The sequencer mutates internal state and queues musical `Event`s.
3. `OpenFLAppBase` drains ready events via `hasEventBefore/getNextEvent`.
4. Events are sent to `MonitorInstrument` unless built in preview mode.
5. On `ENTER_FRAME`, `OpenFLAppBase` calls `world.getView().redrawDirty()`.
6. Each view decides which UIDs need redrawing and calls its own `redraw(uid)` as needed.

This keeps event generation, host event draining, and drawing policy separated.

Musical event generation belongs to the sequencer/control path; views publish redraw dirtiness but must not be required for audio/MIDI generation.

---

## 10. App Modules

Current app modules:

- `gbloink`: bouncing balls plus block interactions; emits note events.
- `zewp`: moving line agents with obstacle interactions; emits CC events based on positions.
- `kdiagram`: graph-based cursor walkers; emits position CC and note events on node arrivals.
- `tileland`: Truchet-tile maze cursors; emits CC/control-style streams.
- `timeslider`: parallel time-to-target lanes (8 on OpenFL, JUCE and web, 4 on Rack), each with an editable curve; emits CC events while sliders move.
- `goldenpond`: text-driven multi-part looping note sequencer with score compilation and harmonic input-note correction.

Goldenpond is a full peer app, but its sequencer is derived from the external Goldenpond library, which is developed in its own project. When that upstream library changes, it is re-imported into this repository; developing the upstream library is out of scope for WorldOfCake. The reusable playback core has already been extracted into `core/haxe/worldofcake/LoopingNotePlayer.hx` (with `SequenceNote`/`SequenceNoteEvent`/`SequenceSnapshot`), so only the app-specific part remains in `apps/goldenpond/haxe/goldenpond/`.

Each app owns:

- domain state and update rules in its sequencer
- app-specific rendering in its view
- component composition and input routing in its world
- app-facing layout constants in its `*Layout.hx` wrapper
- manual state JSON schema and serializer
- host-specific output interpretation where needed

---

## 11. Native Host Boundary

Native host integration is the Haxe harnesses in `core/haxe/worldofcake/bridge/`, the shared C++ in `core/native/`, and each app's runner in `apps/<app>/native/`.

Key pieces:

- `core/haxe/worldofcake/bridge/SequencerHarness.hx`: shared harness base owning one `ISequencer` and exposing its lifecycle (time, transport, reset, pause, mute, persistence, model status) to C++.
- `core/haxe/worldofcake/bridge/<App>Harness.hx`: per-app harnesses extending `SequencerHarness`; they construct the app model and add only app-specific calls. (They are due to move to `apps/<app>/haxe/` with a package rename; see `CODEBASE_LAYOUT.md`.)
- `apps/<app>/native/<App>ControlRunner.{h,cpp}`: the app's runner (harness creation, app command dispatch, snapshot capture, event draining), with its snapshot types in `<App>BridgeTypes.h` and the names its native code uses for generated control IDs in `<App>ControlIds.h`.
- `core/native/ControlThread`: background control cadence and hxcpp thread attachment.
- `core/native/ControlRunnerBase.h`: shared C++ runner shell for command queues, thread lifecycle, persistence requests, command drop counters, logical-time storage, and real-time-safe copies of the model's pause/mute flags (`isModelPaused()` / `isModelMuted()`).
- `core/native/NoteOutputScheduler.h`: the one audio-thread note output object every host adapter uses (Rack and JUCE). It delivers model events on the host clock in timestamp order, emits late events immediately, never drops a note-off, tracks sounding notes (Rack gates are derived from it), and offers `releaseAll()` for host discontinuities the model cannot see (play/stop, seeks, `prepareToPlay`). Adapters do not flush notes on pause/mute/reset; the model does.
- `core/native/HarnessControlRunner.h`: template layer owning the harness pointer; it applies lifecycle commands for every app and refreshes the pause/mute flags after each command drain. Concrete runners implement only `applyAppCommand`.
- `core/native/SpscRingBuffer.h`: bounded single-producer/single-consumer queues.
- `core/native/StatePersistence.h`: native persistence request/response transport (header-only).
- `core/native/WorldOfCakeBridgeTypes.h`: POD command/snapshot/event types shared across runners and hosts.
- `core/native/HaxeRuntimeBoot.h`: boots the hxcpp library exactly once and releases the loader thread's top-of-stack registration (required for Rack's plugin-loading thread).
- `core/native/WorldOfCakeOutputMapping.h`: shared normalized↔MIDI↔CV conversion helpers used by native hosts.

The generated C++ under `generated/<target>/native/worldofcake/generated/` (control IDs, control metadata, Rack layout/outputs, and JUCE layout) is produced from the Layla/EDN sources, not from the Haxe codebase; see §6. The maintained C++ lives in `core/native/` and `apps/<app>/native/`; its unit tests are `core/test/native/*_test.cpp` and `apps/<app>/test/native/*_test.cpp`.

The real-time host/audio side must not call into Haxe, allocate through Haxe, render, or take a Haxe/UI mutex. Native runners advance Haxe on the control side and publish prepared native events/snapshots for host consumption.

### Thread and queue contract

Each [`ControlRunnerBase`](../core/native/ControlRunnerBase.h) owns one [`ControlThread`](../core/native/ControlThread.h) and two bounded [`SpscRingBuffer<ControlCommand, 64>`](../core/native/SpscRingBuffer.h) queues:

```text
JUCE editor / Rack UI  ──GUI queue──┐
Rack audio/host thread ──host queue─┼─> control thread -> Haxe harness/model
                                    │
control thread -> prepared-event queue / native visual snapshot
                                    └─> host audio/UI consumers
```

- The GUI/editor and host/audio sides are the producers for their respective command queues; the control thread is the sole consumer. The shared command/event structures are defined in [`WorldOfCakeBridgeTypes.h`](../core/native/WorldOfCakeBridgeTypes.h).
- Host commands are drained before GUI commands on each control tick, so transport, MIDI, CV, and reset commands get priority over UI gestures.
- Commands are fixed-size POD values. Text submission uses the fixed 256-byte buffer in `ControlCommand`; pointers, Haxe objects, STL containers, and UI objects must never cross an SPSC queue.
- Lifecycle commands (`CommandKind::setPaused`, `setMuted`, `reset`, built with `pauseCommand()` / `muteCommand()` / `resetCommand()`) need no app control ID; hosts use them for every app. Other commands carry app-local control UIDs.
- Adapters never keep their own pause/mute state. Editors display the snapshot's `paused` / `muted` and request the opposite; audio threads read `isModelPaused()` / `isModelMuted()`. A host widget whose value the host itself persists (a Rack latch param) only forwards user changes and is restored from the model on patch load.
- A full queue drops the command and increments its separate drop counter. High-water marks are recorded for diagnostics; queues are not resized or dynamically allocated from the real-time path.
- Musical events are drained from Haxe by the control thread into prepared native event queues. The audio thread only pops POD `PreparedEvent` values and schedules/outputs them; see the per-app runners such as [`GbloinkControlRunner.cpp`](../apps/gbloink/native/GbloinkControlRunner.cpp) and [`GoldenpondControlRunner.cpp`](../apps/goldenpond/native/GoldenpondControlRunner.cpp).
- Visual snapshots are published as native immutable-by-convention snapshots. UI code copies/reads the latest snapshot and never enters Haxe.
- Host transport time, epoch, running state, and BPM are latest-value atomics/mailboxes, not command queues. Publishing a host time enables the runner’s authoritative-clock mode; omitting it leaves the runner in its adapter default (Rack Goldenpond currently free-runs).
- Persistence export/import is request/response transport through [`StatePersistence`](../core/native/StatePersistence.h); serialization and Haxe model replacement occur on the control thread, never in the audio callback.
- [`ControlThread.cpp`](../core/native/ControlThread.cpp) attaches the worker to hxcpp, runs setup/model creation, ticks at the configured cadence, performs teardown, and joins before runner destruction. Native module destructors must stop the runner before releasing their harness or queues.

Representative host consumers are [`Gbloink.cpp`](../apps/gbloink/rack/src/Gbloink.cpp) for Rack and [`PluginProcessor.cpp`](../apps/gbloink/juce/PluginProcessor.cpp) for JUCE/VST. Their audio/process callbacks consume native events and publish latest-value transport state; they do not call Haxe directly.

Every app has a native runner using the shared runner pattern. App-specific code remains responsible for harness creation, app command dispatch, snapshot capture/publication, event draining, and any app-specific diagnostics.

---

## 12. Rack Target

The Rack target's shared parts live in `core/rack/`; each module lives in `apps/<app>/rack/`.

Current shape:

- each module has a small Rack C++ shell under `apps/<app>/rack/src/`, with a declarative `Makefile` that sets `WOC_MODULE` and `WOC_RUNNER_CPP` and includes `core/rack/common/plugin.mk` (some add an app-specific `*Persistence.cpp` such as `KDiagramPersistence.cpp`).
- shared Rack helpers live under `core/rack/common/`.
- `core/rack/common/plugin.mk` owns shared build rules.
- `core/rack/common/WocRackTiming.hpp` owns the current Rack control/logical timing policy.
- `core/rack/common/WocRackTransport.hpp` owns button edge helpers and turns pause/mute latches and the reset button into lifecycle commands.
- `core/rack/common/WocRackParamSync.hpp` owns repeated Rack-param-to-WoC-control mirroring helpers.
- `core/rack/common/WocRackStateJson.hpp` owns Rack↔JSON persistence wrapping for the app-owned state JSON.
- `core/rack/common/WocRackVoltage.hpp` owns MIDI↔CV/gate conversion on top of `WorldOfCakeOutputMapping.h`.
- `core/rack/common/WocRackCurveMenu.hpp` presents a curve editor pop-up as a Rack context menu (the `:menu` presentation, `POPUPS.md`).
- `generated/<target>/haxe/generated/<app>/<App>ControlIdsGenerated.hx` contains generated Haxe control IDs and generated OpenFL redraw-control UID lists for redrawable controls such as sliders, semantic selects, and knobs. Views use those lists, while app-specific draw dispatch remains handwritten.
- `generated/<target>/native/worldofcake/generated/<app>/<App>ControlIdsGenerated.h` contains generated C++ control IDs for Layla/EDN components, including buttons, toggles, knobs, sliders, selectors, play areas, and TimeSlider tracks. Each app's `apps/<app>/native/<App>ControlIds.h` includes them and adds the names and grouping helpers its native code uses; there is no cross-app control-ID header.
- generated hxcpp output, Rack object files, module binaries, and package output are written under `build/vcvrack/<module>/<platform>/`.
- `core/rack/install_linux_local.sh` builds and installs Linux modules into the local Rack plugin folder.

- panel artwork is the generated `apps/<app>/rack/generated/<Slug>.svg`; module C++ takes positions from `<App>RackLayoutGenerated.h`. Static panel text is flattened to SVG paths by the generator (decided; see `WRITING_WOC_APPS.md` §9.3), never drawn in module C++.

Rack uses the native runner boundary, not the obsolete direct-Haxe `*RackApi` approach. Audio processing consumes native snapshots/events produced by the control runner.

Rack `ParamId`, `InputId`, `OutputId`, and `LightId` values remain Rack-local host identifiers. Where a Rack parameter controls WoC behavior, the Rack shell maps from the Rack-local ID to the app-local WoC control UID through named constants and common sync helpers. Rack output sockets remain target-specific host metadata rather than OpenFL components.

Windows and Linux builds use the same module Makefiles with platform-specific Rack SDK defaults and artifact platform markers. Linux has been verified in this workspace; Windows/MSYS2 remains a separate verification step when working on Windows.

## 12a. JUCE/VST3 Target

The JUCE target's shared parts live in `core/juce/` (`CMakeLists.txt`, `build-windows.ps1`, `common/`); each plugin lives in `apps/<app>/juce/` and is added by its `plugin.cmake`. It produces VST3 and standalone builds of Gbloink, Goldenpond, K-Diagram, TimeSliders and Zewp (TileLand has no JUCE target). Builds are Windows-only for now. Its architecture mirrors Rack at the native boundary:

- the Haxe app model remains authoritative for sequencing, controls, state, and event semantics;
- the app's harness (`core/haxe/worldofcake/bridge/<App>Harness.hx`) owns the model instance on the control thread;
- the app's runner (`apps/<app>/native/<App>ControlRunner`) advances Haxe away from the audio thread and publishes prepared MIDI/events plus immutable visual snapshots;
- JUCE processors consume native events in `processBlock`, while JUCE editors render generated layout metadata and use host-native widgets only as the platform presentation layer;
- generated control metadata supplies semantic ranges, choices, labels, units, and defaults; JUCE must not maintain a second hand-written semantic table;
- coordinate conversion uses the shared WorldOfCake/native coordinate mapper, with only JUCE component/window conversion at the edge;
- generated JUCE panel geometry lives in `generated/juce/native/worldofcake/generated/juce/<app>/LayoutGenerated.h` (Layla/EDN-derived, not Haxe-derived); shared JUCE helpers live in `core/juce/common/`: `WocJuceCoordinateMapper.h`, `WocJuceEditorSupport.h` (styling and layout to match OpenFL), `WocJuceControlOutputs.h` (control outputs as host parameters) and `WocJuceCurveWidgets.h` (curve buttons and the curve editor callout, laid out from its pop-up page); note output uses the host-neutral `NoteOutputScheduler` (§11).

VST transport policy is adapter-owned. Gbloink and K-Diagram are free-running models gated by DAW play/stop; Goldenpond follows DAW transport position/BPM; TimeSliders remain gesture-driven unless a future policy explicitly opts them into transport. Mute suppresses emitted musical events; pause stops model advancement; transport stop is a separate host gate.

---

## 12b. Web Target

The `web` target builds plain-JavaScript panels (used by the website previews and the Strudel
integration in `for-distribution/strudel/`). `APP_TARGETS.md` §8a has the details.

- `apps/<app>/web.edn` extends `openfl`, so the web panel is the OpenFL panel; it swaps in the
  Canvas2D widgets (`core/web/haxe/worldofcake/web/ui/`) and the app's web view.
- `apps/<app>/web/haxe/<app>/web/<App>Web.hx` extends the app's harness and exposes events,
  control outputs and a plain-data snapshot to JavaScript; `<App>WebView.hx` draws the play area
  from that snapshot.
- `WoC.Panel` (`core/web/haxe/worldofcake/web/WebPanel.hx`) hosts a panel in a canvas.
- `core/web/build-web.sh` generates the web tree, compiles `build/web/woc.js` and runs the Node
  smoke test; `core/web/play.html` shows the panels live.
- Apps with a web target are those whose manifest lists `:web` (Gbloink, K-Diagram, TimeSlider).

## 13. Build and Verification

Common checks:

- Everything on Linux: `./rebuild_all_linux.sh` (Windows: `rebuild_all_windows.ps1`).
- OpenFL app build: `lime build apps/<app>/openfl/project.xml neko`, or build and run with `./runapp <app>`.
- Cross-app Haxe tests: `haxe core/test/<suite>.hxml`; an app's: `haxe apps/<app>/test/test-<app>-headless.hxml` (and `-native.hxml` where present).
- Native C++ unit tests: `core/test/native/*_test.cpp` (coordinates, output mapping, note scheduler) and `apps/<app>/test/native/*ControlMetadata_test.cpp`.
- Native harness/stress tests: `apps/gbloink/test/native/GbloinkHarness.cpp` and `apps/goldenpond/test/native/GoldenpondRackStress.cpp` (see `apps/goldenpond/test/native/GOLDENPOND_RACK_STRESS.md`).
- Web bundle and smoke test: `core/web/build-web.sh`.
- Generator tests: `clojure -M:test` in `laylagen/`.
- Rack all-modules build: `core/rack/build_all.sh`.
- Linux local Rack install: `core/rack/install_linux_local.sh`.
- Windows Rack all-modules clean build/install: `powershell -NoProfile -ExecutionPolicy Bypass -File .\core\rack\build-all-rack-windows.ps1 -Clean -Install`.
- Windows per-module Rack build/install: `powershell -NoProfile -ExecutionPolicy Bypass -File .\core\rack\build-rack-windows.ps1 -Module <gbloink|goldenpond|kdiagram|tileland|timeslider|zewp> -Clean -Install`.
- Windows JUCE/VST build: `powershell -NoProfile -ExecutionPolicy Bypass -File .\core\juce\build-windows.ps1 -Plugin <Gbloink|Goldenpond|TimeSliders|KDiagram|Zewp> -Target <target>`; VST3 artifacts are under `build/juce/cmake-vs2022/<target>_artefacts/Release/VST3/`.
- VST3 installation is host-independent: copy the resulting `.vst3` bundle to `C:\Program Files\Common Files\VST3` (or another scanned VST3 directory), then rescan the host. Preserve older bundles under distinct names only when historical comparison is intentional.

Avoid running multiple `lime build ... neko` commands in parallel. Lime can collide on shared generated output such as `ApplicationMain.n`; rerun the failed app alone if that happens.

---

## 14. Constraints and Open Questions

Current constraints:

- OpenFL is the reference UI implementation, but Rack needs target-specific panel variants.
- JUCE/VST3 integration is implemented (`core/juce/`, `apps/<app>/juce/`) for Gbloink, Goldenpond, K-Diagram, TimeSliders and Zewp, and builds on Windows only. VST editors must consume generated canonical OpenFL layout metadata and reuse the shared native bridge and coordinate mapper; JUCE-specific code is limited to host widgets, drawing, and MIDI/audio integration.
- Windows Rack builds need verification on Windows/MSYS2 after Linux-side changes.
- Resize currently replaces world mappers, but existing component instances may retain the mapper they were constructed with. This deserves a focused pass before relying heavily on dynamic resize behavior.
- Output semantics differ by host: MIDI/MIDI-CC are the base assumption, while Rack exposes gates/CV whose musical meaning is user-patched.
- OpenFL component UIDs are generated from Layla/EDN for the full canonical app UI. Rack control IDs for Rack-visible components are generated from the Rack Layla/EDN variant; Rack output/socket IDs remain Rack-local because sockets are physical host connection points.
- The Layla/EDN generator (the `laylagen` tool, distributed as `vendor/layla/worldofcake-laylagen.jar`) is an offline build-time generator; its source lives in `laylagen/`, and only the generic Layla language is an external checkout. A complete rebuild regenerates OpenFL Haxe composition/ID files, native C++ control-ID and metadata headers (from Layla/EDN, not from Haxe), JUCE layout headers, Rack metadata/layout headers, and Rack SVGs before compiling targets. Generated files are not hand-edited or treated as source; the per-target `generated/` trees are gitignored.
- The generation pass also emits target-neutral native control metadata (`*ControlMetadataGenerated.h`) from the EDN component semantics. This is the common contract consumed by Rack and JUCE/VST adapters for ranges, choices, labels, defaults, and text values. Host adapters may translate that contract into Rack parameters or JUCE widgets, but must not duplicate the semantic tables. Host-only concerns (Rack sockets/panel geometry, JUCE widget classes and host I/O) remain outside this common metadata layer.
- Knob curves (linear, logarithmic, or a curve expression such as `pow(x, 2)`) are worked out only in Haxe, by `worldofcake.curve.KnobScale`. OpenFL and web knobs use it directly. The generated `knobScales()` (in each app's `*ControlIdsGenerated.hx`) gives the native harness one per knob. Knob metadata marks a knob `curved` when its value isn't linear in its position. A native host (Rack, JUCE) then works in positions: it sends the 0..1 position with a `setKnobPosition` command (the harness turns it into a value), and it shows or restores the position the model publishes in its snapshot (the harness's `knobPosition`). The metadata's `defaultPosition` is where a Rack parameter starts. Linear knobs keep working in values from minimum to maximum. No curve maths lives in C++.
- Curves a user edits (TimeSlider's lane curves; how curve text is parsed and evaluated is in §3, *Curves*) belong to the model as text, held in a `worldofcake.curve.LiveCurve`: a formula with a mistake keeps the last good curve playing, and only the curve in use is saved. A `:curve-button` reads its curve through `ICurveSource.curveState(uid)` and changes it by submitting curve text, so native hosts change curves with the existing text command. The editor's layout and behaviour (graph, draggable points, presets, formula field) are in `worldofcake.curve.CurveEditorModel`, which the OpenFL and web editors draw. Native snapshots carry each curve's text, draft, error and 65 samples (re-sampled only when the curve changes), plus the presets; the JUCE editor shows the graph, presets and formula in a callout, and Rack offers formula and presets in a menu. Points are dragged only in the Haxe editors. A curve drawn by hand is saved as `interp(...)` points (at most 12, so its text fits a native text command).
- Control metadata also carries semantic `unit` and `output` tags (for example `speed`/`midi-note`, `midi-velocity`/`midi-note`, or `bpm`/`transport`). These tags describe the WorldOfCake meaning and intended musical destination; they are not Rack or JUCE parameter IDs and do not replace host-specific output wiring.
- JUCE transport policy is adapter-owned: free-running generators such as Gbloink and K-Diagram should pause/resume with DAW play/stop without seeking to host position; clocked sequencers such as Goldenpond should follow host play/stop and transport position; gesture-driven sequencers such as TimeSliders may remain independent of transport. Shared host transport plumbing must expose these as explicit policies rather than adding host conditionals to Haxe sequencers.
- VST persistence is host-state persistence: JUCE saves the app-owned state JSON plus adapter state and restores it before the editor is expected to render. The editor must redraw from the restored visual snapshot; it must not infer readiness from empty patterns, notes, or text fields.
- Rack persistence uses Rack's `dataToJson`/`dataFromJson` boundary and transports the app-owned state JSON through the native runner. It must not use Haxe reflection-based generic serialization for app state.
- Rack clock policy: Rack has no universal musical transport clock. Goldenpond currently runs free-running from the Rack audio callback by default, using its own BPM/model timing. The Rack adapter must not publish a synthetic host transport clock unless an actual clock/transport input is implemented. External clock input (pulse counting, reset/start, and optional BPM estimation) is planned as a future adapter feature.

Open design questions:

- how much app definition can become host-neutral before OpenFL/Rack/VST differences make that abstraction counterproductive;
- how to formalize output semantics across MIDI, CV/gate, and future hosts;
- how to treat Goldenpond as a derivative of an external, separately-developed library while keeping its shared playback core (`LoopingNotePlayer` and friends) reusable here.

---

## 15. Recommended Mental Model

Treat WorldOfCake as:

- a Haxe sequencer/control framework (`core/haxe/worldofcake`),
- an OpenFL reference UI layer (`core/haxe/worldofcake/ui` plus app views/worlds),
- a native bridge layer for real-time hosts (`core/native/`, the harnesses in `core/haxe/worldofcake/bridge/`, each app's `apps/<app>/native/`),
- shared target infrastructure (`core/rack/`, `core/juce/`, `core/web/`) and per-app target shells (`apps/<app>/rack/`, `apps/<app>/juce/`, `apps/<app>/web/`),
- an EDN/Layla generator (`laylagen/`) that writes everything the two descriptions determine,
- and a set of independent musical experiments sharing the same lifecycle contracts.

The framework should remove host, timing, persistence, coordinate, and lifecycle boilerplate. It should not merge away the distinct musical identities of Gbloink, Zewp, KDiagram, TileLand, TimeSlider, or Goldenpond (whose sequencer is derived from the external Goldenpond library and re-imported when that library changes).
