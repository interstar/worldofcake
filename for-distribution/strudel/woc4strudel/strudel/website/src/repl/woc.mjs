/**
 * World of Cake in the Strudel REPL (wocstrudel).
 *
 *   const gb = gbloink('gb')            // a world (and its tile), kept across re-evaluation
 *   const kd = kdiag('kd')
 *   const ts = timeslider('ts')
 *   $: wocline(gb, 0).s('piano')        // red ball's notes
 *   $: note("c2 eb2").s('sawtooth').lpf(wocc(kd, 0).range(200, 4000))   // K-Diagram red X
 *
 * Use single quotes for ids: double quotes are mini-notation in the REPL.
 *
 * `./woc-runtime.js` is World of Cake's web bundle (`build/web/woc.js`, copied by
 * scripts/prepare.sh). It defines `globalThis.WoC` and nothing else.
 * The machinery (registry, driver, timeline) is in ./woc-core.mjs.
 */
import './woc-runtime.js';
import { Pattern, Hap, TimeSpan, Fraction, signal } from '@strudel/core';
import { WocWorld, wocWorld } from './woc-core.mjs';

export const packageName = '@wocstrudel/woc';

const WoC = globalThis.WoC;
if (!WoC?.Gbloink) {
  console.error('[wocstrudel] World of Cake bundle did not load (globalThis.WoC missing)');
}

function checkId(fn, id) {
  if (id === undefined) {
    throw new Error(`${fn}() needs an id, e.g. ${fn}('a'). The id keeps the world alive across re-evaluation and names its tile.`);
  }
  if (typeof id !== 'string') {
    throw new Error(`${fn}(): the id must be a single-quoted string, e.g. ${fn}('a'). (Double quotes are mini-notation in the REPL.)`);
  }
  if (!/^[A-Za-z0-9_-]+$/.test(id)) {
    throw new Error(`${fn}('${id}'): ids may use letters, digits, _ and - only.`);
  }
  return id;
}

/**
 * A Gbloink world: three balls bouncing among blocks you click into its tile.
 * Read its notes with `wocline(world, ball)` (0 red, 1 green, 2 blue).
 * @param {string} id single-quoted id, unique in the code
 * @example
 * const gb = gbloink('gb')
 * $: wocline(gb, 0).s('piano')
 */
export const gbloink = (id) => wocWorld('gbloink', checkId('gbloink', id), () => new WoC.Gbloink());

/**
 * A K-Diagram world (a controller in v1): three cursors walking a network.
 * Read its outputs with `wocc(world, i)`: 0 red X, 1 red Y, 2 green X, 3 green Y, 4 blue X, 5 blue Y.
 * @param {string} id single-quoted id, unique in the code
 * @example
 * const kd = kdiag('kd')
 * $: note("c2 eb2").s('sawtooth').lpf(wocc(kd, 0).range(200, 4000))
 */
export const kdiag = (id) => wocWorld('kdiag', checkId('kdiag', id), () => new WoC.KDiagram());

/**
 * A TimeSliders world (a controller): eight lanes you set by clicking; each glides to its target.
 * Read lane i (0..7) with `wocc(world, i)`.
 * @param {string} id single-quoted id, unique in the code
 * @example
 * const ts = timeslider('ts')
 * $: s('bd*4').gain(wocc(ts, 0))
 */
export const timeslider = (id) => wocWorld('timeslider', checkId('timeslider', id), () => new WoC.TimeSlider());

function checkWorld(fn, world) {
  if (!(world instanceof WocWorld)) {
    throw new Error(`${fn}: the first argument must be a world, e.g. const gb = gbloink('gb'); ${fn}(gb, 0)`);
  }
  return world;
}

function checkIndex(fn, index, count, what) {
  const i = typeof index === 'object' && index?._Pattern ? index.__pure : index;
  if (!Number.isInteger(i) || i < 0 || (count !== undefined && i >= count)) {
    throw new Error(`${fn}: the index must be a whole number${count !== undefined ? ` from 0 to ${count - 1}` : ''} (${what}).`);
  }
  return i;
}

/**
 * The notes of one voice of a world, as a Strudel pattern of `{ note, velocity, prevNote }`.
 * For Gbloink the voice is a ball: 0 red, 1 green, 2 blue.
 * Reads what the world has played; it never runs the world itself.
 * @param world a world from gbloink(...)
 * @param {number} index the voice
 * @example
 * const gb = gbloink('gb')
 * $: wocline(gb, 1).s('gm_vibraphone').room(.4)
 */
export function wocline(world, index) {
  checkWorld('wocline', world);
  if (world.kind !== 'gbloink') {
    throw new Error(`wocline: ${world.kind} worlds don't produce note lines in this version; use wocc(${world.id}, i) for their outputs.`);
  }
  const ball = checkIndex('wocline', index, 3, 'the ball: 0 red, 1 green, 2 blue');
  return new Pattern((state) => {
    const channel = world.harness.ballChannel(ball);
    const begin = Number(state.span.begin), end = Number(state.span.end);
    const haps = [];
    for (const n of world.notesIn(begin, end, channel)) {
      const whole = new TimeSpan(Fraction(n.begin), Fraction(n.end));
      const part = whole.intersection(state.span);
      if (!part) continue;
      haps.push(new Hap(whole, part, { note: n.note, velocity: n.velocity, prevNote: n.prevNote }));
    }
    return haps;
  });
}

const OUTPUT_COUNTS = { kdiag: 6, timeslider: 8 };

/**
 * A control output of a world as a continuous signal from 0 to 1, usable as any control's argument.
 * kdiag: 0 red X, 1 red Y, 2 green X, 3 green Y, 4 blue X, 5 blue Y. timeslider: lanes 0..7.
 * @param world a world from kdiag(...) or timeslider(...)
 * @param {number} index the output
 * @example
 * const ts = timeslider('ts')
 * $: note("c3 e3 g3").s('sawtooth').lpf(wocc(ts, 0).range(300, 3000))
 */
export function wocc(world, index) {
  checkWorld('wocc', world);
  const count = OUTPUT_COUNTS[world.kind];
  if (count === undefined) {
    throw new Error(`wocc: ${world.kind} worlds have no control outputs; use wocline(${world.id}, i) for their notes.`);
  }
  const i = checkIndex('wocc', index, count, world.kind === 'kdiag' ? 'K-Diagram outputs' : 'TimeSliders lanes');
  return signal((t) => world.outputAt(i, Number(t)));
}
