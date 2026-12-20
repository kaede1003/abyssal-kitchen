// Input and output are plain JSON. The browser can re-run the same presets.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const P = require("./model");
const {before, after, routes, bands, from, to} = JSON.parse(fs.readFileSync(0,"utf8"));
const names = {...P.names,frontload:"地层考察 · 先全购"};
const tables = {
  "路线账本":[["版本","策略","下井","目标","普通补给","连续补给最长","井下秒","晚市秒","新地点","新地点赶路秒","新地点操作秒","开销","售出金额","委托奖金"]],
  "深度对照":[["深度 m","目标预算分","井下目标预算分","原目标潜","现目标潜","原普通补给","现普通补给","原目标实测秒","现目标实测秒","原初探目标均值分","现初探目标均值分","井下预算差额分","新地点","首见机制","养成节点","挂件"]],
  "模拟分位数":[["版本","假设","P05 分","P50 分","P95 分","压力情境分","完成","截断","模拟数","完成者平均目标井下分","补给增量天","死亡次数","撤退次数"]],
  "截断原因":[["版本","情境","截断总数","补给超限",...bands.map(r=>r[0]+" m 连续失败")]],
  "逐日对照":[["版本","路线","日","区","实到深度","目标编号","井下秒","晚市秒","HP","当晚收入","结余","新地点","选择","赶路秒","操作秒"]]
};
assert.deepEqual(after.shifts,before.shifts);
assert.deepEqual(after.maps,before.maps);
assert.deepEqual(after.treks,before.treks);
assert.deepEqual(after.referenceRows,before.referenceRows||before.routes.active.rows);
assert.equal(new Set(after.maps.map(m=>m.width+"x"+m.height)).size,35);
assert.equal(after.localSites.length,8);
const round=x=>Math.round(x*1000)/1000;
const sum=(arr,field)=>arr.reduce((v,r)=>v+(r[field]||0),0);
const scenarios=[...P.presets,{...P.presets[1],label:"初探 · 主动委托",route:"active"},
  {...P.presets[1],label:"初探 · 私房菜",route:"kitchen"},
  {...P.presets[1],label:"初探 · 遗物工坊",route:"relic"}];
const pair={};
for (const [version,data] of [[from,before],[to,after]]) {
  const cases={},trips={};
  const depth=bands.map(()=>({supply:0,targets:0,seconds:0}));
  for(const id of [...routes,"dash","slow","frontload"]){
    if(!(id in data.routes))continue;
    const {rows,info}=data.routes[id];
    let streak=0,max=0;
    assert.equal(rows.length,info.days);
    const sites=rows.filter(r=>r.site);
    for(const [i,r] of rows.entries()){
      assert.ok(r.depth>0&&r.dive>0&&r.shift>0);
      streak=r.goal===0?streak+1:0;
      max=Math.max(max,streak);
      if(routes.includes(id)){
        const b=depth[P.band(r.depth)];
        if(r.goal===0)b.supply++;
        else {
          b.targets++;
          if(r.legs){
            const seconds=sum(r.legs,"active")+sum(r.legs,"approach");
            for(const leg of r.legs)depth[P.band(leg.depth)].seconds+=r.dive*(leg.approach+leg.active)/seconds;
          }else b.seconds+=r.dive;
        }
      }
      tables["逐日对照"].push([version,names[id],i+1,r.port,r.depth,r.goal,r.dive,r.shift,r.hp,
        r.earned,r.cash,r.site||"",r.choice??"",r.approach||"",r.active||""]);
    }
    const c={days:rows.length,supply:info.supply,goals:rows.length-info.supply,max,dive:info.dive,service:info.service,
      sites:sites.length,approach:round(sum(sites,"approach")),active:round(sum(sites,"active"))};
    trips[id]=c;
    tables["路线账本"].push([version,names[id],c.days,c.goals,c.supply,max,round(c.dive),round(c.service),
      c.sites,c.approach,c.active,info.paid,info.sales,info.awards]);
  }
  for (const p of scenarios) {
    const a=P.run(data,p,10000,73017,true);
    assert.equal(a.count+a.censored,a.n);
    assert.ok(a.count>0&&a.p05<=a.p50&&a.p50<=a.p95);
    assert.ok(Math.abs(a.parts.reduce((x,y)=>x+y)-a.mean)<1e-6);
    assert.ok(a.field.reduce((x,y)=>x+y)<=a.parts[0]+a.parts[1]+1e-6);
    cases[p.label]=a;
    assert.equal(a.censored,a.stopped.cash+a.stopped.retries.reduce((s,x)=>s+x));
    tables["截断原因"].push([version,p.label,a.censored,a.stopped.cash,...a.stopped.retries]);
    tables["模拟分位数"].push([version,p.label,...[a.p05,a.p50,a.p95].map(x=>round(x/60)),a.stress===null?"截断":round(a.stress/60),
      a.count,a.censored,a.n,round(a.field.reduce((x,y)=>x+y)/60),round(a.extraDays),round(a.deaths),round(a.retreats)]);
  }
  pair[version]={cases,depth,trips};
}
// Allocate 60% of the ten-hour product floor to non-supply field objectives.
// No target value enters the simulator. The other 40% includes all other activities.
for (let i=0;i<bands.length;i++){
  const [title,goal,place,level,act,gear]=bands[i],a=pair[from].depth[i],b=pair[to].depth[i];
  const [v,w]=[from,to].map(ver=>pair[ver].cases["初次探索"].field[i]/60);
  tables["深度对照"].push([title,goal,round(goal*.6),a.targets,b.targets,a.supply,b.supply,round(a.seconds),round(b.seconds),
    round(v),round(w),round(goal*.6-w),place,act,level,gear]);
}
const localControl=P.run({...after,localSites:before.localSites||[],localTrain:before.localTrain},P.presets[3],10000,73017,true);
assert.deepEqual(localControl,pair[from].cases["深入一颗星"]);
if(after.localTrain){
  tables["专列分段"]=[["策略","阶段","米","到场秒","现场秒","剩余耐久","剩余氧气秒","分支"]];
  tables["返程成本"]=[["情境","连续失败或补给超限","从头再来均值秒","保留交接均值秒","加快绞盘均值秒","平均节省秒"]];
  for(const id of routes.concat("local")){
    const row=id==="local"?after.localTrain:after.routes[id].rows.find(r=>r.legs);
    if(!row)continue;
    const titles=["潮汐信标","失重船坞","裂隙截击"];
    const choices=[["重舱","幼鲸"],["西泊","东泊"],["断尾驱离","击穿心脏"]];
    row.legs.forEach((leg,i)=>tables["专列分段"].push([names[id],titles[i],leg.depth,leg.approach,leg.active,leg.hp,leg.air,choices[i][row.picks[i]]]));
    if(id==="local")continue;
    assert.equal(P.restart(row,after.reentry,0),0);
    const last=after.reentry.at(-1);
    assert.ok(P.restart(row,after.reentry,row.dive)>=P.restart(row,after.reentry,row.dive,"ordinary"));
    assert.equal(last.stage,2);
  }
  for(const p of scenarios.filter(p=>["normal","active","relic"].includes(p.route))){
    const outcomes=["reset","ordinary","express"].map(recovery=>P.run(after,{...p,recovery},10000));
    const [x,y,z]=outcomes;
    assert.equal(x.censored,z.censored);
    assert.ok(x.mean>=y.mean&&y.mean>=z.mean);
    tables["返程成本"].push([p.label,z.censored,...outcomes.map(o=>round(o.mean)),round(x.mean-z.mean)]);
  }
}
// Remove death and retreat costs without changing route or stocking policy.
const noFailure={...P.presets[1],risk:0,quit:0};
const clean=[before,after].map(data=>P.run(data,noFailure,10000,73017,true));
assert.ok(clean.every(c=>c.deaths===0&&c.retreats===0));
console.log(JSON.stringify({pair,scenarios,tables,clean}));
