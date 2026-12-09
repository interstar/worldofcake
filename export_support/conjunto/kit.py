"""conjunto kit for World of Cake embeds (see conjunto's DESIGN.md §5).

    [kits]
    woc = "../worldofcake/export_support/conjunto/kit.py"

Block:

    ```woc app=timeslider width=1200 height=600
    ```

The loader (embed.js) and the app bundles are copied to woc/ in the site output. embed.js
is only added to pages with a woc block, and it fetches an app's bundle (~800 KB) only
when that app is on the page.

The app list comes from website/site/embed/manifest.json, written by website/make.py. An unknown app name
fails the build instead of leaving an empty box on the page.
"""

import json
import re
from pathlib import Path

from conjunto import ConjuntoError, Kit
from conjunto.fences import escape

# The repo root is two levels up: export_support/conjunto/kit.py
EMBED_DIR = Path(__file__).resolve().parents[2] / "website" / "site" / "embed"

kit = Kit(
    name="woc",
    version="1",
    static={
        "woc/embed.js": "../../website/site/embed/embed.js",
        "woc/apps": "../../website/site/embed/apps",
    },
    assets=[("js", "woc/embed.js")],
)

_manifest = None


def manifest() -> dict:
    """App id -> {file, title, width, height}."""
    global _manifest
    if _manifest is None:
        path = EMBED_DIR / "manifest.json"
        if path.exists():
            _manifest = json.loads(path.read_text(encoding="utf-8"))
        else:
            # Older make.py runs only baked the manifest into embed.js.
            js = (EMBED_DIR / "embed.js").read_text(encoding="utf-8")
            m = re.search(r"var APPS = (\{.*?\});\n", js)
            if not m:
                raise ConjuntoError(f"woc: no manifest.json in {EMBED_DIR}, and none found in "
                                    "embed.js; run worldofcake/website/make.py")
            _manifest = json.loads(m.group(1))
    return _manifest


@kit.block("woc")
def woc(block, ctx):
    app = str(block.param("app") or "").lower()
    apps = manifest()
    if app not in apps:
        ctx.error(f"woc: unknown app {app!r}; known apps: {', '.join(sorted(apps))}")
    meta = apps[app]
    width = block.param("width", meta["width"])
    height = block.param("height", meta["height"])
    for name, v in (("width", width), ("height", height)):
        if not str(v).isdigit():
            ctx.error(f"woc: {name} should be a number of pixels, got {v!r}")
    title = block.param("title", meta.get("title", app))
    return (f'<div class="woc-app" data-woc-app="{app}" data-woc-width="{width}" '
            f'data-woc-height="{height}" data-woc-base="{ctx.url("woc/")}" '
            f'role="application" aria-label="{escape(title)}"></div>')
