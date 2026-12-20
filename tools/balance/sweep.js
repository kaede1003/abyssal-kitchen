const fs=require("node:fs"),assert=require("node:assert/strict");
const P=require('./model.js');
const d=JSON.parse(fs.readFileSync(process.argv[2],"utf8"));
const cases={};
function calc(p) {
  const r=P.run(d,p,10000);
  assert.equal(r.n,r.count+r.censored);
  assert.ok(r.shortest<=r.p05&&r.p05<=r.p50&&r.p50<=r.p95&&r.p95<=r.longest);
  assert.ok(Math.abs(r.parts.reduce((x,y)=>x+y,0)-r.mean)<1e-6);
  assert.equal(r.histogram.reduce((x,y)=>x+y,0),r.count);
  return r;
}
assert.equal(d.maps.length,35);
assert.equal(new Set(d.maps.map(m=>m.width+'x'+m.height)).size,35);
assert.equal(Object.keys(d.shifts).length,60);
for(const m of d.maps){
  assert.ok(m.finish);
  const rows=P.makeLocal(d,m);
  assert.ok(rows.length>8&&rows.every(row=>row.dive>0&&row.depth>0));
}
for(const p of P.presets)cases[p.label]=calc(p);
const novice=P.presets[1];
const sensitivity={};
for(const [name,delta] of Object.entries({'探路减半':{search:27},'整备减半':{menus:21},'三倍经营':{speed:3},'后期雇厨':{chef:true},'阵亡与撤退减半':{risk:6.5,quit:5},'主动领奖路线':{route:'active'},'不额外寻宝':{extra:0},'优先必需装备':{route:'dash'}})){
  const s=calc({...novice,...delta});
  sensitivity[name]={p50:s.p50,secondsSaved:cases[novice.label].p50-s.p50,stopped:s.censored};
}
const max=calc({...novice,risk:40,quit:35,extra:24,miss:70});
assert.ok(max.censored>cases[novice.label].censored);
const probe={...novice,route:'dash',risk:0,quit:0,extra:0};
const zero=calc(probe);
assert.equal(zero.deaths+zero.retreats+zero.censored,0);
assert.deepEqual(P.run(d,probe,10000),zero);
console.log(JSON.stringify({presets:P.presets,names:P.names,components:P.labels,cases,sensitivity}));
