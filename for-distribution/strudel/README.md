# World of Cake for Strudel

Strudel with GoldenPond and World of Cake built in: World of Cake's Strudel distribution (`for-distribution/strudel` in the World of Cake repo). Run the commands below from this folder. It holds no copy of Strudel. It holds:

- a **build pipeline** that takes a clean upstream Strudel at a locked commit, applies GoldenPond's own Strudel patch, adds World of Cake's web bundle (built from this checkout), and applies this folder's files and insertions;
- **`woc4strudel/`**: our part of the integration (the WoC adapter and the tile strip);
- **`docs/woc-strudel-design-notes.md`**: the design.

## In the REPL

```js
const gb = gbloink('gb')        // a world and its tile; the id keeps it across re-evaluation
const kd = kdiag('kd')
const ts = timeslider('ts')
$: wocline(gb, 0).s('triangle')                                  // red ball's notes
$: wocline(gb, 1).s('sawtooth').lpf(wocc(kd, 0).range(300, 3000)) // K-Diagram red X
$: wocline(gb, 2).gpfit(gpond(60, 'minor', '1,4,5,1', 4)).s('piano')
```

Click blocks into the Gbloink tile. Each ball has a pitch-class wheel beside its knobs: the notes it has been playing (about the last ten seconds count most) and its last note in the middle, as heard, so you can see what key the balls are in. Worlds run while Strudel plays and freeze when it stops. Deleting a constructor line deletes its world. "Save states in code" (in the strip) writes `// woc-state` comments that restore the worlds when the code is loaded again.

## Building it from scratch

```bash
git clone https://github.com/interstar/worldofcake.git   # or https://gitlab.com/interstar/world-of-cake.git
cd worldofcake/for-distribution/strudel
scripts/build.sh            # the static site, in ./dist (or scripts/dev.sh for a dev server)
```

Nothing else needs fetching by hand. Each build:
- clones Strudel into `./strudel` the first time, and installs its packages (a few minutes), then resets it to `STRUDEL_SHA` in `upstream.lock`;
- fetches GoldenPond at `GOLDENPOND_SHA` in `upstream.lock` into a temporary folder, builds its JavaScript bundle and applies its Strudel patch from there, and deletes the folder when it finishes;
- builds World of Cake's web bundle from this checkout.

Requirements are listed under Usage.

## Usage

```bash
scripts/update.sh          # lock to the latest upstream Strudel (clones on first run)
scripts/dev.sh             # assemble ./strudel and run Strudel's dev server
scripts/build.sh           # assemble ./strudel and build the static site into ./dist
node woc4strudel/test/integration.mjs   # after prepare/dev/build: GoldenPond + WoC in Node
```

`--skip-haxe` (prepare, dev, build) reuses the existing `woc.js` build (and `goldenpond.js`, with `GOLDENPOND_ROOT`) instead of rebuilding it; the temporary GoldenPond is always built. `build.sh` also takes `--site-url URL --base-path /path` for a subdirectory deploy, and `--out DIR` (default `./dist`). The Gilbert Lister Research site's `build.sh` builds it for `/apps/strudel` into `build/gilbertlister` (in this folder) and mounts that.

Requirements: git, pnpm, Node, Haxe, Java (WoC's layout generator), Python 3.

## Sources

| Part | From | Setting |
| --- | --- | --- |
| Strudel | `https://codeberg.org/uzu/strudel.git`, at `STRUDEL_SHA` in `upstream.lock` | `STRUDEL_URL` (for `update.sh`) |
| GoldenPond | `GOLDENPOND_URL` at `GOLDENPOND_SHA` in `upstream.lock`, fetched into a temporary folder | `GOLDENPOND_ROOT` |
| World of Cake | this checkout (`../..`) | |

`GOLDENPOND_ROOT=/path/to/goldenpond` builds with a local GoldenPond checkout instead (the repo root containing `current/haxe`), so uncommitted GoldenPond work can be tried. The result doesn't match the published GoldenPond source, so don't deploy it. To deploy, push GoldenPond and pin it: `scripts/update.sh --goldenpond`.

## What `scripts/prepare.sh` does

1. Resets `./strudel` to `STRUDEL_SHA` and removes all previous patching (`git reset --hard`, `git clean -fd`), then `pnpm install` if the lockfile changed.
2. **GoldenPond:** fetches `GOLDENPOND_SHA` into a temporary folder (or uses `GOLDENPOND_ROOT`), runs `haxe js-site.hxml` there (its own `out/js/goldenpond.js`), then GoldenPond's `gp4strudel/patch.sh` against `./strudel`, then copies the bundle to `website/src/repl/goldenpond-runtime.js`. The temporary folder is deleted when `prepare.sh` exits.
3. **World of Cake:** `core/web/build-web.sh` in this WoC checkout (generates the `web` layouts, builds `build/web/woc.js`, runs its Node smoke test), then copies it to `website/src/repl/woc-runtime.js`.
4. **Ours:** copies `woc4strudel/strudel/**` onto the tree and runs `woc4strudel/patch-insertions.sh`.

`./strudel` is generated: never edit it. Edit `woc4strudel/` (or GoldenPond / WoC) and re-run.

## Patch rules

Existing Strudel files are changed by **anchored insertions** (GoldenPond's `strudel_patch.py`): one exact anchor line that must occur once, idempotent, and a hard error if the anchor is missing, meaning upstream changed and the insertion needs updating. Everything else is new files. The one exception is GoldenPond's patch setting two build values in `jsdoc/jsdoc.config.json` (its exclude pattern and plugin paths). With both integrations applied, Strudel's own files change by 20 inserted lines in 6 files plus those two values; `git -C strudel diff` after `prepare.sh` shows exactly what changed.

## Updating upstream

```bash
scripts/update.sh && scripts/build.sh && node woc4strudel/test/integration.mjs    # Strudel and GoldenPond
scripts/update.sh --goldenpond && scripts/build.sh                                # GoldenPond only
```

Keep the new `upstream.lock` only if that works.

## Licence

Part of World of Cake: copyright (C) 2026 Phil Jones, free software under the GNU Affero
General Public License, version 3 or (at your option) any later version; see the
[LICENSE](../../LICENSE) at the root of the World of Cake repo. GoldenPond, which it builds
in, is under the same licence.

**Relationship to Strudel.** This folder contains no Strudel code. The site it builds is a
modified version of [Strudel](https://codeberg.org/uzu/strudel) (AGPL-3.0-or-later,
copyright its contributors), so the built site is also under the AGPL. Two things follow
whenever it is deployed:
- it says it is modified, and when: the welcome tab's "this version" section
  (`woc4strudel/strudel/website/src/repl/WocAbout.jsx`) gives the Strudel commit and the
  build date;
- its users can get its source: the same section links to the World of Cake and
  GoldenPond repos. Keep those links pointing at public copies of exactly what was built.
