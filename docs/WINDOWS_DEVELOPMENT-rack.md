# WorldOfCake development on Windows

Status: all six Rack modules clean-build, package, install, and load in Rack Free 2.6.4 on Windows, verified 10 October 2026 (paths updated for the `apps/` + `core/` layout, December 2026).

## Code generation

Panels, control IDs, control metadata and model data are generated from `apps/<app>/` (and the shared pop-up pages in `core/popups/`) by the bundled generator JAR, `vendor/layla/worldofcake-laylagen.jar`. Only Java 11+ is needed. From the repository root:

```powershell
.\generate.ps1                     # every app, every target
.\generate.ps1 -App zewp -Target openfl
.\generate.ps1 -Check              # verify the generated tree is current; write nothing
```

Output goes to `generated\<target>\` (and Rack panels to `apps\<app>\rack\generated\`), is gitignored, and must not be hand-edited. See `BUILD_INSTRUCTIONS.md`.

To type-check and compile the generated OpenFL compositions through native C++:

```powershell
haxelib run openfl build apps/gbloink/openfl/project.xml windows -debug
```

## Standalone visual previews

Every app has a standalone Windows OpenFL preview with MIDI/monitor output disabled. To build without opening a window:

```powershell
.\run-openfl-preview.ps1 -App gbloink -BuildOnly
.\run-openfl-preview.ps1 -App timeslider -BuildOnly
.\run-openfl-preview.ps1 -App kdiagram -BuildOnly
.\run-openfl-preview.ps1 -App tileland -BuildOnly
.\run-openfl-preview.ps1 -App zewp -BuildOnly
```

To launch and interact with one:

```powershell
.\run-openfl-preview.ps1 -App gbloink
.\run-openfl-preview.ps1 -App timeslider
.\run-openfl-preview.ps1 -App kdiagram
.\run-openfl-preview.ps1 -App tileland
.\run-openfl-preview.ps1 -App zewp
```

The launcher builds `apps\<app>\openfl\project.xml`. Previews suppress MIDI/monitor output but run the real application model and interaction code. Their playfield rendering should retain parity with Rack for shared state, palette, coordinate orientation, and interaction; Rack-specific panel chrome is intentionally outside that requirement.

Each project file declares the generated panel's initial client dimensions. `ResponsivePanelHost` then treats those dimensions as the design resolution: it scales the complete panel uniformly on resize, centers/letterboxes it when aspect ratios differ, and maps stage pointer coordinates back into design coordinates. Do not resize component coordinate mappers independently of their drawing and input paths.

The current `SemanticSelect` OpenFL proofs are:

- K-Diag: coloured segmented R/G/B cursor selector, synchronized with keys 1–3;
- Gbloink: compact previous/current/next scale selector displaying the current scale name.

Choice values, labels, colours, defaults, and presentation hints live in the application-owned EDN; Layla owns only the semantic region and composition. The latest selector code passes OpenFL HTML5 compilation. A Windows native rebuild requires all running preview processes to be closed because a running preview locks its `apps\<app>\openfl\Export\windows\bin\lime.ndll`.

## Verified toolchain

- Windows 64-bit
- Haxe 4.3.6: `C:\HaxeToolkit\haxe\haxe.exe`
- hxcpp 4.3.2, installed through `haxelib`
- Lime 8.1.3, matching the earlier Linux-generated project metadata
- OpenFL 9.3.4, matching the earlier Linux-generated project metadata
- Visual Studio Community 2022 17.8.1 with the x64 C++ toolchain
- Visual Studio environment script: found through `vswhere` (any 2022 edition with the C++ workload)

OpenFL and Lime were initially absent and were restored at the versions recorded by the previous Linux build. The updated Gbloink application passes a Windows HTML5 smoke build with:

```powershell
haxelib run lime build apps/gbloink/openfl/project.xml html5 -debug
```

## Run the headless model and bridge tests

From PowerShell in the WorldOfCake root:

```powershell
.\build-headless.ps1
```

Run only the Haxe interpreter tests:

```powershell
.\build-headless.ps1 -Target interp
```

Build with hxcpp and run the native Windows executable:

```powershell
.\build-headless.ps1 -Target native
```

The command runs every suite in `core/test/` and in each included app's `apps/<app>/test/` (interpreted `--interp` suites, then hxcpp `-cpp` suites). Native executables are generated in corresponding `build\headless-*\` directories. The generated hxcpp trees and executables are build products and should not be hand-edited.

The combined C++ harness is generated under `build\native-harness\`. Its maintained source is `apps\gbloink\test\native\GbloinkHarness.cpp`. Reusable native code lives under `core\native`, each app's runner under `apps\<app>\native`.

`ControlThread` supplies the common background lifecycle for every app. It attaches its worker to hxcpp once, advances the Haxe model at a configured control cadence, and is stopped and joined before the Haxe object is destroyed. `GbloinkControlRunner`, `TimeSliderControlRunner`, and `TileLandControlRunner` can also be pumped manually by tests or a future host integration.

Both runners accept bounded commands and publish UI-safe visual snapshots. Each runner has two explicit SPSC input queues: `GUI/message thread -> control thread` and `host/audio thread -> control thread`. The control thread drains host commands first and then GUI commands before advancing the model. Each queue has its own drop counter and high-water measurement, so GUI traffic cannot consume capacity reserved for MIDI, clock, reset, or other host events and queue pressure remains observable.

Gbloink copies discrete musical events into a lock-free SPSC output queue. TimeSlider publishes continuous control snapshots through the same kind of output queue. The harness consumes both kinds of output in simulated audio functions that contain no Haxe API calls, locks, allocations, or UI work. A concurrent test runs separate GUI and host producer threads while the background Haxe control thread consumes both queues.

Continuous automation, CV, and transport values should not flood the host command queue. A later host adapter should publish replaceable latest-value state through atomic or immutable mailboxes, while reserving the host command queue for loss-sensitive discrete events. Lifecycle operations arising from another thread must be marshalled to an existing producer or performed while the runner is safely stopped; they must not silently create a second producer for either SPSC queue.

## TileLand compatibility result

TileLand fits the shared lifecycle without another thread architecture. Seed injection makes its randomized 12 x 12 tile grid repeatable in tests. Cursor stepping now preserves travel across tile boundaries, so equivalent elapsed time produces the same cursor positions under coarse and fine control cadences. The GUI queue carries tile flips; either input queue can carry semantic speed changes. The runner publishes six normalized X/Y values through a native continuous-control snapshot and publishes the 144 tile types plus three cursors separately for UI drawing.

The older Haxe model emits six MIDI-style CC events on every call to `advanceTime`. They represent the same sampled positions and are not the native runner's output contract. The TileLand facade discards those redundant legacy events on the owning control thread after each native tick, preventing unbounded accumulation while leaving existing OpenFL and old Rack behaviour unchanged.

## K-Diag compatibility result

K-Diag fits the shared lifecycle and proves mixed output publication. Its runner publishes six normalized X/Y cursor values continuously and retains only discrete node-arrival note events in the prepared event queue. Dense legacy movement CC events are consumed and discarded. Coordinates are correctly mapped from the model's `-1..1` space to `0..127`; this deliberately avoids the older Haxe CC calculation that could produce negative values.

Graph creation, cursor starts, arc selection, and subsequent traversal now use the common injectable random source. Cursor stepping consumes all travel within a delta and timestamps each arrival at its actual logical time. The UI snapshot has bounded storage for twelve nodes, up to 64 arcs, and three cursors. Tests cover deterministic graphs, cadence, controls, persistence, continuous output, arrival output, and the native boundary.

## Zewp compatibility result

Zewp completes the five-app audit. Its default ten agents and twenty draggable blocks use seeded construction in tests, and state schema v3 saves the complete world, motion, turn direction, speed multiplier, logical time, and pause state. Movement (units/s) and turning (rad/s) use real elapsed seconds, stepped at 1 ms for obstacle avoidance. Population is adjustable from 0–40 and speed from 0.1 to 4 times default. Because obstacle avoidance is a nonlinear sampled simulation, exact chaotic trajectories can still vary with control cadence; hosts should use the declared bounded control cadence rather than arbitrarily coarse steps.

The native output contract remains ten continuous Y-position values. The previous `generateEvents()` method was invoked from view drawing rather than the audio/control timer, so it is retained only as a legacy OpenFL path. GUI down/drag/up commands move obstacles through the GUI SPSC queue. A fixed visual snapshot publishes at most ten agents and twenty blocks. The later Rack/VST design must decide how dynamic agents map to stable control identities; the OpenFL UI experiment does not pre-empt that decision.

## Behavioural calibration

All apps now run in real time on every host, with speeds defined per real second (see `architecture.md`, *Time and speed*). Rack's old `Sim rate`/`Display rate` parameters are no longer read; TileLand and TimeSlider keep theirs configured only so saved patches load. Current ranges:

```text
Gbloink ball speed     10-1000 play-area units/s   default 120
K-Diagram cursor speed 0.05-8 network units/s      default 0.5
TileLand cursor speed  0.25-40 tiles/s             default 2
Zewp speed multiplier  0.1-4 x (240-480 units/s)   default 1
TimeSlider travel time 0.5-120 s
```

## Deterministic randomness

Interactive Gbloink still uses normal runtime randomness by default. Tests inject `SeededRandomSource`, allowing the same command sequence to create identical block geometry and colours across interpreter and hxcpp runs. Current persistence saves materialized blocks but does not promise continuation of the RNG sequence after reload.

## VCV Rack 2 development environment

The Windows Rack environment was established on 26 August 2026:

- installed host: Rack Free 2.6.4, `C:\Program Files\VCV\Rack2Free`;
- matching SDK: `cache\Rack-SDK-2.6.4-win-x64\Rack-SDK` (downloaded by `core\rack\build-rack-windows.ps1`);
- compiler environment: MSYS2 MinGW64 under `C:\msys64`;
- Haxe/hxcpp: Haxe 4.3.6 and hxcpp 4.3.2 under `C:\HaxeToolkit\haxe`.

MSYS2 currently supplies GCC 16.2. hxcpp 4.3.2's MinGW toolchain pairs `-std=c++11` with `-U__STRICT_ANSI__`, which GCC 16's libstdc++ rejects. The Rack build passes `-D HXCPP_NO_CPP11`, so hxcpp adds no `-std` flag and GCC uses its default GNU dialect (as on Linux); stock hxcpp needs no local edit.

From the repository root, build and package Gbloink with:

```powershell
.\core\rack\build-rack-windows.ps1 -Module gbloink -Clean -Package
```

The wrapper accepts `gbloink`, `goldenpond`, `kdiagram`, `tileland`, `timeslider`, and `zewp`. It runs the Windows Haxe/hxcpp phase directly from PowerShell, then invokes the Rack GNU Make phase in MSYS2. This split preserves the configured Windows haxelib repository even when MSYS2 has to use a temporary home directory. Windows artifacts and compiler temporaries are kept under `build\vcvrack\<module>\windows\`; Linux uses the sibling `linux\` tree.

Build every available module sequentially with:

```powershell
.\core\rack\build-all-rack-windows.ps1 -Clean -Install
```

Use `-Install` instead of `-Package` to package and copy the plugin to Rack's user plugin directory. The package is written to `build\vcvrack\gbloink\windows\dist\WorldOfCake-Gbloink-2.0.1-win-x64.vcvplugin`.

Before installing a new module, validate its manifest explicitly. Rack 2 expects
the plugin ABI major version in the manifest's `version` field; for this Rack 2
toolchain it must be `2.x.y` (not `1.x.y`). The package slug, manifest slug, and
`createModel<...>("ModuleSlug")` string must agree. A package can build and copy
successfully while Rack rejects it before loading the DLL if this is wrong.

After `-Install`, verify both the `.vcvplugin` and the installed/extracted copy:

```powershell
Get-Content .\apps\<app>\rack\plugin.json
Get-ChildItem "$env:LOCALAPPDATA\Rack2\plugins-win-x64\WorldOfCake-<Module>*"
```

Fully restart Rack after installation. Then inspect the fresh
`%LOCALAPPDATA%\Rack2\log.txt` for `Loaded plugin WorldOfCake-<Module>`.
Treat `Plugin version ... does not match Rack ABI version 2` as a manifest
failure, not a search/indexing problem. If an old extracted directory with the
same plugin slug is present, remove or move that exact stale directory while
Rack is closed, then restart so Rack extracts the newly versioned package.

All six module Makefiles use `core\rack\common\plugin.mk` and the shared asynchronous native-runner boundary. The verified Windows DLLs export Rack's `init` entry point and import only Windows system DLLs plus `libRack.dll`; MinGW's GCC, libstdc++, and winpthread runtimes are linked statically.

Each Rack panel has its own layout (`apps/<app>/rack.layla` and `rack.edn`, portrait-oriented). The EDN owns HP width, panel geometry, Rack widget choices, labels, ports and drawing style; the generator emits the panel SVG (text as paths) and a C++ layout header that the module places its widgets from. Custom NanoVG playfield rendering and module behaviour remain maintained code. See `WRITING_WOC_APPS.md` §9.
