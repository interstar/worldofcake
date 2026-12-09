# Guide: Adapting a World of Cake app to VCV Rack

> **Start with [`WRITING_WOC_APPS.md`](WRITING_WOC_APPS.md)**, which defines how Rack panels are described (`apps/<app>/rack.edn` + `rack.layla`), generated (SVG, layout and output headers), and how panel text is made (§9.3). This guide covers Rack C++ and build pitfalls only; where its panel advice differs, `WRITING_WOC_APPS.md` wins.

This is a **practical companion** to `WRITING_WOC_APPS.md` and `APP_TARGETS.md` (*Rack outputs and voltages*). It captures the current runner-based Rack architecture. Older Rack ports called Haxe directly from `Module::process()` under a mutex; that approach is now historical and should not be copied.

**Reference implementations:** the six modules in `apps/<app>/rack/`: `gbloink`, `zewp`, `kdiagram`, `tileland`, `timeslider` and `goldenpond`. Each has a `Makefile`, `src/`, `res/` and `plugin.json`. Shared Rack code and scripts are in `core/rack/`.

---

## 1. What stays in Haxe vs what you rewrite

| Keep in Haxe (`core/haxe/`, `apps/<app>/haxe/`) | Implement in Rack (C++ / widgets) |
|----------------------------------------|-------------------------------------|
| Sequencer state, `advanceTime`, event queue | Shared native control runner, Rack output adapter, jack voltages |
| `IControlPanel` / `ISequencerControl` entry points (`mouseDown`, `newValue`, …) | Rack UI maps mouse/params to bounded runner commands with **local coordinates** matching the OpenFL “world” space |
| `worldofcake.Event` and note/CC semantics | Drain events in `process()` → gates, 1 V/oct CV, etc. |
| Domain types (`LocalPoint`, `LocalRect`, scales, …) | Panel SVG, NanoVG playfield, screws, params |

**Rule:** no `#if cpp` hacks in shared WoC code to “fix physics for Rack”. Behaviour belongs in the Haxe model and shared runner; host-specific code adapts controls, output voltages, scheduling, and panel presentation.

---

## 2. Repo layout for a new module

Create `apps/<app>/rack/` beside the app's other target shells (and add `:rack {}` to the app's `manifest.edn` targets):

- `Makefile` — a few declarations (`WOC_MODULE`, `WOC_RUNNER_CPP`, `DISTRIBUTABLES += generated`), then `include ../../../core/rack/common/plugin.mk` (see §4).
- `plugin.json` — unique plugin **slug** and module entry.
- `src/` — only Rack glue (`plugin.cpp`, `YourModule.cpp`, …).
- `generated/<Slug>.svg` — the panel, **generated** from `apps/<app>/rack.edn` + `rack.layla` (gitignored build output); `res/` only for extra assets.
- hxcpp output is written under `build/vcvrack/<module>/<platform>/`; **do not hand-edit** generated C++; `clean` must delete the object directory when the Haxe graph changes.

The module has no hand-written hxml. The generator writes `generated/rack/haxe/<app>.hxml` from the app's metadata: `core/haxe`, `apps/<app>/haxe` and `generated/rack/haxe` on the classpath, compiling `worldofcake.bridge.<Name>Harness` (see *Haxe build files* in `BUILD_INSTRUCTIONS.md`). `plugin.mk` finds it from `WOC_MODULE`. Legacy direct-Haxe facades have been removed; new work should extend the harness path instead.

---

## 3. Haxe bridge and native runner

Each Rack module should use the shared runner boundary:

- Haxe harness class `worldofcake.bridge.<App>Harness`: for a new app in `apps/<app>/haxe/worldofcake/bridge/` (the six older apps' harnesses are still in `core/haxe/worldofcake/bridge/`).
- Native app runner in `apps/<app>/native/` (`<App>ControlRunner.*`, `<App>BridgeTypes.h`, `<App>ControlIds.h`), on the shared `core/native/`.
- Shared `ControlThread`, bounded queues, prepared events, control snapshots, visual snapshots, and persistence mailboxes.
- Rack `process()` enqueues host commands and consumes prepared native data. It does not enter Haxe.
- Rack playfield widgets enqueue GUI commands and draw from copied visual snapshots. They do not inspect live Haxe objects.

When you add new core features, extend the Haxe model and harness first, then wire Rack params or widgets to runner commands.

**`ISequencer` transport:** Pause, mute and reset go through the runner's commands (`pauseCommand(bool)`, `muteCommand(bool)`, `resetCommand()` in `WorldOfCakeBridgeTypes.h`), which call the model's `setPaused`, `setMuted` and `reset()`. The model owns those flags; the Rack widget shows them from the visual snapshot rather than keeping target-only state. That keeps OpenFL, Rack, and VST on the same semantics.

**`ISequencer` persistence:** Implement `exportStateJson()` / `importStateJson()` on the sequencer; the Rack module saves one string (e.g. under a `stateJson` key in `dataToJson`) and restores it in `dataFromJson`. The JSON shape is **app-defined** (include `"v"` when you evolve it). State goes through the runner (`exportStateJson()` / `importStateJson()` on the `*ControlRunner`), never by touching the Haxe object from Rack threads. After an import, align any **host-side** state with the model: e.g. reset your event-scheduler clock to the model's logical time, and **push loaded values into Rack `Param`s** (scale selector, knobs) so the next parameter sync does not send stale values back to the model. **Gbloink** also keeps legacy load of `blocksJson` for older patches; new saves use `stateJson` (balls, pause, scale, logical time, blocks).

---

## 4. Makefile essentials (Linux and Windows)

On Windows, use `core/rack/build-rack-windows.ps1`. It invokes Haxe from PowerShell, where the installed haxelib configuration is available, and invokes Rack's Makefile through the MSYS2 MinGW64 shell. Do not try to compile Rack plugins directly from ordinary PowerShell with Microsoft C++: the official Rack Windows SDK build uses MSYS2/MinGW.

The installed Rack host is currently 2.6.4, so Windows builds use the matching `Rack-SDK-2.6.4-win-x64`. Linux remains on the historical 2.6.6 SDK. Makefiles select the SDK, platform defines, and hxcpp object directory (`mingw64` or `linux64`) by host OS.

GCC 16 works with stock hxcpp 4.3.2: the Windows build passes `-D HXCPP_NO_CPP11` (`core/rack/common/platform-windows.mk`); see `BUILD_INSTRUCTIONS.md`.

**`RACK_DIR`** must be a path **without spaces** (GNU Make `include` and linker `-L` break otherwise). The platform `.mk` files default it to a **relative** path into `cache/` (from `apps/<app>/rack/`: `../../../cache/Rack-SDK-2.6.6-lin-x64/Rack-SDK`), where the build scripts download the SDK.

The shared `core/rack/common/plugin.mk` already handles the points below; they matter if you change it.

**`HXCPP`:** `haxelib path hxcpp` prints multiple lines—use **line 1 only** as the include root (e.g. `sed -n '1p'`).

**Codegen before compile:** the default target should run `haxe …hxml` (or a `codegen` phony) **before** the nested `make` that links `plugin.so`, so `native/include` exists.

**Link every hxcpp object:** after `plugin.mk`, the real link rule must depend on **all** `native/obj/linux64/*.o`, including **`___main__.o`** (defines `__hxcpp_lib_main`). Plain `OBJECTS +=` after `compile.mk` often **does not** update link prerequisites—use a pattern like `$(TARGET): $(HXCPP_LINK_OBJS)` with a shell `find native/obj/linux64 -name '*.o'` (use **relative** paths from the plugin dir if the checkout path contains spaces).

**`clean`:** remove the hxcpp objects (`build/vcvrack/<module>/<platform>/native/obj`) as well as Rack’s build and dist directories, or stale `.o` will cause missing symbols or duplicate `__main__` confusion. `plugin.mk`'s `clean` removes the module's whole `build/vcvrack/<module>/<platform>/` tree.

**Wrapper:** `core/rack/build_module.sh <app>` and `core/rack/build_all.sh` run `make` from the right place (and fetch the SDK); `core/rack/install_linux_local.sh` builds and installs every module.

---

## 5. C++: threads, hxcpp, and the audio callback

hxcpp’s GC expects each OS thread that enters Haxe to be set up correctly. In the current architecture, that should be the control thread, not Rack audio or drawing code.

- The control thread owns the Haxe object and attaches to hxcpp once.
- Rack audio and UI code communicate with the runner through native queues, snapshots, and persistence mailboxes.
- `process()` must not call Haxe, allocate Haxe objects, invoke hxcpp GC, take a Haxe-owner mutex, or render.

The older mutex/direct-Haxe pattern commonly produced crashes or stalls under interaction. Treat it as historical reference only.

---

## 6. `process()` vs `step()` — push params on the audio path

Rack 2 runs **`Module::process(const ProcessArgs&)`** on the **audio thread**. If you override `process()` **without** calling `Module::process()` / `step()`, then any logic you put only in **`step()`** may **never run**.

**Lesson:** sync knobs/switches from `process()` by enqueueing runner commands or updating a host-side mailbox. Do not move that work to `step()` only, and do not call Haxe directly from `process()`.

---

## 7. Time stepping and “how fast” the sim feels

WoC’s `moveBall`-style logic usually runs **once per `advanceTime(delta)`** call; `delta` often only advances **event timestamps**, not “how far” things move per call.

- **OpenFL** may call `advanceTime` on a ~1 ms timer.
- **Rack:** the shared `ControlThread` advances the model at its declared control cadence. `process()` consumes prepared events/snapshots at audio rate.

Current delta-based models should not rely on changing call frequency as a musical speed control. If a Rack panel has an overall-speed control, wire it deliberately to model parameters or a documented host-side scale. Remove or relabel old dead "sim rate" controls.

---

## 8. Events → jacks (CV / gate)

WoC does **not** define Eurorack jacks. It defines **`Event`** (`timestamp`, `type`, `data1`…`data3`; `architecture.md`, *Event and IInstrument*) and **control outputs** (0..1 values the model publishes):

- **`NoteOn` (0)**: `data1` channel, `data2` MIDI note, `data3` velocity. **`NoteOff` (2)**: `data1` channel, `data2` note. Every note-on has its note-off; the model owns note lengths.
- **`ControlChange` (1)**: `data1` channel, `data2` controller, `data3` value.
- **Control outputs**: `ControlRunnerBase::controlOutputValue(i)`, published after every control tick.

In `process()`, pop the runner's prepared events into a `NoteOutputScheduler` (`core/native/NoteOutputScheduler.h`) and set outputs from it:

- **Pitch:** 1 V/oct, middle C (note 60) = 0 V, held until the next note (`midiNoteToOneVoltPerOctave`).
- **Gate:** high while the voice's notes sound, with a 1 ms low gap when a new note starts on a high gate, so envelopes retrigger (`RetriggerGate` in `core/rack/common/WocRackVoltage.hpp`). Not a fixed-length pulse.
- **CV from control outputs:** `10 V × value`.

Use the event's channel (`data1`) as a **voice index** for one gate + pitch per voice (Gbloink: per ball).

Declare each socket's `:voltage-law` in `rack.edn`, and document the jacks in `OUTPUTS.md` next to the module. The laws and the `OUTPUTS.md` contents are listed in `APP_TARGETS.md`, *Rack outputs and voltages*.

---

## 9. Panel and interaction

- **SVG:** generated, never hand-drawn: Rack height **128.5 mm**, width in HP, sockets at generated positions (the hidden `components` layer is generated too). Static text is flattened to paths by the generator; never draw static text in C++ (`WRITING_WOC_APPS.md` §9.3).
- **Playfield:** often an `OpaqueWidget` child with **NanoVG** drawing; map mouse to the **same local width/height** the Haxe world uses (Gbloink: 700×500).
- **Clip drawing** with `nvgScissor` so balls/blocks don’t paint outside the widget; optionally clamp block bounds in Haxe to the play rectangle.
- **Screws:** `ScrewSilver` at standard positions from the SDK helper pattern.
- **Controls:** `componentlibrary.hpp` gives knobs and switches; there is **no HTML dropdown**—use snap knobs, `CKSSThree`, or **context menus** (`helpers.hpp` / `createIndexSubmenuItem`) for long option lists.
- **Pop-ups:** Rack modules don't float panels. A pop-up page (`POPUPS.md`) is shown as a context menu (`:presentation :menu` in `rack.edn`), built from the page's parts in order; the curve editor's is `core/rack/common/WocRackCurveMenu.hpp`.

---

## 10. Pitfalls checklist

- [ ] **`RACK_DIR`** path has **no spaces** (or use relative SDK path).
- [ ] **Full hxcpp `.o` set** linked, including **`___main__.o`**.
- [ ] **`plugin.cpp`** boots hxcpp with `worldofcake::bridge::bootHaxeRuntime()` (`core/native/HaxeRuntimeBoot.h`) in `init()`, never `__hxcpp_lib_main()` directly.
- [ ] **No direct Haxe calls** from `process()` or Rack drawing code.
- [ ] **Param sync** runs on **`process()`** by queue/mailbox, not only `step()`.
- [ ] **No OpenFL** imports in the transpiled Haxe surface.
- [ ] **`clean`** clears the module's hxcpp objects when Haxe exports change.
- [ ] **Event routing** uses the right `data1` / `data2` fields for your app.
- [ ] **Snapshot-only apps:** if Rack publishes state snapshots instead of consuming Haxe `Event` objects, add an explicit `discardPendingEvents()` call after each model step; never allow an unconsumed event array to grow indefinitely.
- [ ] **Event/queue lifecycle:** every generated-event stream and every bounded SPSC queue has a defined consumer, bounded drain/coalescing policy, observable depth/drop counters, and an explicit safe behavior under pressure; no producer may leave a queue permanently clogged.
- [ ] **Patch load:** after `importStateJson`, sync host logical time and any mirrored params (pause, scale, …) with Haxe.
- [ ] **Manifest ABI:** `plugin.json` uses a `2.x.y` version for Rack 2; do not use `1.x.y`.
- [ ] **Manifest identity:** package directory/slug, manifest slug, module slug, and C++ `createModel` slug agree exactly.
- [ ] **Install verification:** inspect the installed package and fresh Rack log for `Loaded plugin`; a copied package or stale extracted directory is not proof of loading.

---

## 11. Build noise

A full build may emit **many GCC warnings** from **hxcpp headers** (`-Wreorder`, `-Wsuggest-override`, etc.). That is **normal** and does not indicate bugs in WoC's Haxe logic. Warnings in **your** `src/*.cpp` glue are worth fixing.

---

## 12. Next app: minimal task order

1. Start from the current runner-based module shape, not the old direct-Haxe facade shape.
2. Add or extend the app harness (`worldofcake.bridge.<App>Harness`, §3).
3. Add the app runner in `apps/<app>/native/`, sharing `ControlThread` and queue types from `core/native/`.
4. Write `rack.edn` (`:generate-views false`) and `rack.layla`, then generate (`./generate.sh <app> rack`), which writes the module's hxml, panel SVG and layout headers.
5. Minimal `Module` that starts the runner and consumes snapshots/events; then add outputs, then full UI.
6. Document jack semantics (`OUTPUTS.md`) and install path for the `.vcvplugin`.

C++ helpers that more than one module needs go in **`core/rack/common/`** (`WocRackTiming`, `WocRackTransport`, `WocRackParamSync`, `WocRackStateJson`, `WocRackVoltage`, `WocRackCurveMenu`), which every module has on its include path. Keep each module's plugin independent: one plugin per app, sharing source, never a single plugin bundling every app.
