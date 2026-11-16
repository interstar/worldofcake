// Gbloink in the web bundle: notes, determinism, state, and its pitch-class wheels.
//   node apps/gbloink/web/test/smoke.cjs build/web/woc.js
'use strict';
const { check, loadWoC, run, finish } = require('../../../../core/web/test/support.cjs');
const WoC = loadWoC();
check(typeof WoC.Gbloink === 'function', 'bundle exposes WoC.Gbloink');

// Gbloink starts with no blocks; a click in the play area adds one.
function addBlocks(gb) {
  for (let x = 80; x < gb.width; x += 140) {
    for (let y = 70; y < gb.height; y += 120) gb.click(x, y);
  }
}

// Notes with durations, per-ball channels, deterministic for a seed.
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

// Display sources: one pitch-class profile per ball, in each snapshot's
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

finish('Gbloink web smoke test');
