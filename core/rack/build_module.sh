#!/usr/bin/env bash
# Build a VCV Rack plugin: apps/<name>/rack/ (Linux).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
NAME="${1:?Usage: $0 <module-dir> [make-args...]}"
shift || true
DIR="$ROOT/../../apps/$NAME/rack"
if [[ ! -d "$DIR" ]]; then
	echo "No directory: $DIR" >&2
	exit 1
fi

# The Rack SDK that common/platform-linux.mk expects, fetched once into cache/ (gitignored),
# unless RACK_DIR names another.
if [[ -z "${RACK_DIR:-}" ]]; then
	SDK_VERSION=2.6.6
	SDK_SHA256=420da2452def7b195f98e3a0650c35f1e0f058a98a71840b4347d3d203618532
	SDK_DIR="$ROOT/../../cache/Rack-SDK-$SDK_VERSION-lin-x64"
	if [[ ! -d "$SDK_DIR/Rack-SDK" ]]; then
		SDK_ZIP="$SDK_DIR.zip"
		if [[ ! -f "$SDK_ZIP" ]]; then
			echo "Downloading Rack SDK $SDK_VERSION"
			mkdir -p "$(dirname "$SDK_ZIP")"
			curl -fsSL "https://vcvrack.com/downloads/Rack-SDK-$SDK_VERSION-lin-x64.zip" -o "$SDK_ZIP"
		fi
		if ! echo "$SDK_SHA256  $SDK_ZIP" | sha256sum -c --quiet -; then
			rm -f "$SDK_ZIP"
			echo "Rack SDK download failed its checksum" >&2
			exit 1
		fi
		mkdir -p "$SDK_DIR"
		unzip -q "$SDK_ZIP" -d "$SDK_DIR"
	fi
fi

cd "$DIR"
exec make "$@"
