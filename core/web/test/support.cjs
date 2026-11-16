// Shared by the web bundle's smoke tests (core/web/test/smoke.cjs and each app's
// apps/<app>/web/test/smoke.cjs): load the bundle, check, run a world, a stub canvas.
'use strict';
const path = require('path');

let failures = 0;
function check(cond, msg) {
  if (!cond) {
    console.error('FAIL: ' + msg);
    failures++;
  }
}

/** The bundle's WoC object; argv[2] is the bundle (default build/web/woc.js). */
function loadWoC() {
  const bundle = path.resolve(process.argv[2] || 'build/web/woc.js');
  return require(bundle).WoC;
}

/** Advance `world` by `seconds` in steps of `step`, returning every event it emitted. */
function run(world, seconds, step) {
  const events = [];
  for (let t = 0; t < seconds; t += step) {
    world.advanceTime(step);
    events.push(...world.drainEvents());
  }
  return events;
}

/** A canvas context that counts calls: enough for a panel to draw headless. */
function stubContext() {
  const calls = { n: 0 };
  return new Proxy({}, {
    get(target, key) {
      if (key === 'calls') return calls;
      if (key === 'getTransform') return () => ({ a: 1, b: 0, c: 0, d: 1, e: 0, f: 0 });
      if (key in target) return target[key];
      return () => { calls.n++; };
    },
    set(target, key, value) { target[key] = value; return true; },
  });
}

/** Exit non-zero if any check failed. */
function finish(name) {
  if (failures) {
    console.error(`${name}: ${failures} check(s) failed`);
    process.exit(1);
  }
  console.log(`${name} passed.`);
}

module.exports = { check, loadWoC, run, stubContext, finish };
