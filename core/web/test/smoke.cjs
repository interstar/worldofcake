// Smoke test for the web bundle: load it headless in Node and check what every
// world must do, whichever apps the bundle holds (each app's own checks are in
// apps/<app>/web/test/smoke.cjs, run by core/web/build-web.sh).
//   node core/web/test/smoke.cjs build/web/woc.js
'use strict';
const { check, loadWoC, run, stubContext, finish } = require('./support.cjs');

const before = new Set(Object.keys(globalThis));
const WoC = loadWoC();
check(WoC && typeof WoC.Panel === 'function', 'bundle exposes WoC.Panel');
// $haxeUID is the Haxe runtime's object id counter, global on purpose so that
// several Haxe bundles on one page share it.
const added = Object.keys(globalThis).filter((k) => !before.has(k) && k !== '$haxeUID');
check(added.length === 0, `bundle exposes nothing outside WoC (${added})`);

// The worlds: every class in WoC that advances in time.
const worlds = Object.entries(WoC).filter(([, c]) => typeof c === 'function' && typeof c.prototype.advanceTime === 'function');
check(worlds.length > 0, 'bundle has at least one world');

for (const [name, World] of worlds) {
  const world = new World(7);
  for (const method of ['advanceTime', 'drainEvents', 'snapshot', 'outputs', 'outputIds', 'createView', 'exportStateJson', 'importStateJson']) {
    check(typeof world[method] === 'function', `${name}: has ${method}()`);
  }
  const events = run(world, 5, 1 / 60);
  check(events.every((e) => typeof e.type === 'number' && typeof e.time === 'number'), `${name}: events have a type and a time`);
  const outputs = world.outputs();
  check(outputs.length === world.outputIds().length && outputs.every((v) => v >= 0 && v <= 1),
    `${name}: one 0..1 output per output id`);
  const snap = world.snapshot();
  check(snap && Math.abs(snap.time - 5) < 0.1, `${name}: snapshot time follows model time (${snap && snap.time})`);
  check(Array.isArray(snap.displays), `${name}: snapshot has displays`);

  // The panel: built from the generated web composition, drawn against a stub canvas
  // (core/web/play.html exercises the real thing).
  const view = world.createView();
  check(view.components.length > 0, `${name}: panel has interactive widgets`);
  check(view.panelWidth > 0 && view.panelHeight > 0, `${name}: panel size`);
  const ctx = stubContext();
  for (let i = 0; i < 30; i++) {
    world.advanceTime(1 / 30);
    world.drainEvents();
    view.draw(ctx, world.snapshot());
  }
  check(ctx.calls.n > 100, `${name}: panel draws (${ctx.calls.n} canvas calls)`);
  console.log(`${name}: ${view.panelWidth}x${view.panelHeight} panel, ${view.components.length} widgets, ${outputs.length} outputs`);
}

finish('Web bundle smoke test');
