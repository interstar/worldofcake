// K-Diagram in the web bundle: six control outputs that move.
//   node apps/kdiagram/web/test/smoke.cjs build/web/woc.js
'use strict';
const { check, loadWoC, run, finish } = require('../../../../core/web/test/support.cjs');
const WoC = loadWoC();
check(typeof WoC.KDiagram === 'function', 'bundle exposes WoC.KDiagram');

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

finish('K-Diagram web smoke test');
