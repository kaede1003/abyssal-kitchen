// Reuse every M12 route, timing sample and random draw. Replace only the
// time spent on a successful attempt. No extra minutes for failing a raid.
const assert = require('node:assert/strict');
const pace = require('./model');
const previous = require('../../docs/balance/m12.json');
const t = JSON.parse(require('node:fs').readFileSync(0, 'utf8'));
const next = {...previous,combatTrial:{
  previousGate:t.prior.elapsed, storyGate:t.worm.elapsed,
  planetGate:t.queen.time, reef:t.king.combat
}};
for (const world of previous.maps) {
  const legs=pace.makeLocal(previous,world);
  for (const id of [144,223]) assert.equal(legs.filter(r=>r.goal===id).length,1);
}
const result=[];
for(const c of pace.presets){
  const row={label:c.label};
  for (const [label,data] of [['m12',previous],['m13',next]]) {
    const run=pace.run(data,c,10000,73017,true);
    row[label]={p05:run.p05/60,p50:run.p50/60,p95:run.p95/60,stops:run.censored};
  }
  assert.equal(row.m12.stops,row.m13.stops);
  assert.ok(row.m13.p50>row.m12.p50);
  result.push(row);
}
assert.equal(result[1].m12.p50.toFixed(3),'152.984');
assert.equal(result[3].m12.p50.toFixed(3),'141.434');
console.log(JSON.stringify(result));
