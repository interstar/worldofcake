// Integration test, run against the prepared tree (scripts/prepare.sh first):
//   node woc4strudel/test/integration.mjs
// Loads the real patched REPL modules (GoldenPond adapter + WoC adapter) with
// Strudel's own @strudel/core, and checks they coexist and that gpfit works.
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const repl = path.resolve(here, '../../strudel/website/src/repl');

// Haxe bundles attach exports to `window`, else `self`. Give Node a `self`
// (not `window`, which would make Strudel's core think it runs in a browser).
globalThis.self = globalThis;

let failures = 0;
const check = (cond, msg) => {
  if (!cond) {
    console.error('FAIL: ' + msg);
    failures++;
  } else {
    console.log('ok   ' + msg);
  }
};

const core = await import(pathToFileURL(path.join(repl, '../../node_modules/@strudel/core/index.mjs')).href);
const gp = await import(pathToFileURL(path.join(repl, 'goldenpond.mjs')).href);
const woc = await import(pathToFileURL(path.join(repl, 'woc.mjs')).href);

// Both Haxe bundles on one page.
check(typeof globalThis.GoldenData === 'function', 'GoldenPond exposes GoldenData (shallow-expose, as before)');
check(globalThis.WoC && globalThis.WoC.Gbloink && globalThis.WoC.KDiagram && globalThis.WoC.TimeSlider, 'WoC bundle exposes WoC.*');
check(woc.packageName === '@wocstrudel/woc', 'WoC adapter module loads');

// gpfit: a chromatic run corrected to C major, chord I for 4 beats (= 1 cycle).
const gd = gp.gpond(60, 'major', '1', 4);
const chromatic = core.note(core.sequence(...Array.from({ length: 12 }, (_, i) => 60 + i)));
check(typeof chromatic.gpfit === 'function', 'gpfit is a Pattern method');
check(typeof gp.gpfit === 'function', 'gpfit is exported (REPL global)');
const fitted = chromatic.gpfit(gd).queryArc(0, 1).map((h) => h.value.note);
console.log('     C major chord I, 60..71 →', fitted.join(' '));
const cMajor = new Set([0, 2, 4, 5, 7, 9, 11]);
check(fitted.length === 12 && fitted.every((n) => typeof n === 'number' && cMajor.has(((n % 12) + 12) % 12)), 'corrected notes are all in C major');

// Corrections follow the chord active at each note's start. Chord tones only
// (target 2): '1,5' = C major (C E G) for cycle 0, G major (G B D) for cycle 1.
const gd2 = gp.gpond(60, 'major', '1,5', 4).setCorrectionTarget(2);
const two = core.note(core.sequence(61, 61)).slow(2).gpfit(gd2); // 61 at cycle 0 and at cycle 1
const ns = two.queryArc(0, 2).filter((h) => h.hasOnset()).map((h) => h.value.note);
console.log('     61 under chord I (C E G), then under chord V (G B D) →', ns.join(' '));
check(ns.length === 2 && [0, 4, 7].includes(ns[0] % 12) && [7, 11, 2].includes(ns[1] % 12),
  'each note is corrected to the chord active at its start');
// The same holds through transformations: shifted by one cycle, the first note now falls under chord V.
const shifted = core.note(core.sequence(61, 61)).slow(2).late(1).gpfit(gd2).queryArc(1, 2).filter((h) => h.hasOnset())[0].value.note;
check([7, 11, 2].includes(shifted % 12), `a time-shifted note is corrected against the chord at its new time (${shifted})`);

// Note names and plain numbers work; non-pitch haps pass through.
const named = core.note('c#4').gpfit(gd).queryArc(0, 1)[0].value.note;
check(typeof named === 'number' && cMajor.has(named % 12), `note name corrected to a MIDI number (${named})`);
// (No mini-notation parser is loaded in this Node test, so build the sequence explicitly.)
const drums = core.s(core.sequence('bd', 'sd')).gpfit(gd).queryArc(0, 1).map((h) => h.value.s);
check(drums.join(',') === 'bd,sd', 'haps without a pitch pass through unchanged');

// Previous note from the hap (as wocline will provide) is accepted.
const withPrev = core.pure({ note: 61, prevNote: 64 }).gpfit(gd).queryArc(0, 1)[0].value.note;
check(typeof withPrev === 'number', 'a prevNote field on the hap value is accepted');

// A bad argument gives a clear error.
let msg = '';
try {
  chromatic.gpfit({}).queryArc(0, 1);
} catch (e) {
  msg = String(e.message);
}
check(msg.includes('gpond'), 'gpfit with a non-GoldenData argument explains what it needs');

// ---------------------------------------------------------------- WoC adapter
// Simulate the Strudel REPL: an evaluation (beforeEval → constructors → editPattern),
// then the scheduler's contiguous queries with { _cps, cyclist }.
const wc = await import(pathToFileURL(path.join(repl, 'woc-core.mjs')).href);
const opts = wc.wocReplOptions({});
const evaluate = (code, body) => {
  wc.wocBeginEvaluation(code);
  const pat = body();
  return opts.editPattern(pat ?? core.silence);
};
const schedule = (pattern, from, to, cps = 0.5, slice = 0.025) => {
  const haps = [];
  for (let b = from; b < to - 1e-9; b += slice) {
    haps.push(...pattern.queryArc(b, Math.min(to, b + slice), { _cps: cps, cyclist: 'cyclist' }).filter((h) => h.hasOnset()));
  }
  return haps;
};

let gb, kd, ts;
let pattern = evaluate('', () => {
  gb = woc.gbloink('gb');
  kd = woc.kdiag('kd');
  ts = woc.timeslider('ts');
  return core.stack(woc.wocline(gb, 0), woc.wocline(gb, 1), woc.wocline(gb, 2));
});
check(wc.wocWorlds().length === 3, 'constructors create three worlds');
for (let x = 80; x < 700; x += 140) for (let y = 70; y < 500; y += 120) gb.harness.click(x, y);

// Non-scheduler queries (pianoroll) don't advance worlds.
pattern.queryArc(0, 4);
check(gb.harness.logicalTime() === 0, 'a pianoroll-style query does not run the world');

const haps = schedule(pattern, 0, 20);
const t20 = gb.harness.logicalTime();
console.log(`     20 cycles at cps 0.5: world ran ${t20.toFixed(2)} s, ${haps.length} notes`);
check(Math.abs(t20 - 40) < 1e-6, 'the world runs span / cps seconds (20 cycles at 0.5 cps = 40 s)');
check(haps.length > 20, 'wocline produces notes while the scheduler plays');
check(haps.every((h) => typeof h.value.note === 'number' && h.value.velocity > 0 && h.value.velocity <= 1), 'notes have MIDI note and velocity');
check(haps.every((h) => h.whole.end.gt(h.whole.begin)), 'notes have durations');
check(haps.some((h) => h.value.prevNote != null), 'notes carry prevNote (for gpfit)');

// Each ball's line holds only that ball's notes, and re-reading a window gives the same notes.
pattern = evaluate('', () => {
  gb = woc.gbloink('gb');
  kd = woc.kdiag('kd');
  ts = woc.timeslider('ts');
  return core.stack(woc.wocline(gb, 0), woc.wocline(gb, 1));
});
const fresh = schedule(pattern, 20, 30); // continues from cycle 20
check(gb.harness.logicalTime() > t20, 're-evaluation keeps the same world running');
// History keeps 12 s of world time (6 cycles at 0.5 cps) behind the frontier (30).
const key = (h) => h.whole.begin.valueOf().toFixed(6) + ':' + h.value.note;
const played = fresh.filter((h) => h.whole.begin.valueOf() >= 24.5).map(key).sort();
const reread = core.stack(woc.wocline(gb, 0), woc.wocline(gb, 1)).queryArc(24.5, 30).filter((h) => h.hasOnset()).map(key).sort();
check(played.length > 0 && played.join() === reread.join(), `pianoroll re-reads exactly what was played (${played.length} notes)`);
const red = woc.wocline(gb, 0).queryArc(24.5, 30).filter((h) => h.hasOnset()).length;
const green = woc.wocline(gb, 1).queryArc(24.5, 30).filter((h) => h.hasOnset()).length;
check(red + green === played.length && red > 0 && green > 0, `lines split by ball (red ${red}, green ${green})`);
check(woc.wocline(gb, 0).queryArc(10, 20).length === 0, 'history older than 12 s of world time is pruned');
check(gb.frontier >= 30 && woc.wocline(gb, 0).queryArc(gb.frontier + 1e-9, 40).length === 0, 'nothing beyond the frontier');

// The tile's pitch-class wheels come with the snapshot, so at any cycle each wheel's
// last note is the last note its ball had played by then (what you've heard), not the frontier's.
{
  let wheelChecks = 0;
  for (const cycle of [25.13, 26.6, 27.95, 29.4]) {
    const snap = gb.snapshotAt(cycle);
    // The snapshot shown at `cycle` was taken at the end of the last world step before
    // it; compare with the notes up to then.
    const shownAt = gb.snaps.filter((x) => x.cycle <= cycle + 1e-9).pop().cycle;
    const lastNotes = [0, 1, 2].map((ball) => {
      const heard = woc.wocline(gb, ball).queryArc(18, cycle).filter((h) => h.hasOnset() && h.whole.begin.valueOf() <= shownAt + 1e-9);
      return heard.length ? heard[heard.length - 1].value.note : -1;
    });
    // A ball silent since before the kept history (-1 here) can't be checked; the
    // others' last notes must each be on a wheel.
    const shown = snap.displays.map((d) => d.last);
    const unmatched = [...shown];
    const ok = lastNotes.filter((n) => n >= 0).every((n) => {
      const i = unmatched.indexOf(n);
      return i >= 0 && unmatched.splice(i, 1);
    });
    check(ok && lastNotes.some((n) => n >= 0), `wheels at cycle ${cycle} show the notes heard by then (${shown} vs ${lastNotes})`);
    wheelChecks++;
  }
  check(wheelChecks === 4, 'wheel timing checked');
}

// Controllers as signals.
const kdValues = [20.1, 22.3, 25.7, 29.9].map((c) => core.sequence(woc.wocc(kd, 0)).queryArc(c, c + 0.01)[0].value);
check(kdValues.every((v) => v >= 0 && v <= 1), 'wocc values are 0..1');
const lpf = core.note(60).lpf(woc.wocc(kd, 0).range(200, 4000)).queryArc(25, 26)[0].value.cutoff; // lpf's canonical name
check(lpf >= 200 && lpf <= 4000, `wocc works as a control argument (lpf ${lpf.toFixed(0)})`);

// Restart (Strudel stop/start resets cycles to 0): new timeline, the world carries on.
const before = gb.harness.logicalTime();
schedule(pattern, 0, 2);
check(gb.harness.logicalTime() > before, 'after a restart the world continues from where it was');
check(woc.wocline(gb, 0).queryArc(20, 30).length === 0, 'after a restart the old timeline is gone');

// cps change: the world's speed is in seconds, so a faster cps runs it less per cycle.
const t0 = gb.harness.logicalTime();
schedule(pattern, 2, 4, 2);
check(Math.abs(gb.harness.logicalTime() - t0 - 1) < 1e-6, '2 cycles at cps 2 run the world 1 s');

// Persistence: state comments restore a world when its constructor first runs.
const code = wc.codeWithStates('const gb = gbloink(\'gb\')');
check(/\/\/ woc-state gb \{/.test(code), 'state lines are written as comments');
const savedBlocks = gb.harness.blockCount();
evaluate('', () => {}); // no constructors: all worlds deleted
check(wc.wocWorlds().length === 0, 'removing the constructors deletes the worlds');
let restored;
evaluate(code, () => { restored = woc.gbloink('gb'); });
check(restored !== gb && savedBlocks === 20 && restored.harness.blockCount() === savedBlocks,
  `a new world restores its saved state (${restored.harness.blockCount()} blocks)`);

// Errors.
const err = (fn) => { try { fn(); } catch (e) { return String(e.message); } return ''; };
check(err(() => evaluate('', () => { woc.gbloink('a'); woc.gbloink('a'); })).includes('twice'), 'duplicate ids are an error');
check(err(() => woc.gbloink()).includes('needs an id'), 'missing id explains itself');
check(err(() => woc.gbloink(core.pure('a'))).includes('single-quoted'), 'a pattern id (double quotes) explains itself');
check(err(() => woc.wocline({}, 0)).includes('must be a world'), 'wocline checks its world');
check(err(() => woc.wocline(restored, 5)).includes('0 to 2'), 'wocline checks the ball index');
evaluate('', () => { kd = woc.kdiag('kd2'); });
check(err(() => woc.wocc(kd, 6)).includes('0 to 5'), 'wocc checks the output index');
check(err(() => woc.wocline(kd, 0)).includes('wocc'), 'wocline on a controller points to wocc');

// wocc follows the cursors. Checked on a fresh world: a cursor stops for good when it
// reaches K-Diagram's terminus (a dead-end node), often within half a minute.
{
  let kdm;
  const p = evaluate('', () => { kdm = woc.kdiag('kdm'); return core.silence; });
  schedule(p, 0, 6);
  const at = (i, c) => core.sequence(woc.wocc(kdm, i)).queryArc(c, c + 0.01)[0].value.toFixed(4);
  const moving = [0, 1, 2, 3, 4, 5].filter((i) => new Set([0.5, 1.5, 2.5, 3.5, 4.5, 5.5].map((c) => at(i, c))).size > 1);
  check(moving.length > 0, `wocc follows the moving cursors (outputs ${moving} moved in 12 s)`);
}

if (failures) {
  console.error(`${failures} check(s) failed`);
  process.exit(1);
}
console.log('Integration test passed.');
