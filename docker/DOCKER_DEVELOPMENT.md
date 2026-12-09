# WorldOfCake Docker build environment

This repository provides a Linux Docker build environment for WorldOfCake. It is intended to reproduce the build and test toolchain, not to develop the generator and not to run graphical OpenFL previews or the VCV Rack host. The generator (Layla parser plus the WorldOfCake generator in `laylagen/`) is distributed inside this repository as a self-contained JAR, so normal users do not need a Layla checkout or a Clojure installation.

The image contains:

- Ubuntu 24.04 build tools and GCC/G++;
- Haxe 4.3.6;
- hxcpp 4.3.2;
- Lime 8.1.3;
- OpenFL 9.3.4;
- Java 11;
- Python 3 (website previews), Node.js (web smoke tests) and zstd (Rack packages);
- the OpenGL development library (Rack plugins link against `libGL`);
- a self-contained WorldOfCake/Layla layout-generator JAR (Layla parser + generator + Clojure + Instaparse);
- the Linux Rack 2.6.6 SDK.

Windows/MSYS2/Visual Studio Rack builds are not provided by this Linux image. GUI previews and MIDI/audio-device access remain host concerns.

## Prerequisites

Install Docker. The normal build uses the vendored artifact `vendor/layla/worldofcake-laylagen.jar` and its checksum file.

## Build the image

From the repository root:

```bash
./docker/docker-build-linux.sh
```

The build verifies the SHA-256 checksums of both the Linux Rack SDK archive and the vendored generator JAR. The image is tagged `worldofcake:linux`.


## Run commands in the container

Use the repository helper to mount this checkout at `/opt/worldofcake`:

```bash
./docker/docker-run-linux-build.sh bash
```

The helper mounts the repository read/write, so generated files and build products appear in the normal repository locations. The image's installed tools and dependencies are not hidden by this mount.

For a one-shot command:

```bash
./docker/docker-run-linux-build.sh bash -lc 'haxe --version'
```

The helper passes `RACK_DIR=/opt/rack-sdk/Rack-SDK`.

## Everything at once

`rebuild_all_linux.sh` runs inside the container as on a host: generate, check, C++ and Haxe tests, OpenFL Neko builds, web previews, and every Rack module (built, packaged, and installed into the container's own `~/.local/share/Rack2`, which disappears with the container):

```bash
./docker/docker-run-linux-build.sh ./rebuild_all_linux.sh
```

It skips Goldenpond, which needs a GoldenPond library checkout outside this repository.

## Haxe headless tests

Generate first (the tests compile against `generated/openfl/`). Every app's model suite:

```bash
./docker/docker-run-linux-build.sh bash -lc '
  set -e
  ./generate.sh all openfl
  for app in gbloink timeslider kdiagram tileland zewp; do
    haxe apps/$app/test/test-$app-headless.hxml
  done
'
```

Run one suite:

```bash
./docker/docker-run-linux-build.sh haxe apps/gbloink/test/test-gbloink-headless.hxml
```

Native Haxe test targets can be run in the same way:

```bash
./docker/docker-run-linux-build.sh haxe apps/gbloink/test/test-gbloink-native.hxml
```

The native target writes its generated executable beneath the repository's `build/` tree.

The cross-app suites are `core/test/*.hxml` (real time, sequence player, sequencer core, curves, the curve editor, knob scales).

## Generation and checks

The bundled JAR includes Layla, the WorldOfCake generator, Clojure, and Instaparse. It requires only Java:

```bash
./docker/docker-run-linux-build.sh bash ./generate.sh gbloink all
```

Add `--check` to verify instead of writing files. To check all OpenFL layouts:

```bash
./docker/docker-run-linux-build.sh bash ./generate.sh all openfl --check
```

Generated files under `generated/` and `apps/<app>/rack/generated/` should not be hand-edited.

## OpenFL builds

Build an OpenFL Neko target without opening a window:

```bash
./docker/docker-run-linux-build.sh haxelib run lime build apps/gbloink/openfl/project.xml neko
```

Build the other applications by replacing `gbloink` with `kdiagram`, `tileland`, `timeslider`, or `zewp`.

The container can compile OpenFL targets, but it is not configured for interactive graphical preview. Use the host-side preview scripts when a display is required.

## Linux Rack builds

Generate the Rack tree, then build a module (`dist` also packages it):

```bash
./docker/docker-run-linux-build.sh bash -lc '
  set -e
  ./generate.sh gbloink rack
  core/rack/build_module.sh gbloink clean dist
'
```

`build_module.sh` uses the image's SDK (`RACK_DIR=/opt/rack-sdk/Rack-SDK`, set by the helper) instead of downloading one into `cache/`. The plugin and package are written beneath:

```text
build/vcvrack/gbloink/linux/plugin.so
build/vcvrack/gbloink/linux/dist/WorldOfCake-Gbloink-<version>-lin-x64.vcvplugin
```

`core/rack/build_all.sh clean dist` builds every module.

The Rack build may emit warnings from hxcpp headers and GCC; warnings do not by themselves indicate a failed build. The image does not install the plugin into a host Rack user directory or launch Rack.

## Persistent build outputs and caches

The standard helper mounts the repository, so `build/`, `apps/*/openfl/Export/`, generated files, and Rack artifacts persist on the host. The Haxe libraries are installed into the image and do not need a separate volume.

For an interactive container with an additional named cache volume:

```bash
docker volume create worldofcake-build-cache
docker run --rm -it \
  -v "$PWD:/opt/worldofcake" \
  -v worldofcake-build-cache:/opt/worldofcake/build \
  -e RACK_DIR=/opt/rack-sdk/Rack-SDK \
  -w /opt/worldofcake \
  worldofcake:linux bash
```

Use a cache volume only when you deliberately want build artifacts to survive independently of the checkout. A clean build can remove the repository `build/` tree or the named volume as appropriate.

## Updating the bundled generator

Normal users do not need Layla or Clojure installed. The generator's source is in this repository (`laylagen/`); only the Layla language is an external checkout. The maintainer rebuilds `vendor/layla/worldofcake-laylagen.jar` (a self-contained JAR combining the Layla parser, the WorldOfCake generator, Clojure, and Instaparse) with `laylagen/package-worldofcake-laylagen.sh`, refreshes `vendor/layla/worldofcake-laylagen.jar.sha256`, and commits both (see `docs/BUILD_INSTRUCTIONS.md`). The image build fails if the JAR does not match its checksum.

The image pins the Haxe ecosystem versions and verifies both the bundled Rack SDK and the bundled Layla generator artifact.
