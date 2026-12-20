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
          const pieces=r.legs||r.reef;
          if(pieces){
            const seconds=sum(pieces,"active")+sum(pieces,"approach");
            for(const leg of pieces)depth[P.band(leg.depth)].seconds+=r.dive*(leg.approach+leg.active)/seconds;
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
const localControl=P.run({...after,harbor:before.harbor,ecology:before.ecology,localSites:before.localSites||[],localTrain:before.localTrain},P.presets[3],10000,73017,true);
assert.deepEqual(localControl,pair[from].cases["深入一颗星"]);
if(after.localTrain){
  tables["专列分段"]=[["策略","阶段","米","到场秒","现场秒","剩余耐久","剩余氧气秒","分支"]];
  tables["返程成本"]=[["情境","连续失败或补给超限","从头再来均值秒","保留交接均值秒","加快绞盘均值秒","平均节省秒"]];
  for(const id of routes.concat("local")){
    const row=id==="local"?after.localTrain:after.routes[id].rows.find(r=>r.legs);
    if(!row)continue;
    const titles=["潮汐信标","失重船坞",row.picks[2]===2?"回声栈道":"裂隙截击"];
    const choices=[["重舱","幼鲸"],["西泊","东泊"],["断尾驱离","击穿心脏","引航避战"]];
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
if(after.version==="M12"){
  const h=after.harbor;
  const segments=[["路线","日","目标","深度","选择","到达秒","现场秒","余耐久","余氧秒"]];
  const receipts=[["路线","选择","付费日","蓝晶","模组","下潜次数","到达秒","现场秒","晚市秒"]];
  for(const id of routes){
    const route=after.routes[id], rows=route.rows.filter(r=>r.reef);
    for(const [i,row] of route.rows.entries()){
      for(const x of row.reef||[]){
        segments.push([names[id],i+1,x.site,x.depth,h.choices[x.index][x.choice],x.approach,x.active,x.hp,x.air]);
      }
    }
    const k=route.reefKit, gun=h.fixed.find(r=>r.core===k.pair[0]&&r.circuit===k.pair[1]).method;
    receipts.push([names[id],gun,k.day,k.cost.crystal||0,k.cost.chip||0,rows.length,round(sum(rows,"approach")),round(sum(rows,"active")),round(sum(rows,"shift"))]);
  }
  tables["沉城分段"]=segments;
  tables["潮铳与路线"]=receipts;
  tables["潮铳移动靶"]=[["三级脉冲枪","击杀数","耗时秒","射击次数","命中次数","受伤"],...h.mobile.map(x=>[x.method,x.kills,round(x.frames/60),x.shots,x.landed,x.hp_taken])];
  tables["潮铳固定靶"]=[["枪级","阵形","四发主伤","四发附伤","命中数"],...h.fixed.map(x=>[x.level,x.method,x.primary,x.extra,x.contacts])];
  tables["鲸骨湾规则"]=[["星球编号","区深","沉城","巨螯",...h.names],...h.planets.map(p=>[p.seed,p.bed,p.city,p.king,...p.forms.map((v,i)=>h.forms[i][v])])];
  const levels=tables["深度对照"];
  levels[0][12]="原有航记";
  levels[0].push("新增地点");
  for(let i=1;i<levels.length;i++)levels[i].push(i===6?h.names.slice(0,2).join("、"):i===7?h.names.slice(2).join("、"):"");
}
if(after.version==="M11"){
  const e=after.ecology;
  const coverage=tables["深度对照"];
  coverage[0].splice(12,1,"原有航记");
  coverage[0].push("新增栖地","新的探索取舍");
  const choices=["嫁接育菇 · 孢灯或花茶","汇流护鱼 · 浪鳍或快切","鲸骨锁珠 · 鲸笛或镇席","诱枭破冠 · 猎羽或封火"];
  for(let i=0;i<bands.length;i++){
    const k=e.trials.findIndex(a=>P.band(a[0].depth)===i);
    coverage[i+1].push(k<0?"":e.names[k],k<0?"":choices[k]);
  }
  const history=[["路线","游戏日","目标","分支","到达秒","操作秒","返航耐久","上菜收入"]];
  const shop=[["路线","游戏日","升级","等级","剩余星币"]];
  for (const id of [...routes,"dash","slow"]){
    const route=after.routes[id];
    for(const [day,row] of route.rows.entries()){
      if(row.goal>=211)history.push([names[id],day+1,row.site,row.choice?"采鲜":"留种",row.approach,row.active,row.hp,row.taste||0]);
    }
    for(const g of route.gear)shop.push([names[id],g.day,g.id==="mask"?"防毒面具":"喷气背包",g.rank,g.balance]);
  }
  tables["喷气购买对照"]=[["首次装配日","总潜数","普通补给","井下秒","实际营业秒","至字幕秒","总开销","余额"],
    ...after.jetTiming.map(t=>[t.day,t.days,t.supply,round(t.dive),round(t.service),round(t.total),t.paid,t.bank])];
  tables["生态收获"]=history;
  tables["探索装备"]=shop;
  tables["星球生态"]=[["种子",...e.names],...e.planets.map(p=>[p.seed,...p.forms.map((n,i)=>e.forms[i][n])])];
  tables["防毒与喷气"]=[["等级","毒水5秒失血","喷气容量秒","连喷上升米","空到满含落地等待秒"],...e.jet.map(x=>[x.level,e.loss[x.level],x.tank,x.metres,x.refill])];
}
if(after.version==="M10"){
  const trials=after.trials;
  assert.equal(trials.duels.length,9);
  assert.equal(trials.gate.length,6);
  tables["岔口对照"]=[["同一晨档","末段到场秒","末段操作秒","末段剩余耐久","末段剩余氧气秒"]];
  for(const r of trials.pairs)tables["岔口对照"].push([r.mode,r.approach,r.active,r.hp,r.air]);
  tables["重试概率复核"]=[["预设","M9 连续失败超限 %","M10 原风险 %","M10 分路线 %","差异百分点","不含现金不足"]];
  for(const p of scenarios.filter(p=>p.route!=="local")){
    const old=P.retryLimit(before.routes[p.route].rows,p);
    const same=P.retryLimit(after.routes[p.route].rows,{...p,keepCombat:true});
    const now=P.retryLimit(after.routes[p.route].rows,p);
    const fine=P.retryLimit(after.routes[p.route].rows,p,4096);
    assert.ok(Math.abs(now-fine)<1e-6&&now>=0&&now<=same&&same<=1);
    tables["重试概率复核"].push([p.label,...[old,same,now,now-old].map(x=>round(x*100)),"固定路线积分"]);
  }
  assert.equal(P.retryLimit(after.routes.normal.rows,{risk:0,quit:0}),0);
  const hazards={207:"余烬列车",209:"专列末站",144:"古门"};
  tables["深层重试"]=[["版本","情境","地点","到达样本","首次失败或撤退","该处截断","抵达后截断率 %"]];
  tables["风险敏感性"]=[["情境","M9截断","M10相同风险截断","M10按路线分类截断","相同风险中位分","按路线分类中位分"]];
  for(const p of scenarios.filter(p=>["normal","active","relic","local"].includes(p.route))){
    for(const [label,data] of [[from,before],[to,after]]){
      const audit=P.run(data,p,10000,73017,true,true);
      assert.equal(audit.p50,pair[label].cases[p.label].p50);
      const stops=Object.entries(audit.stopsByGoal);
      assert.equal(stops.reduce((n,[,a])=>n+a.failed,0),audit.stopped.retries[6]);
      for(const [goal,a] of stops){
        tables["深层重试"].push([label,p.label,hazards[goal]||goal,a.visits,a.firstLoss,a.failed,round(a.failed*100/a.visits)]);
      }
    }
    // Preserve the old risk as a counterfactual. No success rate from a
    // perfect input replay is silently applied to the population model.
    const held=P.run(after,{...p,keepCombat:true},10000);
    const b=pair[to].cases[p.label];
    tables["风险敏感性"].push([p.label,pair[from].cases[p.label].censored,held.censored,b.censored,round(held.p50/60),round(b.p50/60)]);
  }
  tables["换轨恢复"]=[["线路","抵达换轨秒","同晨重跑秒","同晨续程秒","节省秒","原剩余耐久","续程剩余耐久"]];
  for(const x of after.switchTrials){
    assert.equal(x.seed,42);
    assert.ok(x.resume.total>0&&x.resume.total<x.retry.total);
    assert.equal(x.resume.approach,x.retry.approach);
    tables["换轨恢复"].push([["铸坊","古库"][x.choice],x.first.total,x.retry.total,x.resume.total,round(x.retry.total-x.resume.total),x.retry.end_hp,x.resume.end_hp]);
  }
}
// Remove death and retreat costs without changing route or stocking policy.
const noFailure={...P.presets[1],risk:0,quit:0};
const clean=[before,after].map(data=>P.run(data,noFailure,10000,73017,true));
assert.ok(clean.every(c=>c.deaths===0&&c.retreats===0));
console.log(JSON.stringify({pair,scenarios,tables,clean}));
