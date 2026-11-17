/**
 * World of Cake ↔ Strudel: the machinery under the REPL functions (woc.mjs) and
 * the tile strip (WocStrip.jsx). It doesn't import the WoC bundle itself, so the
 * REPL setup code can import it safely; worlds are created by woc.mjs.
 *
 * - Registry: one simulation per world id, surviving re-evaluation
 *   (`globalThis.__wocWorlds`). Constructors mark ids as seen during an
 *   evaluation; after a successful evaluation, unseen worlds are deleted.
 * - Driver: a silent pattern stacked in front of the user's pattern
 *   (`editPattern`). On each scheduler query it advances every world by the
 *   query's length in seconds (span / cps). It is the only thing that advances
 *   worlds; pianoroll and other non-scheduler queries never do.
 * - Timeline: as a world advances, its note events and snapshots are stamped
 *   with the Strudel cycle at which they happened. `wocline` / `wocc` / tiles
 *   only read these. When Strudel's cycle count restarts (stop/start), the
 *   history is cleared; the world itself carries on from where it was.
 * - Persistence: `// woc-state <id> <json>` comment lines in the code restore a
 *   world when its constructor first runs. The strip writes them.
 *
 * See docs/woc-strudel-design-notes.md.
 */
import { Pattern, stack, getTime, getIsStarted, logger } from '@strudel/core';

/** World seconds per simulation step (and per snapshot). */
const STEP = 1 / 60;
/** History kept behind the frontier, in seconds of world time (at least MIN_KEEP_CYCLES). */
const KEEP_SECONDS = 12;
const MIN_KEEP_CYCLES = 4;
const EPS = 1e-9;

const registry = (globalThis.__wocWorlds ??= new Map()); // id -> WocWorld
const listeners = new Set();
let seen = new Set();
let evaluationCode = '';

export class WocWorld {
  constructor(id, kind, harness) {
    this.id = id;
    this.kind = kind; // 'gbloink' | 'kdiag' | 'timeslider'
    this.harness = harness; // WoC.Gbloink etc.
    this.frontier = null; // cycle the world has been advanced to
    this.events = []; // { begin, end, note, velocity, channel, prevNote } (cycles), by begin
    this.snaps = []; // { cycle, snap }, by cycle
    this.maxDuration = 0; // longest note in `events`, in cycles
    this.lastNote = new Map(); // channel -> previous note (for prevNote)
  }

  /** Advance to `end` (cycles) for a scheduler query [begin, end) at `cps`. */
  advanceTo(begin, end, cps) {
    if (!(cps > 0) || !(end > begin)) return;
    if (this.frontier === null || begin < this.frontier - 1e-6) {
      // First query, or Strudel's cycles restarted: new timeline, same world.
      this.events = [];
      this.snaps = [];
      this.maxDuration = 0;
      this.frontier = begin;
    } else if (begin > this.frontier + 1e-6) {
      this.frontier = begin; // a gap the scheduler skipped: the world doesn't run through it
    }
    if (end <= this.frontier) return;
    const h = this.harness;
    let cycle = this.frontier;
    let remaining = (end - this.frontier) / cps;
    while (remaining > EPS) {
      const step = Math.min(STEP, remaining);
      const t0 = h.logicalTime();
      h.advanceTime(step);
      remaining -= step;
      const stepEnd = remaining > EPS ? cycle + step * cps : end;
      this.#record(h.drainEvents(), t0, cycle, stepEnd, cps);
      this.snaps.push({ cycle: stepEnd, snap: h.snapshot() });
      cycle = stepEnd;
    }
    this.frontier = end;
    this.#prune(cps);
  }

  #record(events, t0, cycleStart, cycleEnd, cps) {
    const notes = [];
    for (const e of events) {
      if (e.type !== 0 || e.data3 <= 0) continue; // note-ons only (they carry their duration)
      const begin = Math.max(cycleStart, cycleStart + (e.time - t0) * cps);
      const duration = Math.max(e.duration > 0 ? e.duration : 0.1, 0.01) * cps;
      notes.push({ begin, end: begin + duration, note: e.data2, velocity: e.data3 / 127, channel: e.channel });
    }
    notes.sort((a, b) => a.begin - b.begin);
    for (const n of notes) {
      n.prevNote = this.lastNote.get(n.channel) ?? null;
      this.lastNote.set(n.channel, n.note);
      this.maxDuration = Math.max(this.maxDuration, n.end - n.begin);
      this.events.push(n);
    }
  }

  #prune(cps) {
    const horizon = this.frontier - Math.max(MIN_KEEP_CYCLES, KEEP_SECONDS * cps);
    let i = 0;
    while (i < this.events.length && this.events[i].end < horizon) i++;
    if (i > 0) this.events.splice(0, i);
    let j = 0;
    while (j < this.snaps.length - 1 && this.snaps[j + 1].cycle < horizon) j++;
    if (j > 0) this.snaps.splice(0, j);
  }

  /** Notes overlapping [begin, end) (cycles), optionally only on one MIDI channel. */
  notesIn(begin, end, channel) {
    const out = [];
    const from = lowerBound(this.events, begin - this.maxDuration, (n) => n.begin);
    for (let k = from; k < this.events.length; k++) {
      const n = this.events[k];
      if (n.begin >= end) break;
      if (n.end <= begin) continue;
      if (channel !== undefined && n.channel !== channel) continue;
      out.push(n);
    }
    return out;
  }

  /** The snapshot at `cycle` (the last one at or before it), or null if there is no history. */
  snapshotAt(cycle) {
    const s = this.snaps;
    if (!s.length) return null;
    const k = lowerBound(s, cycle + EPS, (x) => x.cycle) - 1;
    return s[Math.max(0, k)].snap;
  }

  /** Control output `index` (0..1) at `cycle`, interpolated between snapshots. */
  outputAt(index, cycle) {
    const s = this.snaps;
    if (!s.length) return this.harness.outputs()[index] ?? 0;
    const k = lowerBound(s, cycle, (x) => x.cycle);
    if (k <= 0) return s[0].snap.outputs[index] ?? 0;
    if (k >= s.length) return s[s.length - 1].snap.outputs[index] ?? 0;
    const a = s[k - 1], b = s[k];
    const va = a.snap.outputs[index] ?? 0, vb = b.snap.outputs[index] ?? 0;
    const f = b.cycle > a.cycle ? (cycle - a.cycle) / (b.cycle - a.cycle) : 1;
    return va + (vb - va) * f;
  }

  /** What the tile shows: the world at the playhead while playing, the live world when stopped. */
  displaySnapshot() {
    if (!getIsStarted()) return null;
    let now;
    try {
      now = getTime();
    } catch {
      return null;
    }
    return this.snapshotAt(now);
  }

  destroy() {
    this.harness.destroy?.();
    this.events = [];
    this.snaps = [];
  }
}

function lowerBound(arr, value, key) {
  let lo = 0, hi = arr.length;
  while (lo < hi) {
    const mid = (lo + hi) >> 1;
    if (key(arr[mid]) < value) lo = mid + 1;
    else hi = mid;
  }
  return lo;
}

// ---------------------------------------------------------------- registry

export const wocWorlds = () => [...registry.values()];

/** Call `fn` whenever worlds are added or removed. Returns an unsubscribe function. */
export function onWocChange(fn) {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

function changed() {
  for (const fn of listeners) fn();
}

/**
 * The world `id` of `kind`, created with `create()` (a WoC harness) if it doesn't
 * exist yet. Called by the constructors (gbloink etc.) during evaluation.
 */
export function wocWorld(kind, id, create) {
  if (seen.has(id)) {
    throw new Error(`World id '${id}' is used twice. Each world needs its own id.`);
  }
  seen.add(id);
  let world = registry.get(id);
  if (world && world.kind !== kind) {
    deleteWorld(world);
    world = undefined;
  }
  if (!world) {
    world = new WocWorld(id, kind, create());
    const saved = savedState(evaluationCode, id);
    if (saved) {
      try {
        world.harness.importStateJson(saved);
        logger(`[woc] ${id}: restored its saved state`);
      } catch (e) {
        logger(`[woc] ${id}: couldn't restore the saved state (${e.message ?? e})`, 'warning');
      }
    }
    registry.set(id, world);
  }
  return world;
}

function deleteWorld(world) {
  registry.delete(world.id);
  world.destroy();
}

/** Start of an evaluation: forget which worlds were seen. */
export function wocBeginEvaluation(code) {
  seen = new Set();
  evaluationCode = code ?? '';
}

/** After a successful evaluation: delete the worlds whose constructors are gone. */
export function wocEndEvaluation() {
  let any = false;
  for (const world of [...registry.values()]) {
    if (!seen.has(world.id)) {
      deleteWorld(world);
      any = true;
    }
  }
  seen = new Set();
  // Always notify: new worlds may have been created.
  changed();
  return any;
}

// ---------------------------------------------------------------- driver

/** Silent pattern that advances every world on scheduler queries only. */
export const wocDriver = new Pattern((state) => {
  if (state.controls?.cyclist && registry.size) {
    const begin = Number(state.span.begin), end = Number(state.span.end), cps = state.controls._cps;
    for (const world of registry.values()) {
      try {
        world.advanceTo(begin, end, cps);
      } catch (e) {
        console.error(`[woc] ${world.id}:`, e);
      }
    }
  }
  return [];
});

/**
 * Options for Strudel's REPL (merged into the StrudelMirror options in
 * useReplContext.jsx). Wraps the existing `beforeEval`.
 */
export function wocReplOptions({ beforeEval } = {}) {
  return {
    beforeEval: (...args) => {
      wocBeginEvaluation(globalThis.strudelMirror?.repl?.state?.code ?? '');
      return beforeEval?.(...args);
    },
    // Called once per successful evaluation, just before the scheduler gets the pattern.
    // The driver goes first, so worlds have advanced before any wocline reads them.
    editPattern: (pattern) => {
      wocEndEvaluation();
      return stack(wocDriver, pattern);
    },
  };
}

// ---------------------------------------------------------------- persistence

const STATE_HEADER = '// --- World of Cake states (written by the tile strip; restored when a world is first created) ---';
const STATE_LINE = /^[ \t]*\/\/[ \t]*woc-state[ \t]+(\S+)[ \t]+(.*)$/;

/** The saved JSON state for world `id` in `code`, or null. */
export function savedState(code, id) {
  for (const line of (code ?? '').split('\n')) {
    const m = STATE_LINE.exec(line);
    if (m && m[1] === id) return m[2].trim();
  }
  return null;
}

/** `code` with its state block replaced by the current state of every world. */
export function codeWithStates(code) {
  const kept = (code ?? '').split('\n').filter((line) => line !== STATE_HEADER && !STATE_LINE.test(line));
  while (kept.length && kept[kept.length - 1].trim() === '') kept.pop();
  const worlds = wocWorlds();
  if (!worlds.length) return kept.join('\n') + '\n';
  const lines = worlds.map((w) => `// woc-state ${w.id} ${w.harness.exportStateJson().replace(/\s*\n\s*/g, ' ')}`);
  return [...kept, '', STATE_HEADER, ...lines].join('\n') + '\n';
}

/** Write the current world states into the editor's code (as comment lines at the end). */
export function wocSaveStatesToCode() {
  const mirror = globalThis.strudelMirror;
  const view = mirror?.editor;
  if (!view) return false;
  const code = view.state.doc.toString();
  const next = codeWithStates(code);
  if (next === code) return true;
  // Replace only the changed tail, so the cursor and undo history above it are untouched.
  let start = 0;
  while (start < code.length && start < next.length && code[start] === next[start]) start++;
  view.dispatch({ changes: { from: start, to: code.length, insert: next.slice(start) } });
  return true;
}
