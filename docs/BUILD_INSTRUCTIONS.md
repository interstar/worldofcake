# WorldOfCake Build Instructions

This document says how to build, package, install and verify the WorldOfCake apps for each target:

- VCV Rack 2 modules (Windows and Linux);
- JUCE VST3 and standalone plugins (Windows);
- the OpenFL desktop apps;
- the web panels;
- the headless tests.

Where things live is in `CODEBASE_LAYOUT.md`.

## Build shape

Every app is defined once under `apps/<app>/` and adapted per target by an overlay and a layout. `apps/<app>/app.edn` describes the app; `<target>.edn` and `<target>.layla` are the overlay and layout. The targets are `openfl`, `juce`, `rack` and `web`. They may differ in model shape (e.g. TimeSlider lanes), presentation and host specifics. `APP_TARGETS.md` explains the design.

Which apps a build includes, and for which targets, comes from each app's `apps/<app>/manifest.edn` (see `architecture.md` §2a):

- stable apps are always included;
- incubating apps are included only with `WOC_INCUBATING=1`;
- an app whose requirements are missing is skipped with a note. Goldenpond needs a GoldenPond library checkout; `WOC_GOLDENPOND=off` skips it.

Every build has two stages:

1. **Generate** each app's code for the target into `generated/<target>/`:

   ```bash
   ./generate.sh all all
   ```

   ```powershell
   .\generate.ps1 -App all -Target all
   ```

2. **Compile** the target. Each target's build puts only its own generated tree on its Haxe classpath and C++ include path:

   | Target | Generated tree used | Build entry point |
   | --- | --- | --- |
   | OpenFL apps | `generated/openfl/haxe` | `./runapp <app>`, `run-openfl-preview.ps1`, or `lime build apps/<app>/openfl/project.xml <platform>` |
   | Headless tests | `generated/openfl/haxe`, `generated/openfl/native` | `core/test/*.hxml`, `apps/<app>/test/*.hxml`; `build-headless.ps1` runs them all |
   | JUCE/VST3 | `generated/juce/haxe`, `generated/juce/native` | `core/juce/build-windows.ps1` |
   | VCV Rack | `generated/rack/haxe`, `generated/rack/native` | `core/rack/build_module.sh`, `core/rack/build-rack-windows.ps1` |
   | Web | `generated/web/haxe` | `core/web/build-web.sh` |

Generate before compiling whenever `apps/` changes, after pulling, or when in doubt; generation is deterministic and quick. A target's build never reads another target's generated tree. Saved state (Rack patches, VST/DAW projects) belongs to the target that wrote it. It does not carry over between targets with different model shapes.

## Build everything

One script per platform builds every output from a fresh clone. Both run these steps in order:

1. check prerequisites;
2. install the pinned haxelibs if missing;
3. clean;
4. generate and check the generated tree;
5. run the C++ unit tests and every Haxe headless suite (`core/test/` and each included app's `apps/<app>/test/`, interpreted and native);
6. build the OpenFL apps and the web previews;
7. build and package every Rack module.

On Windows the script then builds the JUCE VST3 and standalone plugins.

```bash
./rebuild_all_linux.sh                    # also installs the Rack plugins into ~/.local/share/Rack2
```

```powershell
.\rebuild_all_windows.ps1                 # add -InstallRack to install the Rack plugins too
```

Install these once; the scripts check for them and stop with a list of what is missing:

| | Windows | Linux |
| --- | --- | --- |
| Generator | Java 11+ | Java 11+ |
| Haxe | Haxe 4.3.x with haxelib, Git | Haxe 4.3.x with haxelib set up, Neko |
| Native | Visual Studio 2022 (any edition) with the C++ workload; MSYS2 with `pacman -S --needed make zstd jq mingw-w64-x86_64-gcc` (`MSYS2_ROOT` if not `C:\msys64`) | g++, make, curl, unzip, jq, zstd, tar, xxd |
| Web previews | Python 3 (`py` or `python`) | Python 3 |

When they are missing, the scripts fetch the rest:

- hxcpp 4.3.2, lime 8.1.3 and openfl 9.3.4, with `haxelib install`;
- the pinned Rack SDK into `cache/Rack-SDK-*`, checksum verified;
- on Windows, JUCE 8.0.15 into `cache/JUCE-8.0.15`. Set `WOC_JUCE_DIR` or pass `-JuceDir` to use your own checkout.

`cache/` is gitignored.

The scripts cover everything in this repository and nothing that needs another development checkout:

- The generator is the vendored JAR, so no Layla checkout is used.
- Goldenpond needs its own library checkout, so the scripts set `WOC_GOLDENPOND=off` and skip it. Every script that includes apps reads the manifests through `core/scripts/apps.sh` or `core/scripts/Apps.ps1`, so all of them honour that setting.

## Supported apps

The stable apps on `main`, and their targets (from their manifests):

| App | OpenFL | JUCE | Rack | Web |
| --- | --- | --- | --- | --- |
| `gbloink` | yes | yes | yes | yes |
| `goldenpond` | yes | yes | yes | — |
| `kdiagram` | yes | yes | yes | yes |
| `tileland` | yes | — | yes | — |
| `timeslider` | yes | yes | yes | yes |
| `zewp` | yes | yes | yes | — |

Goldenpond needs its GoldenPond library checkout: `$GOLDENPOND_ROOT`, default `../goldenpond/goldenpond` beside this repository. The build scripts skip it with a warning when that checkout is missing or `WOC_GOLDENPOND=off`.

Incubating apps (Galileo, Quantum, Sandsonify) are on the `incubator` branch.

## Source generation

Sources live under `apps/<app>/`:

```text
apps/<app>/manifest.edn     which targets the app is built for, its status and requirements
apps/<app>/app.edn          what the app is: controls, ranges, labels, outputs, model parameters
apps/<app>/<target>.edn     the target's overlay (deep-merged over app.edn; may :extends another target)
apps/<app>/<target>.layla   the target's layout (optional for a target that :extends one)
core/popups/popups.{edn,layla}  shared pop-up pages (docs/POPUPS.md), merged under every app's
```

The generator renders each app/target pair into that target's tree:

```text
generated/<target>/haxe/generated/<app>/                 Haxe layout, composition, control IDs, pop-up layouts (and app-specific model data)
generated/{juce,rack}/haxe/<app>.hxml                    the app's hxcpp build (see below)
generated/<target>/native/worldofcake/generated/<app>/   C++ control IDs and control metadata (with pop-up layouts)
generated/juce/native/worldofcake/generated/juce/<app>/  JUCE panel geometry (LayoutGenerated.h)
generated/rack/native/worldofcake/generated/rack/<app>/  Rack layout and output-socket headers
generated/apps/                                          the app registry, from the manifests
apps/<app>/rack/generated/<Slug>.svg                     Rack panel SVG
```

The generated control metadata is the common semantic layer for host adapters. Ranges, choices, labels, tooltips, defaults and control outputs belong there. Host wrappers bind their widgets and parameters to the generated IDs and metadata; they do not recreate those values by hand.

Generate with the bundled generator JAR. It needs Java 11+, and no Layla or Clojure checkout. From the repository root:

```bash
./generate.sh all all
./generate.sh timeslider juce
./generate.sh all rack --check
```

```powershell
.\generate.ps1 -App all -Target all          # everything
.\generate.ps1 -App timeslider -Target juce  # one app for one target
.\generate.ps1 -App all -Target rack -Check  # verify the tree is current; write nothing
```

Each call runs the generator from the JAR:

```text
java -cp vendor/layla/worldofcake-laylagen.jar clojure.main -m worldofcake.laylagen.main --app apps/<app> --target <target> ...
```

For `rack` it also runs the Rack layout and metadata generators. `generate.ps1 -Classpath <cp>` runs the same steps with another generator classpath; normal use never needs it.

Generation is separate from compilation. A routine native rebuild does not modify generated files. Generated files are gitignored build output and must not be edited by hand.

### Rebuilding the generator JAR

The generator source is in `laylagen/`. Run its tests with `clojure -M:test` from `laylagen/`.

After changing the generator, rebuild the JAR. This needs a Layla checkout:

```bash
LAYLA_ROOT=/path/to/layla laylagen/package-worldofcake-laylagen.sh
```

The script rewrites `vendor/layla/worldofcake-laylagen.jar` and prints its SHA-256. It does not update the checksum file, so refresh that yourself:

```bash
sha256sum vendor/layla/worldofcake-laylagen.jar > vendor/layla/worldofcake-laylagen.jar.sha256
```

Then regenerate (`./generate.sh all all`) and check (`./generate.sh all all --check`).

### Haxe build files

The JUCE and Rack builds compile each app's Haxe harness with hxcpp from a generated `.hxml`: `generated/juce/haxe/<app>.hxml` or `generated/rack/haxe/<app>.hxml`. No `.hxml` is hand-written for these builds; there is one source, the app's metadata.

Each file:

- puts `core/haxe`, `apps/<app>/haxe` and that target's `generated/<target>/haxe` on the classpath;
- sets `HXCPP_M64` and `HXCPP_LINK_STATIC`;
- names the harness class.

The rules:

- **Harness class**: by convention `worldofcake.bridge.<Name>Harness` (in `core/haxe/worldofcake/bridge/`), where `<Name>` is `:composition-class` without `CompositionGenerated` (`ZewpCompositionGenerated` → `ZewpHarness`). An app whose harness breaks that convention sets `:harness-class` in `:application`.
- **App libraries**: `:haxe-classpaths` in `:application` adds the app's own Haxe libraries, relative to the repository root. Goldenpond uses it for the sibling GoldenPond checkout.
- **Paths are relative to the repository root**, so haxe runs from there: `haxe generated/rack/haxe/zewp.hxml -cpp <output>`. The build wrappers (`core/rack/common/plugin.mk`, `core/rack/build-rack-windows.ps1`, `core/juce/build-windows.ps1`) do this. If the file is missing they stop with "run generate first".
- **OpenFL builds through Lime's `apps/<app>/openfl/project.xml`**, so the `openfl` target gets no `.hxml`.

To change a harness build, change the app's metadata (or, for something every app needs, the generator) and regenerate.

## Curve expression parser

Curve text such as `pow(x, 2)` or `smooth((0,0) (1,1))` is read by `core/haxe/worldofcake/curve/CurveExprParser.hx` (see `architecture.md` §3, *Curves*). That parser is generated from the PEG grammar `core/grammar/curve.peg` by haxtraparse. The generated parser is **checked in**, so normal builds need neither haxtraparse nor Clojure.

Regenerate it only after changing the grammar:

```bash
HAXTRAPARSE=/path/to/haxtraparse core/scripts/generate-curve-parser.sh
```

This needs a haxtraparse checkout and the Clojure CLI (`clj`). From the haxtraparse checkout, the script runs:

```text
clj -M:run core/grammar/curve.peg -c CurveExprParser -p worldofcake.curve -o <out> -f peg
```

Never edit `CurveExprParser.hx` by hand. Meaning that the grammar can't express (names, function argument counts, error messages) belongs in the hand-written compiler, `Curve.hx`. After regenerating, run the curve tests:

```bash
haxe core/test/test-curve-headless.hxml
haxe core/test/test-curve-editor-headless.hxml
```

## Native C++ unit tests

These tests are plain C++:

- `core/test/native/*_test.cpp`: coordinates, output mapping, the note output scheduler;
- `apps/<app>/test/native/*_test.cpp`: the app's generated control metadata.

The build-everything scripts compile and run each one. To run one by hand (the metadata tests read the Rack tree and the app's `native/` folder):

```bash
g++ -std=c++17 -I core/native -I generated/rack/native -I apps/gbloink/native \
    apps/gbloink/test/native/GbloinkControlMetadata_test.cpp -o build/tests/gbloink-metadata
build/tests/gbloink-metadata
```

On Windows use MSYS2's `C:\msys64\mingw64\bin\g++.exe` with the same arguments.

## Headless Haxe tests

The headless tests compile against `generated/openfl/`, so generate first. Each suite is one `.hxml`:

- cross-app suites are `core/test/*.hxml`;
- each app's are `apps/<app>/test/*.hxml`.

Suites with `--interp` run in the interpreter; those with `-cpp` are compiled with hxcpp and then run. A new suite needs only its `.hxml`, because every runner finds it.

```bash
haxe core/test/test-realtime-headless.hxml
haxe apps/timeslider/test/test-timeslider-headless.hxml
```

```powershell
.\build-headless.ps1 -Target interp    # every interpreted suite
.\build-headless.ps1                   # interpreted and native (hxcpp/MSVC) suites
```

Goldenpond's suites need the GoldenPond classpath, which the runners add from its manifest's requirements.

## OpenFL apps

OpenFL builds compile against `generated/openfl/`. Generate first, then:

```bash
./generate.sh all openfl
./runapp timeslider                                    # build and run one app (neko, preview mode)
haxelib run lime build apps/timeslider/openfl/project.xml neko
```

```powershell
.\run-openfl-preview.ps1 -App timeslider              # build and run one app (Windows)
.\run-openfl-preview.ps1 -App timeslider -BuildOnly   # build only
```

`apps/<app>/openfl/project.xml` puts `core/haxe`, the app's `haxe/` and `generated/openfl/haxe` on the classpath. Each app builds into its own `apps/<app>/openfl/Export/`. Close a running app before rebuilding it, or the build fails copying `lime.ndll`. Don't run several `lime build ... neko` commands in parallel.

## Web panels

```bash
core/web/build-web.sh
```

This script:

1. generates the `web` tree;
2. compiles `core/web/woc-web.hxml` to `build/web/woc.js`;
3. runs the Node smoke test `core/web/test/smoke.cjs`.

Open `core/web/play.html` to see the panels live, either directly or with `python3 -m http.server` at the repository root. `website/make.py` builds the website's previews. The Strudel distribution in `for-distribution/strudel/` builds on this bundle; see its `README.md`.

## VCV Rack

The rest of this section and the Linux section describe the Rack modules. Each module lives in `apps/<app>/rack/` and compiles against `generated/rack/`:

- its Haxe build file puts `generated/rack/haxe` on the classpath;
- the shared `core/rack/common/plugin.mk` adds `core/native`, `apps/<app>/native`, `generated/rack/native` and `core/rack/common` to the include path.

Generate the Rack tree before building:

```bash
./generate.sh all rack
```

### Build-system structure

Every module has a small declarative Makefile, `apps/<app>/rack/Makefile`. It sets:

- `WOC_MODULE` (the app);
- `WOC_RUNNER_CPP` (its runner in `apps/<app>/native/`);
- the generated panel resources.

It then includes `../../../core/rack/common/plugin.mk`, which finds the app's generated `.hxml` from `WOC_MODULE`.

Platform-specific policy lives in `core/rack/common/platform-linux.mk` and `core/rack/common/platform-windows.mk`. These also set the default `RACK_DIR` under `cache/`.

Do not duplicate the build graph in per-platform or per-module Makefiles. Module Makefiles contain only module-specific declarations.

Build artifacts are isolated by host platform, so Windows and Linux outputs can coexist without either build deleting or linking the other's objects:

```text
build/vcvrack/<module>/windows/
build/vcvrack/<module>/linux/
```

## Windows

### Verified toolchain

- Windows x64
- Rack Free 2.6.4
- Rack SDK 2.6.4 for Windows x64
- Haxe 4.3.6
- hxcpp 4.3.2
- MSYS2 MinGW64 with GCC 16.2

The expected locations are:

- Haxe on `PATH`;
- MSYS2 at `C:\msys64` (or `MSYS2_ROOT`);
- the SDK at `cache\Rack-SDK-2.6.4-win-x64\Rack-SDK`, which `core\rack\build-rack-windows.ps1` downloads and checksums when missing.

Stock hxcpp 4.3.2 works with GCC 16:

- hxcpp's MinGW toolchain pairs `-std=c++11` with `-U__STRICT_ANSI__`, which GCC 16's libstdc++ rejects.
- So the Windows Rack build passes `-D HXCPP_NO_CPP11` (in `core/rack/common/platform-windows.mk` and `build-rack-windows.ps1`).
- hxcpp then adds no `-std` flag, and GCC uses its default GNU dialect, as hxcpp already does on Linux.

No local edit to hxcpp is needed.

### Why Windows uses a wrapper

The Windows build has two phases:

1. PowerShell runs Haxe and hxcpp as native Windows programs, preserving the configured Windows haxelib repository.
2. MSYS2 MinGW64 compiles the maintained Rack C++ glue, links it with the hxcpp objects, and packages the Rack plugin.

Do not invoke the Windows `haxelib` executable from an MSYS2 shell with a temporary `HOME`. It may lose its configured library repository. Use `build-rack-windows.ps1`.

The wrapper also redirects MSYS2 compiler temporary files into the module's workspace artifact directory. This avoids relying on write access to `C:\msys64\tmp`.

### Build one module

From the repository root:

```powershell
.\core\rack\build-rack-windows.ps1 -Module gbloink -Clean -Package
```

Build and install into Rack's user plugin directory:

```powershell
.\core\rack\build-rack-windows.ps1 -Module gbloink -Clean -Install
```

`-Module` is an app with a Rack target (see *Supported apps*).

Options:

- `-Clean`: remove that module's Windows artifact tree before rebuilding.
- `-Package`: produce a `.vcvplugin` archive without installing it.
- `-Install`: package and copy the archive into `%LOCALAPPDATA%\Rack2\plugins-win-x64`.
- With neither `-Package` nor `-Install`, the wrapper builds `plugin.dll` only.

### Build all modules

```powershell
.\core\rack\build-all-rack-windows.ps1 -Clean -Package
.\core\rack\build-all-rack-windows.ps1 -Clean -Install
```

The modules come from the manifests and are built one after another.

### Windows outputs

For Gbloink, for example:

```text
build\vcvrack\gbloink\windows\native\
build\vcvrack\gbloink\windows\rack-build\
build\vcvrack\gbloink\windows\plugin.dll
build\vcvrack\gbloink\windows\dist\WorldOfCake-Gbloink-<version>-win-x64.vcvplugin
```

### Windows binary verification

After building, inspect the DLL:

```powershell
C:\msys64\mingw64\bin\objdump.exe -p build\vcvrack\gbloink\windows\plugin.dll
```

The export table must contain `init`. The import list should contain only Windows system DLLs and `libRack.dll`. It must not depend on:

```text
libgcc_s_seh-1.dll
libstdc++-6.dll
libwinpthread-1.dll
```

The shared Windows policy deliberately appends the static libgcc/winpthread flags after Rack's dependency defaults. That ordering must be preserved.

### Load verification in Rack

Close Rack before replacing or troubleshooting extracted plugin directories. After installing, start Rack and inspect:

```text
%LOCALAPPDATA%\Rack2\log.txt
```

Look for one line per plugin such as:

```text
Loaded plugin WorldOfCake-Gbloink 2.0.1
```

Compiling, packaging or extracting a plugin doesn't prove that Windows loaded the DLL.

### K-Diagram hang diagnostics

K-Diagram's control runner records a heartbeat and the native/Haxe boundary it is currently running. An autosave persistence request has a bounded wait. If a request runs past it, Rack writes a warning like this to `%LOCALAPPDATA%\Rack2\log.txt`:

```text
WorldOfCake-KDiagram: persistence timeout count=1 stage=export-state stageAgeMs=501 heartbeatAgeMs=517 pumps=1200/1201 exports=0/1
```

How to read it:

- The stage is the operation that had not returned when autosave timed out.
- The pump and export counters are `completed/started`; unequal values mean an operation is still running.
- Logging happens only from Rack's non-real-time persistence path, never from `Module::process()`.

To attach a debugger, use the unstripped Windows build artifact:

```text
build\vcvrack\kdiagram\windows\plugin.dll
```

It keeps debug symbols and frame pointers. The DLL copied into the `.vcvplugin` package is stripped, so keep the matching unstripped artifact whenever you collect a stack from the installed build.

### hxcpp thread lifecycle

Rack calls each plugin's `init()` on a host thread which does not continue running Haxe. All WorldOfCake Rack plugins must boot hxcpp through `core/native/HaxeRuntimeBoot.h`:

- it runs `__hxcpp_lib_main()` once;
- it then unregisters that host thread from the hxcpp collector.

Do not call `__hxcpp_lib_main()` directly from an individual module adapter.

The shared `ControlThread` uses `hx::NativeAttach` for the lifetime of its worker. Model construction, pumping and destruction therefore happen while the worker is registered, and its registration is released when the worker exits.

An unbalanced loader or worker registration is dangerous. A later stop-the-world collection can wait forever, even though the module looks healthy until its managed heap first needs collecting.

For full runtime verification:

1. Find the module in Rack's module browser.
2. Add it to a patch.
3. Exercise every control and interactive playfield.
4. Connect and inspect all outputs.
5. Save and reload the patch.
6. Duplicate and delete module instances.
7. Restart Rack and inspect the new log for errors.

## Linux

### Expected toolchain

- Haxe and hxcpp available on `PATH`
- GNU Make and a C++ compiler
- Rack SDK 2.6.6 at `cache/Rack-SDK-2.6.6-lin-x64/Rack-SDK`, or an explicit `RACK_DIR`. `core/rack/build_module.sh` downloads and checksums the SDK when missing.
- `tar`, `zstd`, `jq`, and standard Unix build tools

Unlike Windows, the Linux Make invocation can run Haxe/hxcpp directly, because Haxe, haxelib, Make and the compiler share the same environment.

### Build one module

From the repository root:

```bash
core/rack/build_module.sh gbloink clean build      # plugin.so
core/rack/build_module.sh gbloink clean dist       # .vcvplugin package
core/rack/build_module.sh gbloink clean install    # package and copy into Rack's plugin folder
```

Override the SDK when necessary:

```bash
RACK_DIR=/absolute/space-free/path/to/Rack-SDK core/rack/build_module.sh gbloink clean dist
```

Rack SDK paths should not contain spaces, because Rack's GNU Make build files can't cope with them.

### Build all modules

```bash
core/rack/build_all.sh clean build
core/rack/build_all.sh clean dist
core/rack/build_all.sh clean install
```

The aggregate script builds the modules one after another. It includes Goldenpond when its checkout is available and `WOC_GOLDENPOND` is not `off`.

### Build, install, and refresh extracted Linux plugins

For local interactive development:

```bash
core/rack/install_linux_local.sh
```

This builds and installs the archives, removes the exact old extracted WorldOfCake plugin directories, and extracts the new packages into Rack's Linux plugin directory. Close Rack first.

Override that directory with:

```bash
WOC_RACK_PLUGIN_DIR=/custom/Rack2/plugins-lin-x64 core/rack/install_linux_local.sh
```

### Trying a module in a patch

A Rack patch (`.vcv`) is a zstd-compressed tar holding one `patch.json`. To try a module with other modules already wired to it:

1. Write a `patch.json` with `modules` and `cables`.
   - Each module gives `id`, `plugin` (the slug in `apps/<app>/rack/plugin.json`), `model`, `version` and `pos` (`[x, row]`, `x` in HP).
   - Each cable names `outputModuleId`/`outputId` and `inputModuleId`/`inputId`, the port indices in the module's enums.
2. Pack it: `tar --zstd -cf my.vcv patch.json`.
3. Open it: `<Rack install>/Rack my.vcv`.

For example, TimeSlider's four lane outputs into Fundamental's Merge, then into a Scope, show all lanes on one scope.

### Linux outputs

For Gbloink, for example:

```text
build/vcvrack/gbloink/linux/native/
build/vcvrack/gbloink/linux/rack-build/
build/vcvrack/gbloink/linux/plugin.so
build/vcvrack/gbloink/linux/dist/WorldOfCake-Gbloink-<version>-lin-x64.vcvplugin
```

### Linux verification

Inspect the unstripped plugin before packaging when diagnosing symbols or dependencies:

```bash
nm -D build/vcvrack/gbloink/linux/plugin.so | grep ' init$'
readelf -d build/vcvrack/gbloink/linux/plugin.so
```

Restart Rack after installation. Then check that the newest Rack log (`~/.local/share/Rack2/log.txt`) has `Loaded plugin WorldOfCake-<Module>` for every installed module.

## Common Make targets

The shared Makefile provides:

- `codegen`: run Haxe/hxcpp generation, unless the Windows wrapper has already supplied generated objects.
- `build`: run code generation and build `plugin.dll` or `plugin.so`.
- `dist`: build and create the `.vcvplugin` archive.
- `install`: create the archive and copy it into the Rack user plugin directory.
- `clean`: remove only the current module's current-platform artifact tree.
- `cleandist`: remove only the current module's current-platform package directory.

## Generated layout checks

A C++ rebuild doesn't always need generation. When anything under `apps/` or `core/popups/` changes, regenerate and verify before compiling:

```bash
./generate.sh all all
./generate.sh all all --check
```

For Rack, the check also verifies the module sources against the generated socket metadata:

- the output IDs and their order in `OutputIds`;
- the `configOutput` labels;
- the socket coordinates in the C++ and in the panel SVG.

Do not hand-edit files under `generated/` or `apps/<app>/rack/generated/`.

## Troubleshooting

### Windows Haxe reports `End_of_file`

This usually means Windows Haxe/haxelib was invoked from an MSYS2 environment that can't see its configured haxelib repository. Run the PowerShell wrapper rather than invoking `make` directly.

### GCC cannot create a temporary file under `C:\msys64\tmp`

Use the PowerShell wrapper. It sets `TMP`, `TEMP` and `HOME` to a writable directory under the module's Windows artifact tree.

### Rack does not show the module

Check all of the following:

- The plugin manifest version uses Rack ABI major version 2.
- The package slug, manifest module slug and `createModel` slug agree.
- The archive is in the correct `plugins-<os>-<cpu>` directory.
- Rack was fully restarted after installation.
- The newest Rack log reports `Loaded plugin` rather than only package extraction.

### Windows loader error 127

Inspect `plugin.dll` with `objdump -p`. A missing runtime DLL or symbol is more likely than a module-browser indexing problem.

### Switching between Windows and Linux

Changing host platform doesn't by itself need a cleanup, because each platform has its own artifact directory. Use `clean` only when a clean rebuild is otherwise needed.

## JUCE/VST3 — Windows WorldOfCake plugins

The JUCE build's shared parts are in `core/juce/`:

- `CMakeLists.txt`;
- `build-windows.ps1`;
- `common/`, the shared editor helpers.

Each plugin is in `apps/<app>/juce/`: its `plugin.cmake`, processor and editor. `core/juce/CMakeLists.txt` adds the `plugin.cmake` of every app whose manifest lists a `:juce` target. The plugins are Gbloink, Goldenpond, K-Diagram, TimeSliders and Zewp. The architecture and staged acceptance criteria are in `VST3_IMPLEMENTATION_PLAN.md`.

The current machine has been verified with:

- Visual Studio 2022 Community and the MSVC 14.38 x64 toolchain (the wrapper finds any 2022 edition with the C++ workload through `vswhere`);
- Visual Studio's bundled CMake 3.27;
- Haxe 4.3.6 and hxcpp 4.3.2;
- JUCE 8.0.15.

The JUCE checkout is a build parameter. CMake neither copies it nor hard-codes its path. The wrapper looks for it in this order:

1. `-JuceDir`;
2. `$env:WOC_JUCE_DIR`;
3. otherwise, it clones JUCE 8.0.15 into `cache\JUCE-8.0.15` on first use.

The plugins compile against `generated/juce/`. The `juce` target `:extends` `openfl`, so a VST shows the OpenFL panel unless `apps/<app>/juce.edn` says otherwise. From the WorldOfCake root in PowerShell:

```powershell
.\generate.ps1 -App all -Target juce
.\core\juce\build-windows.ps1 -App zewp -Config Release     # WorldOfCakeZewp_All: VST3 and standalone
.\core\juce\build-windows.ps1 -Plugin Zewp -Config Release  # the same, by plugin name
```

`-App` is the app id. `-Plugin` is the manifest's `:juce :plugin` name (`Gbloink`, `Goldenpond`, `KDiagram`, `TimeSliders`, `Zewp`); one of the two is needed.

`-Target` defaults to the plugin's `WorldOfCake<Plugin>_All`. Pass e.g. `WorldOfCakeZewp_VST3` for one format:

```powershell
.\core\juce\build-windows.ps1 -Plugin TimeSliders -Target WorldOfCakeTimeSliders_VST3 -Config Release
```

To use another JUCE checkout:

```powershell
.\core\juce\build-windows.ps1 -App gbloink -Config Release -JuceDir 'D:\SDKs\JUCE'
```

The generated `Mute output` control is separate from `Pause`:

- Mute suppresses emitted MIDI while the WorldOfCake model keeps advancing (for Goldenpond, so does the DAW-synchronised transport).
- Pause changes the model state.

Both controls are defined in Layla/EDN, and adapters must use their generated IDs and geometry.

The wrapper:

1. locates hxcpp through `haxelib`, Visual Studio through `vswhere`, and JUCE as above;
2. enters the Visual Studio x64 developer environment;
3. compiles the plugin's Haxe bridge and the hxcpp runtime with MSVC. The bridge is built from the generated `generated/juce/haxe/<app>.hxml`, run from the repository root; see [Haxe build files](#haxe-build-files);
4. configures the JUCE CMake project, with `generated/juce/native` on the include path and that plugin's hxcpp objects for this configuration. Other plugins keep what an earlier run cached; a plugin never built has none, and that only fails if it is itself built;
5. builds both VST3 and standalone products.

`-D NO_AUTO_MSVC` is intentional:

- hxcpp 4.3.2's automatic Visual Studio setup loses the usable compiler environment on this machine, so the wrapper sets up that environment itself.
- The wrapper also removes duplicate `Path`/`PATH` entries, because otherwise MSBuild fails before it identifies the compiler.

Release artifacts are written under the matching target directory:

```text
build/juce/cmake-vs2022/WorldOfCakeGbloink_artefacts/Release/VST3/WorldOfCake Gbloink.vst3
build/juce/cmake-vs2022/WorldOfCakeGbloink_artefacts/Release/Standalone/WorldOfCake Gbloink.exe
build/juce/cmake-vs2022/WorldOfCakeTimeSliders_artefacts/Release/VST3/WorldOfCake TimeSliders.vst3
build/juce/cmake-vs2022/WorldOfCakeGoldenpond_artefacts/Release/VST3/WorldOfCake Goldenpond.vst3
build/juce/cmake-vs2022/WorldOfCakeKDiagram_artefacts/Release/VST3/WorldOfCake K-Diagram.vst3
build/juce/cmake-vs2022/WorldOfCakeZewp_artefacts/Release/VST3/WorldOfCake Zewp.vst3
```

The `.vst3` item is a bundle directory, so copy the whole directory, not only the binary inside it. The usual system-wide VST3 location is:

```text
C:\Program Files\Common Files\VST3
```

Installing there normally needs an elevated PowerShell. A valid bundle has the binary under `Contents\x86_64-win\`.

Keep one copy per plugin in the standard VST3 directory. Don't also copy the same bundle into `C:\Program Files\Common Files\VstPlugins`: FL Studio would list duplicate entries (often with `_2`) and might load a stale bundle.

Alternatively, add the artifact's `Release\VST3` directory to FL Studio's plug-in search paths while developing:

1. In FL Studio, open **Manage plugins**, select the containing VST3 directory, and run **Find installed plugins**.
2. After replacing a plugin, close and reopen its instance, or restart FL Studio, before judging the result.
3. Route MIDI output to an instrument and verify play, stop, project reload and multiple instances.

### JUCE architecture requirements

VST adapters must reuse the WorldOfCake native bridge rather than reimplementing framework behaviour:

- `core/native/ControlRunnerBase.h` owns runner lifecycle, queues, persistence requests, and host transport publication.
- `core/native/WorldOfCakeBridgeTypes.h` owns native `PanelPoint`, `LocalPoint`, `ScreenPoint`, `CoordinateMapper`, commands, snapshots, and prepared events.
- The generated `generated/juce/native/worldofcake/generated/juce/<app>/LayoutGenerated.h`, control IDs and control metadata come from the app's `juce` target (`apps/<app>/juce.edn`, which normally extends `openfl`).
- Host parameters are declared from the generated `kControlOutputs` table (see "Control outputs" in `architecture.md`). Their count and names are fixed per target at build time.
- JUCE code supplies host widgets, drawing, and audio/MIDI block integration only.
- Coordinate conversion must go through the shared native mapper. Do not add per-plugin scaling formulas.
- VST widget bounds should be mapped from generated layout rectangles; hand-authored JUCE geometry is deprecated. Pop-ups take their layout from the generated `popup::Layout` (`POPUPS.md`).
- Transport behaviour is an explicit host-adapter policy. Keep these policies out of shared Haxe sequencer code.
  - Gbloink and K-Diagram are free-running generators that pause and resume with DAW play/stop, without seeking to the host position.
  - Goldenpond and other clocked sequencers follow DAW play/stop and the host transport position.
  - TimeSliders may stay independent, because its motion is gesture-driven.
- EDN component metadata is also the source for labels, short labels and tooltips. JUCE and Rack choose the host-specific font and widget presentation, but must not duplicate semantic text in C++.

When `apps/` changes, regenerate the JUCE tree (`.\generate.ps1 -App all -Target juce`) before rebuilding. Generated files are not hand-edited.

The Gbloink runner keeps the latest host clock in a mailbox and simulates 20 ms ahead, in 1 ms host-neutral physics steps. Prepared events carry a transport epoch and an absolute logical timestamp.

The Haxe model emits complete notes: each note-on is followed by a note-off after the user's **Note length** (default 50 ms), and pause, mute and reset release sounding notes.

The shared `core/native/NoteOutputScheduler.h`:

- converts timestamps to offsets within the current audio block;
- keeps future events;
- delivers late note-offs instead of dropping them;
- releases sounding notes on stop, seek and other host discontinuities.

The native editor reads only published visual snapshots and sends commands through the bounded GUI queue. In Gbloink:

- click the field to add or remove note blocks;
- enable **Wall notes** to hear collisions with the boundary;
- the three speed controls, note length and scale selector drive the same control IDs as on the other WorldOfCake targets.

Run the native note scheduler regression test after changing timing or MIDI code. It is plain C++, and is also available as the `NoteOutputSchedulerTest` CMake target:

```powershell
& 'C:\msys64\mingw64\bin\g++.exe' -std=c++17 -I core/native core/test/native/NoteOutputScheduler_test.cpp -o "$env:TEMP\note-output-scheduler-test.exe"
& "$env:TEMP\note-output-scheduler-test.exe"
```

The remaining first-milestone validation is host-side:

- scan in FL Studio;
- test MIDI routing and transport changes;
- save and reload a project;
- stress multiple plug-in instances.

The Steinberg validator and pluginval are not yet part of the wrapper.

The build emits many warnings from hxcpp 4.3.2 headers under JUCE's recommended MSVC warning level. They are noisy, but they didn't stop the verified Release VST3 and standalone products from linking. Project-owned warnings should still be fixed rather than hidden among them.

## Related documentation

- `CODEBASE_LAYOUT.md` (where everything lives)
- `WRITING_WOC_APPS.md` (the definitive guide to writing apps: model, EDN, Layla, generators, Rack panels and panel text)
- `APP_TARGETS.md` (apps, manifests, targets, overlays and the generated trees)
- `POPUPS.md` (pop-ups as Layla pages)
- `architecture.md`
- `VST3_IMPLEMENTATION_PLAN.md`
- `WINDOWS_DEVELOPMENT-rack.md`
- `../docker/DOCKER_DEVELOPMENT.md`
- `../core/rack/vcvrack.md`
- `../core/rack/CRASH_FREEZE_INVESTIGATION.md`
