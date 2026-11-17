# World of Cake × Strudel integration: design notes

*Revised 13 November 2026, after Claude Code read the three repos and discussed the design with Phil. Supersedes the first version of these notes (written on claude.ai without repo access).*

## 1. Purpose, scope and markers

The goal is to run World of Cake (WoC) worlds inside Strudel as ordinary Strudel patterns, so they can drive any Strudel instrument and be transformed by Strudel functions. A strip of playable WoC panels sits under the Strudel editor, like a row of modules in VCV Rack. GoldenPond is integrated too, through its existing Strudel integration, not through WoC's GoldenPond app.

### v1 scope (decided)

| World | Role in v1 |
| --- | --- |
| **Gbloink** | Note generator → note pattern |
| **K-Diagram** | **Controller** → continuous signals (cursor X/Y). Its notes are not used in v1 |
| **TimeSliders** | Controller → continuous signals (one per lane) |

Out of scope: WoC's GoldenPond app (we use GoldenPond's own Strudel integration instead), Zewp and TileLand (unfinished), Galileo, Quantum and SandSonify.

### Repos (local)

| Repo | Path |
| --- | --- |
| This integration repo | `gilbert_lister_research/wocstrudel` |
| World of Cake | `gilbert_lister_research/worldofcake` |
| GoldenPond | `gilbert_lister_research/goldenpond` (Strudel integration in `goldenpond/current/haxe/for-distribution/strudel`, masters in its `gp4strudel/`) |
| Strudel upstream | <https://codeberg.org/uzu/strudel> |

### Markers

- **[VERIFIED]**: checked against the code (file references given).
- **[GUESS]**: still unverified.
- **[CLAUDE PROPOSAL]**: suggested by Claude, not yet agreed by Phil.
- Unmarked decisions are Phil's.

## 2. Facts this design relies on

### World of Cake [VERIFIED]

| Fact | Where | Why it matters |
| --- | --- | --- |
| Model classes (`SequencerCore`, `Gbloink`, `KDiagramSequencer`, `TimeSliderSequencer`) import no OpenFL/Lime. Only `*View.hx`, `core/haxe/worldofcake/ui/*` and `visuals/*` do | `grep` over `core/haxe`, `apps/*/haxe` | A headless JS build is possible |
| **The headless facade already exists**: the bridge harnesses own one model each and expose lifecycle, events, state JSON and flat render state (`ballX(i)`, `blockLeft(i)`, `collisionTime(i)`...) | `core/haxe/worldofcake/bridge/*Harness.hx` | This is the JS API. JUCE and Rack already render from it |
| `GbloinkHarness`, `KDiagramHarness` and `TimeSliderHarness` compile to plain JS with stock Haxe 4.3.6 and no code changes: 44 KB, 56 KB and 29 KB (vs ~780 KB per OpenFL/Lime bundle) | test compile, 13 Nov | The web target is viable |
| `*World` classes construct OpenFL views, so they stay out of the JS bundle. Interaction goes to the model directly via `IControlPanel.mouseDown(uid, LocalPoint)`, `newValue(uid, v)` etc. | `GbloinkWorld.hx`, `IControlPanel.hx` | Tiles call the model, not `ISequencerWorld` |
| `mouseDragged` is a no-op in Gbloink, K-Diagram and TimeSliders | the three model classes | No v1 app relies on dragging |
| `ISequencer` is pull-based, time is float **seconds**: `advanceTime`, `resyncTime`, `hasEventBefore`, `getNextEvent`, `resetTransport`, `setPaused`/`setMuted`/`setTransportRunning`, `exportStateJson`/`importStateJson` | `core/haxe/worldofcake/ISequencer.hx` | |
| `advanceTime` sub-steps at `maxStepSeconds` (physics apps use `PHYSICS_STEP_SECONDS` = 1 ms), so output doesn't depend on host tick size | `SequencerCore.hx` | Can be driven in query-sized chunks |
| `emitNote(time, ch, note, vel, duration)` emits the NoteOn now and holds the NoteOff in `pendingNoteOffs` until model time reaches it. The duration is known but not attached to the NoteOn | `SequencerCore.hx` | See 7.1 |
| Gbloink and K-Diagram use `emitNote`; GoldenPond, Quantum, TileLand use raw `emitEvent` | `grep` | v1 only needs Gbloink |
| K-Diagram publishes 2 `ControlOutput`s per cursor (X, Y, 0–1); TimeSliders 1 per lane. Published values are readable via `getControlOutputs()[i].published` (harness: `controlOutputValue(i)`) | `KDiagramSequencer.hx:97`, `TimeSliderSequencer.hx:147`, `SequencerHarness.hx` | Signals sample these, not the CC event stream |
| OpenFL apps own their clock (`OpenFLAppBase` runs a `Timer` calling `advanceTime`) and construct their own model; the web builds are silent (`MonitorInstrument` only traces) | `OpenFLAppBase.hx`, `MonitorInstrument.hx` | Reason for not using the OpenFL builds |

### Strudel [VERIFIED in the GoldenPond fork's checkout]

| Fact | Where |
| --- | --- |
| `Pattern`, `Hap`, `TimeSpan`, `Fraction` exported from `@strudel/core`; `Fraction(x)` takes one argument | `goldenpond.mjs` uses them; `packages/core` |
| `Cyclist` queries contiguous `[lastEnd, end)` slices of 50 ms clock duration, callbacks every 0.1 s with 0.1 s overlap, plus `latency` 0.1 s. So the scheduler asks for roughly 0.1–0.2 s ahead | `packages/core/cyclist.mjs`, `zyklus.mjs` |
| Scheduler queries pass `{ _cps, cyclist: 'cyclist' }`; `NeoCyclist` (sync mode) passes `{ _cps, cyclist: 'neocyclist' }` | `cyclist.mjs:60`, `neocyclist.mjs:41` |
| `stop()` resets the cycle count (`lastEnd = 0`); `pause()` doesn't | `cyclist.mjs` |
| `@strudel/draw` (pianoroll etc.) queries whole cycles into the future and the recent past | `packages/draw/draw.mjs:54`, `:200` |
| `register()`: a non-pattern argument is reified to a pure value and passed straight to the function (`__pure` path) | `pattern.mjs:1743` |
| `signal(func)` exists for continuous patterns | `packages/core/signal.mjs:18` |
| REPL modules are loaded in `website/src/repl/util.mjs` `loadModules()` and exposed via `evalScope` | GoldenPond integration |

### GoldenPond [VERIFIED]

| Fact | Where |
| --- | --- |
| `GoldenData.correct(note, timeInTicks, previousNote?)` is `@:expose`d and present in the Strudel bundle `goldenpond.js` (`--dce no`, `shallow-expose`) | `src/goldenpond/GoldenData.hx:325`, `goldenpond.js:1135` |
| `previousNote` only selects melodic direction (ascending/descending column, for melodic-minor-style sets) | `GoldenData.hx` docs on `correct` / `makeBidirectionalCorrectionTable` |
| `gpond()` returns the `GoldenData`; `gpline` maps ticks to cycles with `GOLDENPOND_BEATS_PER_CYCLE` (4) × `ppq` | `gp4strudel/strudel/website/src/repl/goldenpond.mjs` |
| Rack corrects via 128-entry tables, refreshed when `getCorrectionKey(t)` changes, i.e. at note start | `correction.md`; Rack module itself not read |

## 3. Core approach: WoC worlds as Strudel patterns

A Strudel pattern answers "what happens between time A and B?". A world can answer by **running forward** to B.

Determinism, measured (14 Nov): the same seed with the same host step sizes replays exactly. Different step sizes agree over short spans (WoC's `TestRealTime` compares 1 s within a tolerance), but Gbloink's collisions amplify tiny differences over long runs: 20 s gave 98 notes at 1/60 s steps vs 93 at 0.1 s. The design doesn't depend on step-size independence, since each world is one simulation that is never replayed. A consequence: a seeded world won't replay identically across sessions, because Strudel's query sizes vary. Continuity across sessions comes from saved state (section 10), not seeds.

### User-facing API (decided)

The shape follows GoldenPond's (`gpond()` creates a `GoldenData`; `gpline(gd, ...)` takes a pattern out of it). **One call creates a world object; extractor functions take patterns out of it:**

```js
const gb = gbloink('gb')
const kd = kdiag('kd')
const ts = timeslider('ts')

$: wocline(gb, 0).sound("piano")             // red ball
$: wocline(gb, 1).sound("gm_vibraphone")     // green ball
$: note("c2 <eb2 g1>").s("sawtooth")
     .lpf(wocc(kd, 0).range(200, 4000))        // K-Diagram red cursor X
     .pan(wocc(kd, 1))                         // K-Diagram red cursor Y
     .gain(wocc(ts, 2))                        // TimeSliders lane 3
```

| Function | Returns |
| --- | --- |
| `gbloink(id)`, `kdiag(id)`, `timeslider(id)` | A **world object** (not a pattern). Creates the world and its tile on first evaluation; returns the existing world on re-evaluation (see Identity) |
| `wocline(world, i)` | A **note pattern** of voice *i*. For Gbloink, *i* is the ball index (0 red, 1 green, 2 blue), selected by that ball's channel. The index is required: there is no "all voices" form (decided; Gbloink sounds best with a different instrument per ball, and three lines are easy to write). Later also K-Diagram's cursors when it becomes a note source |
| `wocc(world, i)` | A **continuous signal** (0–1) of control output *i*, usable anywhere Strudel accepts a pattern argument (`.lpf`, `.pan`, `.gain`, `n(...)`, `.range(...)`). Indices follow the app's EDN `:outputs` (section 8) |

Different signals from one world can feed different parts of the code; that is the point of separating the world from its extractors.

Name check against Strudel (13 Nov): `gbloink`, `kdiag`, `timeslider`, `wocline`, `wocc` are all free.

### Identity across re-evaluation

GoldenPond can rebuild `GoldenData` on every evaluation because it holds no running state. A WoC world does: if `gbloink()` built a new world on each Ctrl-Enter, the balls and the user's blocks would reset on every edit. So each world needs an identity that survives re-evaluation. It is also the tile's name.

Decision (Phil): **an explicit id string**, `gbloink('gb')`. No transpiler magic.

- The id is required. A constructor with no id is an error explaining why.
- Use single quotes: double-quoted strings become mini-notation in the REPL (the same catch as GoldenPond's string arguments). The constructor gives a clear error if it receives a pattern instead of a string.
- Two constructors with the same id in one evaluation are an error.
- The variable name is free and unrelated to the id; `const gb = gbloink('gb')` is just the convention.
- Changing the id creates a new world (the old one is deleted). Deleting or commenting out the constructor line deletes the world and its tile.
- Rejected: injecting the variable name via a transpiler plugin (more magic), and positional identity ("the first `gbloink()` in the code"; fragile).

## 4. Time

### Seconds (decided)

WoC worlds keep their own time in **seconds**. Their speed is independent of Strudel's cps; that is an accepted cost for v1.

**Mechanism:** each scheduler query gives a cycle span and `_cps`. The adapter advances the world by `(span length) / cps` seconds and records a cycle ↔ world-seconds map that is piecewise linear, with a new piece at each cps change. Events are stamped in world seconds and converted to cycles through the map when queried.

### A driver advances worlds; patterns only read [CLAUDE PROPOSAL, strongly recommended]

A world can exist with no `wocline`/`wocc` reading it (e.g. a `gbloink('gb')` being watched or set up before use). It must still run. So advancing is separated from reading.

**The user writes nothing for this.** There is no "start the clock" line. While Strudel is playing, every world defined in the code runs; when Strudel stops, they all freeze. Internally:

```js
// SKETCH: added once, where the website creates its REPL
editPattern: (pat) => stack(pat, wocDriver)

// wocDriver: a pattern that never produces a sound
const wocDriver = new Pattern((state) => {
  if (state.controls.cyclist) {                 // only the real scheduler, not the pianoroll
    for (const w of liveWorlds()) w.advanceTo(state.span.end, state.controls._cps);
  }
  return [];                                    // no haps
});
```

- **The driver** is a silent pattern stacked alongside the user's pattern. On each scheduler query it advances **every live world** to the end of the queried span (plus nothing more). It is the only thing that advances worlds.
- **`wocline` and `wocc` only read** the timeline and snapshot history. They never advance a world, so pianoroll/`draw`/highlighting queries see nothing past the frontier. Otherwise opening a pianoroll would run worlds cycles ahead, and interaction would lag by seconds.
- The driver acts only on scheduler queries: `state.controls.cyclist` is `'cyclist'` or `'neocyclist'` [VERIFIED: `cyclist.mjs:60`, `neocyclist.mjs:41`].
- **Hook:** `repl.mjs` `setPattern` already calls an optional `editPattern(pattern)` just before `scheduler.setPattern` [VERIFIED: `packages/core/repl.mjs:221`]. The main REPL doesn't use it (only the docs' `MiniRepl.jsx` does). We pass `editPattern: (pat) => stack(pat, wocDriver)` where the website creates its REPL, an insertion in website code, not in Strudel core [GUESS: creation site is `website/src/repl/useReplContext.jsx`; check].

### Stop and restart

Strudel's `stop()` resets cycles to 0, but the world keeps its state. When a scheduler query starts before the mapped range (or at 0 after a stop), the adapter starts a new map piece from the world's current time: it doesn't rewind the world. While Strudel is stopped the world doesn't advance (WoC's transport gate).

## 5. Timeline cache and snapshot history

This is internal machinery, not a user-facing choice. **Why it's needed:** Strudel asks about the same moment several times. The scheduler asks once to play it; the pianoroll asks again to draw it; `off`/`jux` copies of a line ask about shifted times; two `wocline`s ask the same world for different balls; the tile asks to draw it. The simulation can only run forward, once. So it records what it produced, and every reader looks it up. The alternatives are worse: separate simulations per reader would drift apart as soon as the user clicks, and a simulation that only answers its first reader would leave the others silent. The only real choice is how much history to keep.

Each world has **one simulation instance**, kept in a global registry keyed by its identity (section 3), which survives re-evaluation:

```js
const worlds = globalThis.__woc ??= {};   // id → { app, harness, timeline, snapshots, ... }
```

**Registry lifecycle per evaluation:** constructors mark their ids as seen; after evaluation succeeds, worlds not seen are deleted (with their tiles), permanently: no undo (decided). If evaluation fails, nothing is deleted. Only constructors keep a world alive: removing a `wocline` or `wocc` never deletes the world.

As the driver advances a world, the adapter records:

1. **Event timeline**: notes (start, duration, channel, note, velocity) in world seconds. Every pattern reading the world, and every transformed copy, reads this. `wocline(world, i)` filters it by voice *i*'s channel.
2. **Snapshot history**: at a fixed rate of world time (e.g. every 1/120 s), the render state (Gbloink: balls, blocks, collision cues; K-Diagram: cursors, current nodes; TimeSliders: slider values) and the control output values.

The snapshot history serves two purposes:

- **Drawing**: the tile draws the snapshot at the audible playhead (section 6).
- **Signals**: `wocc(kd, i)` at time t interpolates the control output value from the snapshots (section 8).

Both are pruned to a few cycles back, for drawing and shifted reads.

Transformations: `fast`, `off`, `jux`, small `early`/`late` read the cache at shifted times and work. `rev` and large `early` read beyond the frontier and get nothing in v1.

Haps: value `{ note, gain: vel/127, channel }`, with `whole` and `part` built as in `goldenpond.mjs` `buildPatternFromTickEvents`, and `.splitQueries()`.

## 6. Interaction and visual timing (decided)

Principle: **what you see is what you hear.** The lag goes on the input, not between picture and sound.

- **The tile draws the world at the audible playhead**, from the snapshot history. You see a ball hit a block when you hear it.
- **A user action is applied at the simulation frontier**: the furthest point the scheduler has already pulled, about 0.1–0.2 s ahead of the playhead. Already-scheduled events are never contradicted. Ball behaviour always matches the visible blocks.
- **Cost:** a lag of roughly scheduler lookahead plus latency between clicking and the block appearing or disappearing. Acceptable: none of the v1 apps uses dragging.
- Knobs and buttons show their new position immediately (they are UI); their effect is heard and seen with the same lag.

Possible later [CLAUDE PROPOSAL, not in v1]:

- **`capture(n)`**: take the last *n* cycles a `wocline` played and freeze them into an ordinary fixed loop. Let Gbloink run until it plays a phrase you like, capture it, then loop and transform it like any Strudel pattern while the world plays on. The loop would need saving with the session, since it can't be regenerated.
- Rollback (a long lookahead with interaction, by re-running from snapshots) is dropped: the short horizon plus input lag (above) makes it unnecessary.

## 7. Changes needed in World of Cake

### 7.1 Note duration on `Event` [CLAUDE PROPOSAL; Phil agreed notes should carry durations]

Add an optional `duration:Float` field to `Event` (0 = unknown), set by `emitNote` on the NoteOn. NoteOffs are still emitted. Native adapters ignore the field, so native behaviour and `NoteOutputScheduler`'s rules are unchanged. The Strudel adapter uses `duration` and ignores NoteOffs for notes that have one; for raw NoteOn/NoteOff it pairs them in the cache (not needed for v1). Add a test.

### 7.2 Web target (decided)

A new target, **`web`**, in the WoC repo, parallel to `openfl/`, `juce/` and `rack/`:

- `apps/<app>/web/` per app and `core/web/` for shared code, in Haxe compiled to JS. No OpenFL/Lime.
- **Rendering: Canvas2D in v1** (decided). Panels, K-Diagram network, sliders, Gbloink blocks and balls are all simple 2D. Gbloink's GPU trails (`GpuTrailSurface`) become translucent-overdraw trails as in Rack's `GbloinkTrails.cpp`. WebGL (`js.html.webgl`) stays an option for trails later.
- **Panels from Layla:** a `web` overlay and a laylagen emitter, reusing the OpenFL/VST layout (not Rack's). A small Canvas2D widget set mirrors the ~10 Layla widget types: PanelBox, PanelText, PanelTitle, Knob, Slider, Toggle, Button, SemanticSelect, PlayArea, TextInput, PanelStatus.
- **Renderers read state passed in, not the live model**, because the tile draws a snapshot at the playhead (section 6). The harnesses' flat getters define what a snapshot holds.
- **WoC builds the bundle; this repo copies it** (decided), like `goldenpond.js`. One bundle with all three harnesses and renderers, exposed under one namespace (section 11.3).

## 8. Controllers as Strudel signals (K-Diagram, TimeSliders)

`wocc(world, i)` (decided) returns a continuous pattern (`signal`) whose value at t is control output *i* (0–1), interpolated from the snapshot history (decided). Because it is an ordinary pattern, it works as an argument to any Strudel control.

```js
note("c a f e").s("sawtooth").lpf(wocc(ts, 0).range(200, 4000))
```

Indices follow each app's EDN `:outputs` [VERIFIED: `apps/kdiagram/app.edn`, `apps/timeslider/app.edn`]:

| World | Index → output |
| --- | --- |
| `kdiag()` | 0 `red-x`, 1 `red-y`, 2 `green-x`, 3 `green-y`, 4 `blue-x`, 5 `blue-y` |
| `timeslider()` | 0–7 → `lane1`–`lane8` (the web target follows the OpenFL/VST layout's 8 lanes; Rack has 4) [VERIFIED: web bundle smoke test] |

[CLAUDE PROPOSAL] Later, also accept the EDN id: `wocc(kd, 'red-x')`. It must be single-quoted, because double quotes are mini-notation in the REPL (the same catch as GoldenPond's string arguments).

Signals are sampled at hap onsets inside the scheduler window, which is never beyond the frontier.

Using the published control output values, not the CC event stream, avoids flooding the cache. It also matches what Rack outputs as CV.

## 9. Harmonic correction with GoldenPond

**Where it lives (decided):** `gpfit` belongs to **GoldenPond's own Strudel integration** (`gp4strudel/strudel/website/src/repl/goldenpond.mjs`), not to this repo. It is useful with any Strudel pattern, so GoldenPond's own Strudel site gets it too, and this repo picks it up through GoldenPond's patch like `gpond`/`gpline`.

**Naming:** `fit` is already a Strudel function (`packages/core/pattern.mjs:3658`, fits a sample to its event duration), so it can't be used. Decided: **`gpfit`** (Phil), matching `gpond`/`gpline`; checked free in Strudel. (`correct` and `wocfit` were considered; `wocfit` would wrongly suggest it only works on WoC patterns.)

`gpfit` takes the `GoldenData` object that `gpond()` returns, as a plain argument (decided):

```js
const gd = gpond(60, 'minor', '1,4,5,1', 4)
const gb = gbloink('gb')
$: gpline(gd, '...').s("sawtooth")
$: wocline(gb, 0).gpfit(gd).s("piano")
$: note(irand(24).add(48).segment(8)).gpfit(gd).s("gm_marimba")   // note(), not n(): n picks samples
```

```js
// SKETCH
register('gpfit', (gd, pat) => pat.withHaps(haps => ... hap.value.note =
  gd.correct(note, cycleToTicks(gd, hap.whole.begin), prevNote)))
// cycleToTicks: cycles × GOLDENPOND_BEATS_PER_CYCLE × gd.ppq, as in goldenpond.mjs
```

- **No changes to GoldenPond's Haxe code.** `correct()` is already exposed, and `register` passes `gd` straight through. The only addition is `gpfit` itself in `goldenpond.mjs`.
- **No harmony pattern is needed.** Each note is corrected at its own start time, in cycles, so it lines up with `gpline` and works whatever the world's time base is.
- Notes are corrected at their start, matching Rack's table approach.
- `previousNote` only sets melodic direction. `gpfit` must not depend on WoC, so [CLAUDE PROPOSAL]: if a hap's value carries a `prevNote` field, `gpfit` uses it; otherwise it approximates with the previous onset in the same query, or omits it. `wocline` fills `prevNote` from the full timeline (previous note on the same channel), so WoC lines get exact, transformation-proof direction without GoldenPond knowing about WoC.

## 10. UI

### Layout (decided)

- Horizontally split window: Strudel editor on top, strip of WoC tiles at the bottom, side by side like a VCV Rack row (but with the OpenFL/VST panel layout). Resizable divider; the strip scrolls horizontally [CLAUDE PROPOSAL].
- Tiles are large enough to play.
- Tile layouts come from the same Layla as the VST (section 7.2).

### Lifecycle (decided)

- The code is the source of truth: evaluating `gbloink('gb')` creates the world and its tile, named `gb`. There is no "Add world" button: worlds are made in code.
- Worlds have their own pause and mute (model gates, already on the panels), so code needn't be commented out to silence them.
- Removing or commenting out a world's constructor line (or changing its id) and re-evaluating deletes the world and its tile, permanently. Losing it is acceptable. Removing a `wocline`/`wocc` doesn't affect the world.

### Persistence (decided)

A saved or shared session includes the worlds' states, not just the code. Each world serialises itself with `exportStateJson()`, and restores with `importStateJson()` when its constructor first runs in a loaded session [VERIFIED: both are on `ISequencer`; round-trip checked in WoC's web smoke test].

**For now (decided):** the JSON goes in a **comment in the code**, so it survives anything that saves, shares or copies the code. To revisit later. Sizes: Gbloink with 20 blocks is ~3 KB of JSON.

Details to settle when building it [CLAUDE PROPOSAL]: one trailing comment block per world, e.g. `// woc-state gb: {...}`, written at save/share time and read when the world's constructor first runs. Whether to base64 it, and when exactly it's rewritten (on save only, or kept current), depend on how Strudel saves and shares [GUESS: as text in its local pattern store and in share links; check].

### Knobs are for hands, code is for structure (decided)

There is no way to drive a world's knobs from code (no `wocset`). Knobs are a good input paradigm and should stay the hands-on control; code plays to its own strengths. (Phil: typing `lpf(500)`, then `lpf(600)`... is "the world's least ergonomic knob".)

### Tile header

Minimal: the world's id, so the tile can be matched to its line of code. Pause, mute and reset are already on the Layla panels. Code↔tile highlighting (hovering a tile highlights its id in the code) remains a possible later nicety [CLAUDE PROPOSAL].

### Mounting in Strudel

All strip code lives in new files. The only edit to Strudel's UI is **one insertion** in `website/src/repl/Repl.jsx` (or the editor layout component) that mounts `<WocStrip/>` under the editor (decided).

## 11. Repo and build pipeline

### 11.1 Shape (built, 14 Nov; see `README.md`)

```
wocstrudel/
  upstream.lock               # STRUDEL_SHA to build + GoldenPond/WoC versions seen
  scripts/lib.sh              # settings: STRUDEL_URL, GOLDENPOND_DIR, WOC_DIR
  scripts/update.sh           # lock to latest upstream Strudel (clones on first run)
  scripts/prepare.sh          # clean Strudel at STRUDEL_SHA (+ pnpm install when needed)
                              #   → GoldenPond: haxe js-site.hxml, gp4strudel/patch.sh, copy runtime
                              #   → WoC: core/web/build-web.sh, copy build/web/woc.js
                              #   → copy woc4strudel/strudel/**, run woc4strudel/patch-insertions.sh
  scripts/build.sh            # prepare + static site → dist/
  scripts/dev.sh              # prepare + Strudel dev server
  woc4strudel/strudel/...     # our new files (woc.mjs adapter; later the strip)
  woc4strudel/patch-insertions.sh
  woc4strudel/test/integration.mjs
  strudel/  dist/             # generated (gitignored)
```

- **Sources:** Strudel from codeberg at the locked SHA. GoldenPond and WoC default to the sibling **working trees** (so uncommitted work is picked up); `GOLDENPOND_DIR` / `WOC_DIR` can point at clean clones.
- **Reproducibility (accepted):** builds use the locked Strudel SHA; `update.sh` moves it, and a new lock is kept only if it builds and works.
- **Patch rule:** every change to an existing Strudel file is an **anchored insertion** (or a JSON key edit) via GoldenPond's `strudel_patch.py`, never a whole-file copy. A missing anchor stops the build. Insertions are idempotent and compose: both integrations insert their module line into `util.mjs`.
- **First result (14 Nov):** locked to upstream Strudel `0cb63412` (8 Nov). All anchors matched; the static site built (75 pages); `integration.mjs` passed. With both integrations, Strudel's own files change by **12 lines in 4 files**. Upstream `util.mjs` had already changed since GoldenPond's old checkout, so the old whole-file copy would have silently reverted it.

### 11.2 GoldenPond's patch script (done, 14 Nov)

`gp4strudel/patch.sh` now uses anchored insertions (`gp4strudel/strudel_patch.py`); the whole-file masters for `util.mjs`, `astro.config.mjs` and `jsdoc.config.json` are removed. Its output on GoldenPond's old Strudel checkout is byte-identical to the old copies, and re-running changes nothing. What it inserts:

| File | GoldenPond's change | Clean replacement |
| --- | --- | --- |
| `website/src/repl/util.mjs` | 1 line: `modules.push(import('./goldenpond.mjs'));` before `return evalScope(...)` in `loadModules()` | Insert before the anchor `return evalScope(settingPatterns, ...modules);` |
| `website/astro.config.mjs` | 1 line (+ comment): `noExternal: ['superdough'],` inside `vite.ssr` | Insert after the anchor `ssr: {` inside `vite:`. If upstream ever sets `noExternal` itself, merge rather than insert |
| `packages/transpiler/index.mjs` | 1 import line | Already done by insertion |
| `jsdoc/jsdoc.config.json` | `excludePattern` regex and `plugins` paths changed | Structured JSON edit (load, set two keys, write) rather than text |

This repo's `woc4strudel/patch-insertions.sh` reuses the same helper.

### 11.3 Two Haxe bundles on one page

GoldenPond's bundle and WoC's bundle both run in the REPL page. GoldenPond's is built with `-D js-classic -D shallow-expose` (`js-site.hxml`):

- **`js-classic`** removes Haxe's usual wrapper function. Haxe's runtime helpers (`$hxClasses`, `$hxEnums`, `HxOverrides`, `Std`, `EReg`, `js_Boot`...) and every class become top-level `var`s.
  - Loaded as a classic `<script>` (GoldenPond's standalone `goldenpond-strudel.js` path), those are true browser globals.
  - Loaded via Vite as an ES module (the REPL path, `import './goldenpond-runtime.js'`), they are module-scoped, so harmless.
- **`shallow-expose`** puts every `@:expose`d class on `window` **by its bare class name**: `GoldenData`, `Mode`, `Note`, `ChordProgression`, `TimeManipulator`, `MidiInstrumentContext`, `LineGenerator`, ... `goldenpond.mjs` relies on this (`globalThis.GoldenData`).

The risks for adding a second Haxe bundle:

1. **Name collisions on `window`.** If WoC exposed with `shallow-expose`, its class names would land in the same global namespace as GoldenPond's and Strudel's user-facing globals. One would overwrite the other depending on load order (e.g. two different `Scale` or `Note` classes), with no error.
2. **Shared Haxe runtime.** If both bundles were loaded unwrapped as classic scripts, they would share `$hxClasses` and overwrite each other's `HxOverrides`, `Std`, `js_Boot` etc. The two bundles can come from different Haxe versions or different dead-code elimination, so one could get a helper missing a function it needs.

**Rule for the WoC bundle (done):** built **without** `js-classic` (Haxe's default wrapper keeps its runtime private) and **without** `shallow-expose`. It exposes `WoC.Gbloink`, `WoC.KDiagram`, `WoC.TimeSlider` and nothing else. GoldenPond needs no change. Verified in Node (`woc4strudel/test/integration.mjs`, both bundles loaded together) and in the built site.

### 11.4 Licence

The combined site is AGPL (Strudel's licence). Accepted.

## 12. Decisions, proposals and remaining checks

### Decided by Phil

- WoC worlds become Strudel patterns, following GoldenPond's integration conventions.
- v1 worlds: Gbloink (notes), K-Diagram and TimeSliders (controllers).
- API shape: constructors `gbloink(id)`, `kdiag(id)`, `timeslider(id)` return world objects; `wocline(world, i)` extracts a note pattern per voice (Gbloink ball; index required, no "all voices" form); `wocc(world, i)` extracts a control signal usable as any Strudel control argument.
- World identity is an explicit id string. No transpiler magic.
- Deleting a world's constructor line deletes the world permanently (no undo). Removing a `wocline`/`wocc` never deletes a world.
- Saved and shared sessions include world states, for now as JSON in a code comment (to revisit).
- The driver: automatic, no user code; worlds run while Strudel plays and stop when it stops.
- No `capture(n)` in v1.
- No driving knobs from code; no "Add world" button.
- The GoldenPond correction transformation is called `gpfit`, takes `GoldenData` directly, and lives in GoldenPond's own Strudel integration.
- Notes carry durations; NoteOn/NoteOff stay available.
- New `web` target in WoC: Haxe → JS, Canvas2D in v1, no OpenFL, in folders parallel to the other targets. WoC builds the bundle; this repo copies it.
- `wocc` signals are interpolated from the snapshot history.
- World time stays in seconds, independent of Strudel's cps.
- Visuals match audio: tiles show the world at the audible playhead; user actions take effect at the simulation frontier; the lag goes on the input.
- Split-window UI with a strip of playable tiles; layouts from the same Layla as the VST.
- Code is the source of truth for which worlds exist.
- This repo pulls current Strudel, GoldenPond patches and the WoC bundle, and patches them together; builds are locked to known-good SHAs.
- The strip is mounted via one insertion in Strudel's UI; all strip code is in new files.
- GoldenPond's `patch.sh` switches to insertion-style patches.
- AGPL for the combined site.

### Claude proposals, not yet agreed

- EDN ids as an alternative to indices in `wocc` (section 8).
- Later: `capture(n)` (not v1), code↔tile highlighting.

Implemented on 14 Nov as proposed, without objection: the `duration` field on `Event` (7.1), `prevNote` on hap values for `gpfit` (section 9), and the `WoC.*` namespace rule (11.3).

The timeline cache and snapshot history (section 5) are necessary internals rather than a proposal.

### Remaining checks [GUESS]

- [ ] The Rack GoldenPond + Gbloink wiring (module code not read). Low priority now that `gpfit` doesn't depend on it.
- [x] Mount point: `components/ReplEditor.jsx` (the main REPL layout).
- [x] REPL creation: `useReplContext.jsx` (`new StrudelMirror({...})`, which passes `editPattern`/`beforeEval` through to `repl()`).
- [ ] How Strudel saves and shares code, to place the world-state comment (section 10).
- [ ] Snapshot rate and memory for Gbloink (balls + ~30 blocks at 120 Hz is small, but measure).
- [x] Gbloink ball channels: 1, 2, 3 by default (`Gbloink.initBalls`); restored from state JSON.
- [x] `withHaps` / `withValue` exist as used by `gpfit` (tested).

### Open

- [ ] Persistence details: comment format, base64 or not, when it's rewritten (section 10).

## 13. Order of work [CLAUDE PROPOSAL]

**In WoC:**

1. ✅ (14 Nov) `duration` on `Event`, set by `emitNote`; checks added to `TestSequencerCoreStatus`; all headless suites pass.
2. Web target:
   - ✅ (14 Nov) `web` overlays (`apps/<app>/web.edn` = `{:extends :openfl}`); `<App>Web` classes extending the harnesses with `drainEvents()`, `outputs()`, `snapshot()`; `core/web/woc-web.hxml` → `build/web/woc.js` (115 KB, `WoC.*` only); `core/web/build-web.sh`; Node smoke test. Documented in WoC's `docs/APP_TARGETS.md` §8a.
   - ✅ (14 Nov) Canvas2D panels. laylagen gained `:widget-package` / `:view-package` (`:application` keys, defaults unchanged; output for every existing target verified byte-identical, vendored JAR rebuilt, new laylagen test). The web overlays point the generated compositions at `worldofcake.web.ui` (Canvas2D ports of the OpenFL widgets, same constructors, reusing `ComponentCommon`) and at `<App>WebView` (ports of the OpenFL views; Gbloink with trails and ripples). Play areas draw from **snapshots** with ages in model time, so a tile can show the playhead while the model runs ahead; widgets act on the live model (the frontier). Host: `new WoC.Panel(element, world)`, `panel.draw(snapshot?)`, `panel.destroy()`; it never advances time. `core/web/play.html` runs all three in a browser with a small WebAudio synth; checked in headless Chrome (blocks, knob drag, selects, pause, lane click, label edit; no console errors). Not yet: keyboard shortcuts.

**In GoldenPond:**

3. ✅ (14 Nov) `gp4strudel/patch.sh` uses anchored insertions (`strudel_patch.py`); whole-file masters removed; docs updated.
4. ✅ (14 Nov) `gpfit(gd)` in `goldenpond.mjs` (honours `value.prevNote`), documented in `GOLDENPOND_STRUDEL_REPL.md`, tested via this repo's `integration.mjs`.

**In this repo:**

5. ✅ (14 Nov) Build pipeline: `upstream.lock`, `update.sh`, `prepare.sh`, `build.sh`, `dev.sh`, `woc4strudel/` with the WoC module and its `util.mjs` insertion, integration test. Locked to upstream `0cb63412`; site builds.
6. ✅ (14 Nov) Strudel adapter, built as designed (`woc4strudel/strudel/website/src/repl/`):
   - `woc.mjs`: `gbloink(id)`, `kdiag(id)`, `timeslider(id)`, `wocline(world, ball)` (haps `{ note, velocity, prevNote }`), `wocc(world, i)` (a `signal`). Clear errors for a missing/double-quoted/duplicate id, a non-world, bad indices, `wocline` on a controller.
   - `woc-core.mjs`: registry (`globalThis.__wocWorlds`), driver, timeline, persistence. No WoC bundle import, so the REPL setup can import it.
   - **Simplification of section 5:** events and snapshots are stamped in **cycles** as the world advances (each step's cycle range is known), so there is no seconds↔cycles map to look up later. The world still advances `span / cps` seconds per query. A restart (cycles go back) clears the timeline, not the world. History kept: 12 s of world time behind the frontier (at least 4 cycles); snapshots every 1/60 s.
   - Driver is stacked **first** (`stack(wocDriver, pattern)`), so worlds advance before `wocline` reads them in the same query.
   - Lifecycle hooks: the existing `beforeEval` (wrapped) starts an evaluation; `editPattern` (called once per successful evaluation) deletes unseen worlds and installs the driver.
7. ✅ (14 Nov) The strip (`WocStrip.jsx`): one tile per world (id, app name, `WoC.Panel`), drawn each frame at the playhead (`getTime()`, Strudel's own visual time) while playing and live when stopped; input goes to the live model (the frontier). Resizable by dragging its top edge (height remembered). Hidden when there are no worlds.
8. ✅ (14 Nov) Persistence v1: a "Save states in code" button in the strip writes `// woc-state <id> <json>` lines under a header at the end of the code; a world restores from its line when its constructor first runs. Not automatic yet: the code is saved/shared as usual after pressing it.
9. Insertions into Strudel: 2 lines in `useReplContext.jsx` (import + `...wocReplOptions({ beforeEval: () => audioReady })` after the existing `beforeEval`), 2 in `components/ReplEditor.jsx` (import + `<WocStrip />` above the error message), 1 in `util.mjs`. With GoldenPond's, Strudel's files change by 16 lines in 6 files.
10. Tested: `woc4strudel/test/integration.mjs` simulates evaluations and scheduler queries against the real modules (timing, lines per ball, pianoroll re-reads, no advance from non-scheduler queries, signals, restart, cps change, deletion, restore, errors); headless Chrome against the dev server (tiles, clicks, playback advancing worlds, kdiag removal, state lines, frozen on stop, clean console); static build passes.
   Known limits: audio export (`renderPatternAudio`) doesn't run worlds, so WoC lines are silent in exports; only the main REPL layout has the strip (not embed/Udels); keyboard shortcuts aren't routed to panels.
11. Next / later, if wanted: automatic state saving (e.g. on share), K-Diagram as a note source, `capture(n)`, highlighting.
