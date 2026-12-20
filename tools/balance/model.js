/* All times in seconds. Deterministic in Node and in a standalone browser.
   The presets are explicit hypotheses, not a fit to observed human sessions. */
const Pace = (() => {
  const names = {active:'主动委托',normal:'地层考察',kitchen:'私房菜',relic:'遗物工坊',
    guard:'防护优先',light2:'轻装',cargo1:'均衡配装',dash:'延后采购',bare2:'极限减装',
    slow:'全套装备 · 不领奖',alt105:'试验地图 105',random2:'试验地图 114',random3:'试验地图 101',random4:'试验地图 196',random5:'试验地图 132',local:'地方故事与终章'};
  const presets = [
    {label:'熟悉路线',route:'dash',speed:3,pace:1.25,search:8,menus:12,risk:3,quit:3,miss:3,extra:0,chef:false,watch:false},
    {label:'初次探索',route:'normal',speed:1,pace:2.2,search:54,menus:42,risk:13,quit:10,miss:18,extra:4,chef:false,watch:true},
    {label:'频繁折返',route:'relic',speed:1,pace:3.1,search:100,menus:72,risk:25,quit:20,miss:40,extra:9,chef:false,watch:true},
    {label:'深入一颗星',route:'local',speed:2,pace:2.2,search:65,menus:38,risk:12,quit:10,miss:14,extra:8,chef:true,watch:false}
  ];
  const labels = ['下潜与战斗','找路与观察','备菜与整备','晚市服务','失败与取包','额外补给','主动支线','转场与演出'];
  function rng(seed){
    let s=seed>>>0;
    return ()=>{s=(Math.imul(1664525,s)+1013904223)>>>0;return s/4294967296};
  }
  const quantile=(sorted,q)=>sorted[Math.round((sorted.length-1)*q)] || 0;
  const sum=values=>values.reduce((a,b)=>a+b,0);
  function makeLocal(data,m) {
    // Cost of a separate sortie for each field action. A dish/visit uses the
    // preceding evening. Extra dives to grow equipment are not charged here.
    const events={rescue:12,tune:23,fossil:36,pollinate:51,forge:68,jet:86,cargo:107,lens:118};
    const depthOf=(k,id)=>({event:events[id],bed:[48,72,115][id],elite:id,
      rig:{wing:86,wedge:60,drum:82}[id],flare:105,air:112,ballast:90,pair:88,wild:45,
      law:[24,48,62,80,100,34][id],hunt:{ram:36,bell:76,moth:106}[id],
      ruin:42,guard:Math.min(166,m.height-24)})[k];
    const source=data.referenceRows||data.routes.active.rows;
    const rows=[];
    for(const chapter of m.chapters) for(const [k,id,stop] of chapter.tasks){
      if(k==='dish'||k==='visit')continue;
      const depth=depthOf(k,id);
      if(!depth)throw Error('Unknown action '+k+' '+id);
      const nearest=source.reduce((a,b)=>Math.abs(a.depth-depth)<Math.abs(b.depth-depth)?a:b);
      const dive=k==='guard'?source.find(x=>x.goal===144).dive:
        nearest.dive*depth/nearest.depth+(k==='hunt'?6:k==='ruin'?8:0);
      rows.push({depth,goal:k==='guard'?144:depth,dive,shift:nearest.shift,guests:nearest.guests,
        earned:nearest.earned,cash:nearest.cash,yeast:nearest.yeast,port:stop});
    }
    // A seed-51 input test supplies timing only. Do not infer geometry,
    // mission rewards or starting equipment for all planets from it.
    for(const site of data.localSites||[]) {
      const proxy=source.reduce((a,b)=>Math.abs(a.depth-site.depth)<Math.abs(b.depth-site.depth)?a:b);
      rows.push({...proxy,depth:site.depth,goal:201+site.index,dive:site.approach+site.active});
    }
    if(data.ecology){
      // Variant assignment comes from the game. Time only the selected
      // behaviour once. Each timing is a proxy from an input replay.
      const forms=data.ecology.planets.find(x=>x.seed===m.seed).forms;
      for(const [index,form] of forms.entries()){
        const site=data.ecology.trials[index][form];
        const proxy=source.reduce((a,b)=>Math.abs(a.depth-site.depth)<Math.abs(b.depth-site.depth)?a:b);
        rows.push({...proxy,depth:site.depth,goal:211+index,dive:site.approach+site.active});
      }
    }
    if(data.harbor){
      // Use a completionist who visits both workshops. Only one trip
      // to the lower wing, including one kitchen service and one recall.
      const h=data.harbor, planet=h.planets.find(s=>s.seed===m.seed);
      const depths=[112,125,planet.city,planet.king];
      const legs=planet.forms.map((v,i)=>({...h.trials[i][v],depth:depths[i]}));
      for(let i=0;i<3;i++){
        const reef=i<2?[legs[i]]:legs.slice(2), depth=reef.at(-1).depth;
        const proxy=source.reduce((a,b)=>Math.abs(a.depth-depth)<Math.abs(b.depth-depth)?a:b);
        rows.push({...proxy,reef,depth,goal:221+i,dive:sum(reef.map(r=>r.approach+r.active))});
      }
    }
    if(data.localTrain){
      const trip=data.localTrain;
      const proxy=source.reduce((a,b)=>Math.abs(a.depth-trip.depth)<Math.abs(b.depth-trip.depth)?a:b);
      rows.push({...proxy,...trip});
    }
    return rows;
  }

  const limits=[20,40,65,90,110,130,160,Infinity];
  const band=depth=>limits.findIndex(end=>depth<end);
  // A failed mission keeps completed transfers, but the next dive still
  // has to traverse the real shaft. A transfer only counts once per run.
  function restart(row,returnTimes,elapsed,mode){
    if(!returnTimes||!row.legs||mode==='reset')return 0;
    let prefix=0,credit=0;
    for(const sample of returnTimes){
      const leg=row.legs[sample.stage-1];
      prefix+=leg.approach+leg.active;
      if(elapsed<prefix)break;
      credit=Math.max(0,prefix-(mode==='ordinary'?sample.base:sample.express));
    }
    return credit;
  }

  function risks(row,p,skill){
    // Both paths keep depth pressure. Only the detour avoids predator combat.
    const bypass=row.goal===209 && row.picks?.[2]===2;
    const combat=[26,58,92,144,205,209,214,223].includes(row.goal)&&(!bypass||p.keepCombat);
    const risk=Math.min(1.45,.44+row.depth/165+(combat ? .18 : 0));
    const pd=Math.min(.66,p.risk/100*risk*skill);
    const pr=Math.min(.85-pd,p.quit/100*risk*skill);
    return {pd,pr};
  }

  // Independent check on Monte Carlo noise, excluding cash stops.
  // Integrate over the SAME player's pace across all goals. A fresh
  // skill draw per goal would underestimate correlated failures.
  function retryLimit(rows,p,n=2048){
    let value=0;
    for(let i=0;i<n;i++){
      const z=(i+.5)*2/n-1;
      let alive=1;
      for(const row of rows){
        const {pd,pr}=risks(row,p,1+.24*z);
        alive*=1-(pd+pr)**6;
      }
      value+=(1-alive)*(1-Math.abs(z))*2/n;
    }
    return value;
  }

  function run(data,p,n=5000,seed=73017,detail=false,trackGoals=false) {
    const local=p.route==='local';
    const maps=local?data.maps.map(m=>makeLocal(data,m)):null;
    const fixed=local?null:data.routes[p.route].rows;
    const random=rng(seed),pick=a=>a[Math.floor(random()*a.length)];
    const tri=()=>random()+random()-1;
    const clock=data.shifts;
    const anchor=data.referenceRows||data.routes.active.rows;
    const supplies=anchor.filter(x=>x.goal===0);
    const treks=data.treks.filter(x=>x.seed==='51');
    const stage=r=>r.guests<8?0:r.guests<10?1:(p.chef?3:2);
    const speeds=[1,2,3];
    if (!speeds.includes(p.speed)||p.speed===0) throw Error('Unsupported dinner speed');
    const ref=[0,1,2,3].map(t=>clock[Math.min(t,2)+'/1/熟练']);
    const outcomes=[0,1,2,3].map(t=>['熟练','常规','迟点','漏单'].map(level=>clock[t+'/'+p.speed+'/'+level]));
    const totals=[],parts=labels.map(()=>0);
    let deaths=0,retreats=0,reloads=0,censored=0,orders=0;
    const histogram=[];
    // Seconds on objective dives + their search, isolated from restocking,
    // dinner, travel fades, extra caches and retries. Means are additive.
    const field=limits.map(()=>0);
    const stopped={retries:limits.map(()=>0),cash:0};
    const stopsByGoal={};
    // A stress scenario is evaluated separately and never added to the
    // random sample. It is not an upper bound on an unrestricted game.
    let stress=null;
    for(let sample=-1;sample<n;sample++){
      const harsh=sample===-1;
      const rows=local?(harsh?maps.reduce((a,b)=>sum(a.map(x=>x.dive))>sum(b.map(x=>x.dive))?a:b):pick(maps)):fixed;
      const target=detail?limits.map(()=>0):null;
      const T=[0,0,0,0,0,0,0,p.watch?23.2:1.6]; // Two cutscenes + four transitions, or skip.
      // Persistent difference between pilots plus per-stop uncertainty.
      const skill=harsh?1.2:1+.24*tri();
      const pace=Math.max(1,p.pace*skill);
      const menu=()=>p.menus*skill*(harsh?1.4:1+.40*tri());
      const way=()=>p.search*skill*(harsh?1.5:1+.50*tri());
      let d=0,r=0,f=0,lost=0,need=0,yeast=0,hired=false;
      let broke=false;
      let creditCarry=0;
      const replenish=(reserve)=>{
        const gap=Math.max(0,need-reserve);
        // One small supply trip and one opening soup menu per deficit.
        // Count the same fixture for both time and the cash contribution.
        const baseline=outcomes[0][1];
        const count=Math.ceil(gap/Math.max(1,baseline[2]));
        if(count>6){if(detail&&!harsh)stopped.cash++;return false;}
        f+=count;
        need-=count*baseline[2];
        yeast+=count*baseline[3];
        for(let k=0;k<count;k++)T[5]+=(harsh?5.5:pick(supplies).dive)*pace+way()*.45+menu()+baseline[0]+2.5;
        return true;
      };
      for(const row of rows) {
        const depth=row.depth;
        const audit=trackGoals&&!harsh&&band(depth)===6?
          (stopsByGoal[row.goal]??={visits:0,failed:0,firstLoss:0}):null;
        if(audit)audit.visits++;

        const familiar=row.goal===0 ? .46 : 1;
        const targetSpeed=pace*(harsh?1.15:1+.15*tri());
        // A live endurance bout already includes movement, dodges and
        // misses. Substitute it once, without multiplying it by search
        // pace, clone trips or a second attempt at a persistent guardian.
        const samples=data.combatTrial;
        let replaced=0,bout=0;
        if(samples&&row.goal===144) {
          replaced=Math.min(row.dive,samples.previousGate);
          bout=local?samples.planetGate:samples.storyGate;
        } else if(samples&&row.goal===223&&row.reef) {
          replaced=row.reef.at(-1).active;
          bout=samples.reef;
        }
        const travel=(row.dive-replaced)*Math.max(1,targetSpeed);
        T[0]+=travel+bout;
        const search=way()*familiar*(.72+depth/170);
        T[1]+=search;
        if(detail&&row.goal!==0){
          if(bout)target[band(depth)]+=bout;
          const parts=row.legs||row.reef;
          if(parts){
            // Only one journey, one menu and one evening. Split objective
            // time by leg, without adding two fictitious search stops.
            const fieldSum=sum(parts.map(s=>s.active+s.approach));
            for(const leg of parts)target[band(leg.depth)]+=(travel+search)*(leg.active+leg.approach)/fieldSum;
          }else target[band(depth)]+=travel+search;
        }
        T[2]+=menu();
        T[7]+=2.5; // Recall .65, report .25, four fades .4 each.
        // Failure consumes part of a trip. A clone may have to return for
        // the pack. Retrying the known route is faster. Persisting physical
        // changes are approximated by 65% of travel and 25% of search.
        const t=stage(row);
        const ordinary=outcomes[t][1];
        let attempts=0,saved=0;
        const {pd,pr}=risks(row,p,skill);
        for(;;) {
          const u=random();
          const death=harsh?(depth>=58 && attempts===0):u<pd;
          const retreat=harsh?(depth>=58 && attempts===1):(!death && u<pd+pr);
          if(!death&&!retreat)break;
          if(audit&&attempts===0)audit.firstLoss++;
          if(attempts++===5){
            if(audit)audit.failed++;
            if(detail&&!harsh)stopped.retries[band(depth)]++;
            broke=true;break;
          }
          if(death)d++;else r++;
          const fraction=harsh ? .93 : .35+.58*random();
          let loss=fraction*travel;
          if(row.legs&&!local){
            // Conditional on failure, keep the original loss draw. A
            // subsequent attempt starts with less unresolved work.
            const spent=fraction*(row.dive-saved);
            const next=restart(row,data.reentry,spent+saved,p.recovery);
            loss=(spent+saved-next)*travel/row.dive;
            saved=next;
          }
          T[4]+=loss+way()*.5+menu()*.75+ordinary[0]+2.5;
          if(death&&(harsh||random()<.72)) {
            T[4]+=travel*.65+way()*.25+menu()*.5+ordinary[0]+2.5;
          }
          if(death)need+=18;
        }
        if(broke)break;
        const mistake=harsh || random()<Math.min(.95,p.miss/100*skill);
        const j=mistake?(harsh||random()<.5?2:3):(p.pace<1.6?0:1);
        const outcome=outcomes[t][j];
        // Scale only the observed service time by the same-stage measured
        // ratio. Remaining ingredients are not written off as an expense.
        T[3]+=row.shift*outcome[0]/ref[t][0];
        lost+=outcome[4];
        if(!local) {
          // Charge the cash low point BEFORE service. Leftovers are
          // usable on the next shopping list, never cash in the same shift.
          need-=creditCarry;
          if(!replenish(Math.max(0,row.cash-row.earned))){broke=true;break;}
          const missing=Math.max(0,1-outcome[1]/ref[t][1]);
          const lostRevenue=row.earned*missing;
          need+=lostRevenue;
          creditCarry=Math.min(lostRevenue,outcome[5]*row.earned/ref[t][1]*.5);
          yeast+=Math.max(0,row.yeast+outcome[3]-ref[t][3]);
        }
      }
      if(!local&&!broke){
        const info=data.routes[p.route].info;
        const end=info.bank ?? (35+info.sales+info.awards-info.paid);
        if(!replenish(end))broke=true;
      }
      if(broke){if(!harsh)censored++; continue;}
      // Brewing two units per yeast. Require at least two for the
      // initial ship, using the field policy rather than purchased fuel.
      if(!local&&yeast<2){
        const more=Math.ceil((2-yeast)/Math.max(1,outcomes[0][1][3]));
        f+=more;
        for(let j=0;j<more;j++)T[5]+=pick(supplies).dive*pace+way()*.45+menu()+outcomes[0][1][0]+2.5;
      }
      const optional=Math.min(p.extra,treks.length);
      // No repeated treasury. Each optional location is sampled once.
      const pool=treks.slice();
      if(harsh)pool.sort((a,b)=>b.dive-a.dive);
      for(let i=0;i<optional;i++){
        const at=harsh?0:Math.floor(random()*pool.length);
        const trek=pool.splice(at,1)[0];
        T[6]+=trek.dive*pace+way()*(1+trek.span/24)+menu()+outcomes[trek.depth>70?(p.chef?3:2):1][1][0]+2.5;
      }
      if(harsh){stress=sum(T);continue;}
      deaths+=d;retreats+=r;reloads+=f;orders+=lost;
      for(let j=0;j<T.length;j++)parts[j]+=T[j];
      totals.push(sum(T));
      if(detail)for(let i=0;i<limits.length;i++)field[i]+=target[i];
    }
    totals.sort((a,b)=>a-b);
    const count=totals.length;
    const q=x=>quantile(totals,x);
    const maximum=Math.max(60,Math.ceil(q(.995)/60)*60);
    for(let i=0;i<36;i++)histogram.push(0);
    for(const t of totals)histogram[Math.min(35,Math.floor(t*36/maximum))]++;
    const avg=x=>x/Math.max(1,count);
    return {...(trackGoals?{stopsByGoal}:{}),...(detail?{field:field.map(avg),stopped}:{}),n,seed,count,censored,stress,mean:avg(sum(totals)),p05:q(.05),p10:q(.10),p50:q(.5),p90:q(.90),p95:q(.95),p99:q(.99),
      shortest:q(0),longest:q(1),hours10:avg(totals.filter(x=>x>=36000).length),hours10Lower:totals.filter(x=>x>=36000).length/n,
      deaths:avg(deaths),retreats:avg(retreats),extraDays:avg(reloads),lost:avg(orders),parts:parts.map(avg),histogram,maximum};
  }
  return {run,names,presets,labels,makeLocal,band,restart,retryLimit};
})();
if(typeof module!=='undefined')module.exports=Pace;
