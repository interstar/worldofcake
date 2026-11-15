// Smoke test for the web bundle: load it headless in Node, run each world,
// and check it produces what the Strudel integration relies on.
//   node core/web/test/smoke.cjs build/web/woc.js
'use strict';
const path = require('path');

const bundle = path.resolve(process.argv[2] || 'build/web/woc.js');
const exportsObj = require(bundle);
const WoC = exportsObj.WoC;

let failures = 0;
function check(cond, msg) {
  if (!cond) {
    console.error('FAIL: ' + msg);
    failures++;
  }
}

function run(world, seconds, step) {
  const events = [];
  for (let t = 0; t < seconds; t += step) {
    world.advanceTime(step);
    events.push(...world.drainEvents());
  }
  return events;
}

check(WoC && WoC.Gbloink && WoC.KDiagram && WoC.TimeSlider, 'bundle exposes WoC.Gbloink, WoC.KDiagram, WoC.TimeSlider');
check(globalThis.Gbloink === undefined && globalThis.GoldenData === undefined, 'bundle exposes nothing outside WoC');

// Gbloink starts with no blocks; a click in the play area adds one.
function addBlocks(gb) {
  for (let x = 80; x < gb.width; x += 140) {
    for (let y = 70; y < gb.height; y += 120) gb.click(x, y);
  }
}

// Gbloink: notes with durations, per-ball channels, deterministic for a seed.
{
  const gb = new WoC.Gbloink(42);
  addBlocks(gb);
  check(gb.ballCount() === 3, 'Gbloink has 3 balls');
  const channels = [0, 1, 2].map((i) => gb.ballChannel(i));
  check(new Set(channels).size === 3, `balls have distinct channels (${channels})`);
  const events = run(gb, 20, 1 / 60);
  const ons = events.filter((e) => e.type === 0);
  check(ons.length > 0, 'Gbloink plays notes in 20 s');
  check(ons.every((e) => e.duration > 0), 'every Gbloink note-on carries a duration');
  check(ons.every((e) => channels.includes(e.channel)), 'note channels are ball channels');
  const snap = gb.snapshot();
  check(snap.balls.length === 3 && Array.isArray(snap.blocks), 'Gbloink snapshot has balls and blocks');
  check(Math.abs(snap.time - 20) < 0.1, `snapshot time follows model time (${snap.time})`);

  // Same seed and same host steps replay exactly. (Different step sizes agree
  // over short spans, see core TestRealTime, but collisions amplify tiny
  // differences over long runs, so they are not compared here.)
  const again = new WoC.Gbloink(42);
  addBlocks(again);
  const replay = run(again, 20, 1 / 60).filter((e) => e.type === 0);
  const key = (es) => es.map((e) => `${e.time.toFixed(6)}:${e.channel}:${e.data2}`).join(',');
  check(key(replay) === key(ons), `same seed and steps → identical notes (${ons.length} vs ${replay.length})`);

  const state = gb.exportStateJson();
  const restored = new WoC.Gbloink(1);
  restored.importStateJson(state);
  check(restored.snapshot().blocks.length === snap.blocks.length, 'state JSON round-trips blocks');
  console.log(`Gbloink: ${ons.length} notes in 20 s, channels ${channels}, ${snap.blocks.length} blocks, state ${state.length} chars`);
}

// K-Diagram: six control outputs that move.
{
  const kd = new WoC.KDiagram(7);
  const ids = kd.outputIds();
  check(ids.join(',') === 'red-x,red-y,green-x,green-y,blue-x,blue-y', `K-Diagram output ids (${ids})`);
  const first = kd.outputs().slice();
  run(kd, 10, 1 / 60);
  const later = kd.outputs();
  check(later.length === 6 && later.every((v) => v >= 0 && v <= 1), 'K-Diagram outputs are 0..1');
  check(later.some((v, i) => v !== first[i]), 'K-Diagram outputs change over time');
  const snap = kd.snapshot();
  check(snap.nodes.length > 0 && snap.cursors.length === 3, 'K-Diagram snapshot has nodes and cursors');
  console.log(`K-Diagram: ${snap.nodes.length} nodes, outputs ${later.map((v) => v.toFixed(2))}`);
}

// TimeSliders: one output per lane.
{
  const ts = new WoC.TimeSlider();
  run(ts, 5, 1 / 60);
  const snap = ts.snapshot();
  check(snap.sliders.length > 0 && ts.outputs().length === snap.sliders.length, 'TimeSliders: one output per lane');
  console.log(`TimeSliders: ${snap.sliders.length} lanes, ids ${ts.outputIds()}, outputs ${ts.outputs().map((v) => v.toFixed(2))}`);
}

// Gbloink display sources: one pitch-class profile per ball, in each snapshot's
// `displays`, fed by the notes the model actually output (not while muted).
{
  const gb = new WoC.Gbloink(42);
  addBlocks(gb);
  const HALF_LIFE = 10;
  const ons = run(gb, 30, 1 / 60).filter((e) => e.type === 0);
  const snap = gb.snapshot();
  check(Array.isArray(snap.displays) && snap.displays.length === 3, 'Gbloink snapshot has 3 displays');
  // Expected profile per channel, recomputed from the note-ons.
  const expected = new Map();
  for (const e of ons) {
    const p = expected.get(e.channel) ?? { counts: new Array(12).fill(0), last: -1, lastTime: 0, stamps: new Array(12).fill(0) };
    const pc = e.data2 % 12;
    p.counts[pc] = p.counts[pc] * Math.pow(0.5, (e.time - p.stamps[pc]) / HALF_LIFE) + 1;
    p.stamps[pc] = e.time;
    p.last = e.data2;
    p.lastTime = e.time;
    expected.set(e.channel, p);
  }
  let matched = 0;
  for (const d of snap.displays) {
    check(d.weights.length === 12 && d.weights.every((v) => v >= 0 && v <= 1), 'display weights are 12 values 0..1');
    check(Math.max(...d.weights) === 1 || d.last < 0, 'display weights are relative to the most played pitch class');
    for (const p of expected.values()) {
      const raw = p.counts.map((c, pc) => c * Math.pow(0.5, (snap.time - p.stamps[pc]) / HALF_LIFE));
      const top = Math.max(...raw);
      if (p.last === d.last && raw.every((v, i) => Math.abs(v / top - d.weights[i]) < 1e-6)
          && Math.abs(d.age - (snap.time - p.lastTime)) < 1e-6) matched++;
    }
  }
  check(matched === 3, `each display matches one ball's notes (${matched}/3)`);
  const before = JSON.stringify(gb.snapshot().displays.map((d) => d.last));
  gb.setMuted(true);
  const mutedNotes = run(gb, 10, 1 / 60).filter((e) => e.type === 0).length;
  const mutedSnap = gb.snapshot();
  check(mutedNotes === 0 && JSON.stringify(mutedSnap.displays.map((d) => d.last)) === before,
    'muted: no notes, and the displays record none');
  check(mutedSnap.displays.every((d, i) => d.last < 0 || d.age > snap.displays[i].age), 'muted: the last notes age');
  console.log(`Gbloink displays: last notes ${snap.displays.map((d) => d.last)}`);
}

// Panels: each world builds its panel (widgets from the generated web composition)
// and its view draws a snapshot without throwing. A stub canvas context stands in
// for the browser; play.html exercises the real thing.
function stubContext() {
  const calls = { n: 0 };
  const ctx = new Proxy({}, {
    get(target, key) {
      if (key === 'calls') return calls;
      if (key === 'getTransform') return () => ({ a: 1, b: 0, c: 0, d: 1, e: 0, f: 0 });
      if (key in target) return target[key];
      return () => { calls.n++; };
    },
    set(target, key, value) { target[key] = value; return true; },
  });
  return ctx;
}
for (const [name, world, minComponents] of [
  ['Gbloink', new WoC.Gbloink(7), 10], ['K-Diagram', new WoC.KDiagram(7), 10], ['TimeSliders', new WoC.TimeSlider(), 24],
]) {
  check(typeof world.createView === 'function', `${name}: createView`);
  const view = world.createView();
  check(view.components.length >= minComponents, `${name}: panel has ${view.components.length} interactive widgets`);
  check(view.panelWidth > 0 && view.panelHeight > 0, `${name}: panel size`);
  const ctx = stubContext();
  for (let i = 0; i < 30; i++) {
    world.advanceTime(1 / 30);
    world.drainEvents();
    view.draw(ctx, world.snapshot());
  }
  check(ctx.calls.n > 100, `${name}: panel draws (${ctx.calls.n} canvas calls)`);
  console.log(`${name} panel: ${view.panelWidth}x${view.panelHeight}, ${view.components.length} interactive widgets`);
}
check(typeof WoC.Panel === 'function', 'bundle exposes WoC.Panel');

if (failures) {
  console.error(`${failures} smoke check(s) failed`);
  process.exit(1);
}
console.log('Web bundle smoke test passed.');
