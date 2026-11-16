#!/usr/bin/env bash
# Build, install, and refresh local Linux VCV Rack plugin folders for World of Cake: every module
# build_all.sh builds. Each one's package name comes from its rack/plugin.json (slug and version).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
WOC_ROOT="$(cd "$ROOT/../.." && pwd)"
PLUGIN_DIR="${WOC_RACK_PLUGIN_DIR:-$HOME/.local/share/Rack2/plugins-lin-x64}"
source "$WOC_ROOT/core/scripts/apps.sh"

# A top-level string field of apps/<app>/rack/plugin.json (the first occurrence: modules come later).
plugin_field() {
  grep -o "\"$2\" *: *\"[^\"]*\"" "$WOC_ROOT/apps/$1/rack/plugin.json" | head -n 1 | sed 's/.*"\([^"]*\)"$/\1/'
}

mapfile -t MODULES < <(woc_apps rack)
PLUGIN_NAMES=()
PLUGIN_PACKAGES=()
for module in "${MODULES[@]}"; do
  slug="$(plugin_field "$module" slug)"
  version="$(plugin_field "$module" version)"
  if [[ -z "$slug" || -z "$version" ]]; then
    echo "apps/$module/rack/plugin.json has no slug or version" >&2
    exit 1
  fi
  PLUGIN_NAMES+=("$slug")
  PLUGIN_PACKAGES+=("$slug-$version-lin-x64.vcvplugin")
done

echo "Building and installing plugin archives into: $PLUGIN_DIR"
"$ROOT/build_all.sh" install

mkdir -p "$PLUGIN_DIR"

for plugin_name in "${PLUGIN_NAMES[@]}"; do
  echo "Removing extracted $plugin_name"
  rm -rf "$PLUGIN_DIR/$plugin_name"
done

for package in "${PLUGIN_PACKAGES[@]}"; do
  archive="$PLUGIN_DIR/$package"
  if [[ ! -f "$archive" ]]; then
    echo "Missing installed package: $archive" >&2
    exit 1
  fi
  echo "Extracting $package"
  tar --zstd -xf "$archive" -C "$PLUGIN_DIR"
done

echo "Installed plugin binaries:"
for plugin_name in "${PLUGIN_NAMES[@]}"; do
  plugin_so="$PLUGIN_DIR/$plugin_name/plugin.so"
  if [[ ! -f "$plugin_so" ]]; then
    echo "Missing plugin binary: $plugin_so" >&2
    exit 1
  fi
  ls -lh "$plugin_so"
done
