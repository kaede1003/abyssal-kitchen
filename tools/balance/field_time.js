const scenario=el("case");
for(const c of rep.scenarios)scenario.add(new Option(c.label));
scenario.selectedIndex=1;
function update(){
 const base=rep.scenarios[scenario.selectedIndex];
 const runs=[comp.before,comp.after].map(d=>el('safe').checked?Pace.run(d,{...base,risk:0,quit:0},10000,73017,true):rep.pair[d.version].cases[base.label]);
 el('headline').textContent='中位时间　'+runs.map(r=>fmt(r.p50/60)+' 分').join('　→　');
 grid('clock',['版本','P05 分','中位分','P95 分','未完成','目标井下均值分'],runs.map((r,i)=>[i?comp.to:comp.from,fmt(r.p05/60),fmt(r.p50/60),fmt(r.p95/60),r.censored,fmt(r.field.reduce((a,b)=>a+b)/60)]));
 el('diff').textContent='每版 10,000 次模拟。熟悉路线可绕过可选内容。初探策略排除阵亡、撤退后的中位数为 '+rep.clean.map(r=>fmt(r.p50/60)+' 分').join(' → ')+'。';
 grid('bands',['深度 m',comp.from,comp.to,'变化分'],comp.bands.map((b,i)=>[b[0],...runs.map(r=>fmt(r.field[i]/60)),fmt((runs[1].field[i]-runs[0].field[i])/60)]));
}
scenario.onchange=el("safe").onchange=update;update();
