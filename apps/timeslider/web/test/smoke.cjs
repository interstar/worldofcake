// TimeSliders in the web bundle: one output per lane.
//   node apps/timeslider/web/test/smoke.cjs build/web/woc.js
'use strict';
const { check, loadWoC, run, finish } = require('../../../../core/web/test/support.cjs');
const WoC = loadWoC();
check(typeof WoC.TimeSlider === 'function', 'bundle exposes WoC.TimeSlider');

const ts = new WoC.TimeSlider();
run(ts, 5, 1 / 60);
const snap = ts.snapshot();
check(snap.sliders.length > 0 && ts.outputs().length === snap.sliders.length, 'TimeSliders: one output per lane');
check(ts.createView().components.length >= 24, 'TimeSliders: panel has a widget per lane control');
console.log(`TimeSliders: ${snap.sliders.length} lanes, ids ${ts.outputIds()}, outputs ${ts.outputs().map((v) => v.toFixed(2))}`);

finish('TimeSliders web smoke test');
