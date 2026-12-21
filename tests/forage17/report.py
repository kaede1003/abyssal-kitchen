"""Validate paired, mineral-blind foraging trials and render an offline audit.

Usage: python3 tests/forage17/report.py <benchmark-output-dir> <free.json> <publish-dir> [equal-time-dir]
Inputs are the raw reports, not source saves. No Godot or network is needed.
"""
from collections import Counter
from html import escape
import json
import csv
from pathlib import Path
from statistics import mean
import sys

SEEDS = (107, 923, 3793, 7617)
DAYS = {1: (16, "着陆坡"), 22: (82, "风铃涧"), 31: (146, "红杉港"), 51: (181, "落星口")}
ZONES = "荧苔浅层 斑斓沉积岩 赤砂荒漠 巨树雨林 喀斯特暗河 珊瑚潮窟 悬浮孢林 霜镜冻土 纯液深海 鸣晶矿洞 腐化之地 蚀骨毒沼 磁暴矿脊 古械断层 熔岩地狱 星核裂隙".split()
METALS = ("stone", "ore", "crystal", "chip", "relic")
STOP = {"line": "绳量", "surveyed": "完成横探", "blocked": "受阻", "depth": "到达目标",
        "deadline": "时限", "cargo": "载荷", "oxygen": "氧气", "injury": "受伤", "death": "阵亡"}


def load(directory):
    """A partial job, failed save validation or a dropped pair is an error."""
    records = [json.loads(p.read_text(encoding="utf8")) for p in sorted(directory.glob("*.json"))]
    pairs = {(r["day"], r["relief"], r["direct"]): r for r in records}
    if len(pairs) != len(records) or len(pairs) != len(DAYS) * len(SEEDS) * 2:
        raise ValueError("Expected exactly 16 paired trials")
    for day, (goal, _) in DAYS.items():
        for seed in SEEDS:
            a, b = (pairs[day, seed, side] for side in (True, False))
            for k in ("snapshot", "gear", "district", "x", "map", "cap", "shaft", "version"):
                if a[k] != b[k]:
                    raise ValueError(f"{day} {seed}: unmatched {k}")
            for r in (a, b):
                area = r["map"][0] * (r["map"][1] - 1)
                if not r["valid"] or r["goal"] != goal or r["vertical"] > r["drill"] or not r["route"]:
                    raise ValueError(f"{day} {seed}: invalid trial")
                if r["rates"] != [{"crystal":1},{"crystal":2,"chip":1},{"crystal":3,"chip":1}]:
                    raise ValueError("Unexpected core rates")
                if r["direct"] and (r["drill"] != r["vertical"] or r["cores"]):
                    raise ValueError(f"{day} {seed}: direct control deviated")
                if any(int(k) != h // 20 for k, h in r["cores"].items()):
                    raise ValueError("Core logged outside its band")
                for field in ("biome", "bands"):
                    sections = r[field].values()
                    if any(not 0 <= v <= n for v, n in sections) or sum(n for _, n in sections) != area:
                        raise ValueError(f"{day} {seed}: bad area in {field}")
                    if any(section[1] != a[field][key][1] for key, section in r[field].items()):
                        raise ValueError("Mismatched terrain denominator")
                if sum(v for v, _ in r["biome"].values()) != sum(v for v, _ in r["bands"].values()):
                    raise ValueError("Inconsistent coverage")
    return pairs


def summarize(rows):
    seen = sum(x for r in rows for x, _ in r["bands"].values())
    tiles = sum(y for r in rows for _, y in r["bands"].values())
    haul, stock, refined = Counter(), Counter(), Counter()
    for row in rows:
        haul.update(row["haul"])
        stock.update(row["stock"])
        if not row["dead"]:
            for band in row["cores"]:
                refined.update(row["rates"][min(2,int(band))])
    seconds = sum(r["seconds"] for r in rows)
    return dict(runs=len(rows), reached=sum(r["deep"] >= r["goal"] and not r["dead"] for r in rows),
                returned=sum(not r["dead"] for r in rows), mean_width=mean(r["width"] for r in rows),
                mean_depth=mean(r["deep"] for r in rows), seen=seen, tiles=tiles, coverage=seen/tiles,
                vertical=sum(r["vertical"] for r in rows)/sum(r["drill"] for r in rows),
                cores=sum(len(r["cores"]) for r in rows if not r["dead"]),
                samples=sum(len(r["samples"]) for r in rows), seconds=round(seconds, 2),
                cells_per_second=seen/seconds, haul=haul, stock=stock, refined=refined,
                meds=sum(r["consumed"]["med"] for r in rows))


def table(headers, rows):
    body = "".join("<tr>" + "".join(f"<td>{x}</td>" for x in row) + "</tr>" for row in rows)
    heads = "".join(f"<th>{x}</th>" for x in headers)
    return f"<div class=scroll><table><thead><tr>{heads}</tr></thead><tbody>{body}</tbody></table></div>"


def compare(one, other):
    return f'<span class="a">{one}</span> → <b>{other}</b>'


def layers(sets, field):
    rows = []
    ids = range(10) if field == "bands" else [1,2,3,4,5,6,7,12,8,9,10,11,13,14,15,16]
    for key in ids:
        pair = [[r[field][str(key)] for r in group if str(key) in r[field]] for group in sets]
        if not pair[0]:
            continue
        seen = [sum(v for v, _ in side) for side in pair]
        tiles = sum(n for _, n in pair[0])
        last=min(max(row["map"][1]-1 for row in sets[0]),key*20+19)
        name = ZONES[key-1] if field == "biome" else f"{max(1,key*20)}–{last} m"
        pct = [100*x/tiles for x in seen]
        rows.append([name, len(pair[0]), f"{tiles:,}", compare(*[f"{x:,}" for x in seen]),
                     compare(*[f"{x:.2f}%" for x in pct]), f"{pct[1]-pct[0]:+.2f}"])
    return table(["地层", "地图对", "总格数", "揭雾格", "覆盖率", "百分点"], rows)


def graph(pair):
    a, b = pair
    # Keep metres isotropic. Show a crop about the shaft, never stretch the
    # route to fill the drawing. Unknown terrain is deliberately not drawn.
    max_depth = max(a["deep"], b["deep"], 40) + 6
    radius = max(26, max(abs(x) for r in pair for _, x, _ in r["route"]) + 6)
    lines = []
    for depth in range(0, max_depth, 20):
        lines.append(f'<path d="M{-radius} {depth}h{radius*2}" stroke="#385367" stroke-width=".3"/>'
                     f'<text x="{-radius}" y="{depth-1}" font-size="3.5" fill="#95adbf">{depth}</text>')
    for r, color in zip(pair, ("#ffd194","#69e0cf")):
        pts = " ".join(f"{x},{y}" for _, x, y in r["route"])
        lines.append(f'<polyline fill="none" stroke="{color}" stroke-width="2" points="{pts}"/>')
        lines.append(f'<circle cx="{r["route"][-1][1]}" cy="{r["route"][-1][2]}" r="2" fill="{color}"/>')
    return (f'<svg role="img" aria-label="地形种子 {a["relief"]}，井口以下的行走轨迹" '
            f'viewBox="{-radius} -6 {2*radius} {max_depth+6}">{"".join(lines)}</svg>')


def cargo(d):
    return " · ".join(str(d.get(k, 0)) for k in METALS)


def free_map(trips, source):
    """Draw only player centres. No labels from the world or minimap."""
    width,height=source["map"]
    legend=[]
    elements=[]
    for depth in range(0,height,20):
        elements.append(f'<path d="M0 {depth}h{width}" stroke="#385367" stroke-width=".45"/>'
                        f'<text x="-12" y="{depth+1.5}" fill="#95adbf" font-size="4.5">{depth}</text>')
    for r, color in zip(trips, ("#69e0cf","#ffd194","#f998b2","#b3a5fd")):
        x0=width//2+source["x"]
        points=" ".join(f"{x0+x},{y}" for _,x,y in r["route"])
        elements.append(f'<polyline fill="none" points="{points}" stroke="{color}" stroke-width="1.5" opacity=".78"/>')
        legend.append(f'<b style="color:{color}">D{r["day"]}</b>')
    return (f'<figure><svg role="img" aria-label="四趟玩家路径" style="height:auto;max-width:660px" '
            f'viewBox="-14 -6 {width+15} {height+7}">{"".join(elements)}</svg>'
            f'<figcaption>{"　".join(legend)}　全区 {width} × {height} 米，重叠处显示后经过的路径。</figcaption></figure>')


def free_survey(path, pairs):
    """Check the persistent map, distinct player cells, and the chronology."""
    data = json.loads(path.read_text(encoding="utf8"))
    trips = data["trips"]
    source = pairs[51, 107, True]
    if (data["snapshot"],data["relief"],data["shaft"]) != (source["snapshot"],107,source["shaft"]):
        raise ValueError("Independent survey must use the same D51 map")
    if [r["day"] for r in trips] != [51,52,53,54]:
        raise ValueError("Incomplete consecutive days")
    positions = set()
    extent = source["map"][0] * (source["map"][1]-1)
    previous = 0
    days = []
    for i, r in enumerate(trips):
        if r["map"] != source["map"] or r["district"] != source["district"]:
            raise ValueError("Survey changed districts")
        positions.update((x,y) for _,x,y in r["route"] if 0<y<r["map"][1])
        for key in ("bands","biome"):
            for depth, (seen,walked,n) in r[key].items():
                if not 0 <= walked <= n or not 0 <= seen <= n:
                    raise ValueError("Invalid hit count")
                if i and any(old>new for old,new in zip(trips[i-1][key][depth],(seen,walked,n))):
                    raise ValueError("Campaign forgot mapped areas")
            total = [sum(a) for a in zip(*r[key].values())]
            if total[1:] != [len(positions),extent] or total[0] < previous:
                raise ValueError("Survey footprints inconsistent with path")
        if i and r["before"]!=trips[i-1]["after"]:
            raise ValueError("Unexplained change in supplies across nights")
        days.append([r["day"],r["planned"],r["deep"],r["seconds"],f"{total[0]-previous:,}",
                     f"{total[0]:,}",f"{len(positions):,}",r["hp"],r["oxygen"],
                     r["before"]["med"]-r["after"]["med"], "阵亡" if r["dead"] else STOP[r["why"]]])
        previous = total[0]
    sections = ['<h2>同一张图，连续四天自由勘察</h2>',
                '<p>另取落星口第 51 天晨档，地形种子 107，连续四次下井。'
                '没有指定目标深度。每次在纸面地图上按 10 米一层，比较井口两侧各 45 米内的未揭雾比例，'
                '优先进入未见区域，降低刚尝试过的地带的优先级。沿途根据局部地形选方向，遇到已探隧道尝试下切。'
                '下井间正常完成晚市，地形破坏、消耗品和探索记录沿用同一存档。</p>',
                free_map(trips,source),
                table(["天","计划分岔 m","最深 m","秒","新增揭雾","累计揭雾","累计实走","返航 HP","余氧","用药","返航原因"],days),
                f'<p>全图 {extent:,} 格，累计揭雾 <b>{previous:,} 格（{previous/extent:.2%}）</b>，'
                f'实际通过 <b>{len(positions):,} 格（{len(positions)/extent:.2%}）</b>。'
                '揭雾按返航后保存的探索掩码统计。实走以每个物理帧玩家中心所在格去重，'
                '包含坠落、游泳和手动收绳，不含返航时的自动回收。两者都按整层面积计算。</p>']
    deep=[row for band,row in trips[-1]["bands"].items() if int(band)>=8]
    visible,walked,denominator=[sum(v) for v in zip(*deep)]
    duration=sum(r["seconds"] for r in trips)
    sections.append(f'<p>四次下井共 {duration:.1f} 秒。单看 160 米至地图底部的 {denominator:,} 格，'
                    f'揭雾 {visible:,} 格（{visible/denominator:.2%}），实走 {walked:,} 格（{walked/denominator:.2%}）。'
                    '这张图仍有大片未知地带。本实验未衡量其中有多少新任务或可持续收益。</p>')
    for key in ("bands","biome"):
        layers_seen = []
        for label in sorted(trips[-1][key],key=int):
            seen, walked, n = trips[-1][key][label]
            name = (f"{max(1,int(label)*20)}–{min(int(label)*20+19,r['map'][1]-1)} m"
                    if key=="bands" else ZONES[int(label)-1])
            layers_seen.append([name,f"{n:,}",f"{seen:,}",f"{seen/n:.2%}",f"{walked:,}",f"{walked/n:.2%}"])
        heading = "绝对深度" if key=="bands" else "生境"
        markup = table([heading,"总格数","揭雾格","揭雾率","实走格","实走率"],layers_seen)
        sections.append(markup if key=="bands" else "<details><summary>按生境检查自由勘察</summary>"+markup+"</details>")
    return data, "".join(sections)


def matched_budgets(pairs, prefix=None):
    """Truncate both inputs at the first stop. Never extrapolate fog."""
    result = []
    for day, (goal, _) in DAYS.items():
        for seed in SEEDS:
            a, b = (pairs[day,seed,side] for side in (True,False))
            ticks = round(min(a["seconds"],b["seconds"]) * 60)
            item = {"day":day, "relief":seed, "goal":goal, "ticks":ticks}
            measured = None
            if prefix is not None:
                path = prefix / f'{a["source"]}-{seed}.json'
                measured = json.loads(path.read_text(encoding="utf8"))
                if (measured["ticks"] != ticks or measured["snapshot"] != a["snapshot"]
                        or measured["relief"] != seed or measured["direct"] != (a["seconds"] > b["seconds"])):
                    raise ValueError(f"Bad prefix budget for {path}")
            for key, r in (("direct",a),("survey",b)):
                route=[(x,y) for t,x,y in r["route"] if t<=ticks]
                xs=[0]+[x for x,_ in route]
                inside={(x,y) for x,y in route if 0<y<r["map"][1]}
                row={"width":max(xs)-min(xs), "sampled_depth":max(y for x,y in route),
                     "route_samples":len(inside)}
                if measured is not None:
                    if measured["direct"] == r["direct"]:
                        if len(route)!=measured["matched"]:
                            raise ValueError(f"Changed route in {day} {seed}")
                        bins=measured["bands"]
                        if set(bins)!=set(r["bands"]) or measured["seen"]!=sum(bins.values()):
                            raise ValueError("Different set of measured strata")
                        if any(not 0<=v<=r["bands"][i][0] for i,v in bins.items()):
                            raise ValueError("Early fog grew beyond the final map")
                    else:
                        bins={i:v for i,(v,_) in r["bands"].items()}
                    row["seen_by_band"]=bins
                    row["seen"]=sum(bins.values())
                item[key]=row
            result.append(item)
    return result


def compare_layers(pairs, budgets):
    """Retain the same denominators for each timed and full pair."""
    result=[]
    for day, (goal,name) in DAYS.items():
        group=[b for b in budgets if b["day"]==day]
        first=pairs[day, SEEDS[0],True]
        for k in sorted(first["bands"],key=int):
            row={"day":day, "district_name":name, "target_m":goal,
                 "first_m":max(1,int(k)*20), "last_m":min(int(k)*20+19,first["map"][1]-1)}
            row["tiles"]=sum(pairs[day,seed,True]["bands"][k][1] for seed in SEEDS)
            for side,key in ((True,"direct"), (False,"survey")):
                row[key]=sum(pairs[day,seed,side]["bands"][k][0] for seed in SEEDS)
                if "seen" in group[0][key]:
                    row["equal_"+key]=sum(r[key]["seen_by_band"][k] for r in group)
            result.append(row)
    return result


def free_layers(data):
    """One persistent map, unique centre positions and distinct revealed cells."""
    result=[]
    for field in ("bands","biome"):
        trip=data["trips"][-1]
        for k in sorted(trip[field],key=int):
            seen, walked, tiles=trip[field][k]
            label=(f"{max(1,int(k)*20)}–{min(int(k)*20+19,trip['map'][1]-1)} m"
                   if field=="bands" else ZONES[int(k)-1])
            result.append(dict(field=field, name=label, tiles=tiles, seen=seen, walked=walked,
                               coverage=seen/tiles, travelled=walked/tiles))
    return result


def equal_section(trials):
    measured="seen" in trials[0]["direct"]
    title=["出发点","共同行动时间 · 秒","横跨 m","采样最深 m","轨迹点"]
    if measured:
        title.append("揭雾格")
    rows=[]
    for day, (_,name) in DAYS.items():
        group=[r for r in trials if r["day"]==day]
        row=[f"D{day} · {name}",f'{sum(r["ticks"] for r in group)/60/len(group):.2f}']
        for metric in ("width","sampled_depth","route_samples","seen"):
            if not measured and metric=="seen":
                continue
            row.append(compare(*[f"{mean(r[key][metric] for r in group):,.2f}" for key in ("direct","survey")]))
        rows.append(row)
    msg = ("在相同行动时间点重新运行较长一侧，通过已记录的全部轨迹点核对后读取当时的揭雾掩码。"
           if measured else "此处只比较可从原轨迹复算的指标。中途揭雾掩码未采集，不能按时间比例推算。")
    if measured:
        totals=[sum(r[k]["seen"] for r in trials) for k in ("direct","survey")]
        common_time=sum(r["ticks"] for r in trials)/60
        wins=sum(r["survey"]["seen"]>r["direct"]["seen"] for r in trials)
        msg+=f' 每组共 {common_time:.1f} 秒，累计揭雾 {compare(*[f"{v:,}" for v in totals])} 格。'
        msg+=f' 逐对比较，盲探在 {wins} 对中揭开更多地图。'
        deep=[sum(v for r in trials if r["goal"]>=160 for band,v in r[k]["seen_by_band"].items()
                  if int(band)>=8) for k in ("direct","survey")]
        msg+=f' 目标 181 米的四对样本，在相同时间内揭开 160 米及以下 {compare(*[f"{v:,}" for v in deep])} 格。'
    return ('<h2>等时截断 · 在同样的时间内，谁走得更远？</h2>'
            '<p>每个种子取两侧较早的返航时刻，同时截断两条轨迹。每行按四对种子取均值。'
            '每 6 个物理帧记录一次相对井位和仪表深度，轨迹点按坐标去重，排除地表与底边。'
            '此口径会漏掉快速经过的格子，与四日试验的逐帧实走分开。'+msg+'</p>'+table(title,rows))


def render(pairs, summary, free_html, budgets):
    groups = [[r for r in pairs.values() if r["direct"] == side] for side in (True,False)]
    base, survey = summary
    depths = [[row for row in group if row["goal"]>=160] for group in groups]
    deep = [[(v,n) for row in group for k,(v,n) in row["bands"].items() if int(k)>=8] for group in depths]
    seen = [sum(v for v,n in area) for area in deep]
    tiles = sum(n for v,n in deep[0])
    sections = [
        '<p class=stamp>深渊厨房　/　M17　/　无任务下井</p><h1>横向找矿，能带回什么？</h1>',
        '<p>同一份出发存档、同一张新地图，比较<span class=a>直挖</span>与<b>盲探</b>。两组均运行新版规则。'
        '每行左侧为直挖，右侧为盲探。机器人只知道目标深度，不知道怪物、矿脉、宝箱或任务点的位置。</p>',
        '<div class=totals>',
    ]
    for label, metric, fmt in [
            ("覆盖率","coverage",".2%"), ("平均横跨 · 米","mean_width",".1f"),
            ("直挖输入占比","vertical",".1%"), ("每秒揭雾 · 格","cells_per_second",".1f")]:
        sections.append(f'<div>{label}<strong>{compare(format(base[metric],fmt),format(survey[metric],fmt))}</strong></div>')
    sections.append('</div><p>上方按各自完成一趟的结果统计。横探占用的额外时间也计入每秒揭雾。</p>')
    sections.append(equal_section(budgets))
    sections.append('<h2>各自跑完 · 实际到达与代价</h2><p>目标深度用于选择下探阶段，横探会受重力、钻头、背包与缆绳限制。'
                    '不锁定相同时长。每行含四张地图，深度、横跨距离、操作时间按趟平均。抵达需到达目标并生还。</p>')
    rows, resources, strata = [], [], []
    for day, (goal, name) in DAYS.items():
        part = [[r for r in group if r["day"] == day] for group in groups]
        stats = [summarize(side) for side in part]
        label = f"D{day} · {name}"
        rows.append([label,goal,compare(*[s["reached"] for s in stats]),
                     compare(*[f'{s["mean_depth"]:.1f}' for s in stats]),
                     compare(*[f'{s["mean_width"]:.1f}' for s in stats]),
                     compare(*[f'{s["seconds"]/s["runs"]:.1f}' for s in stats]),
                     compare(*[f'{s["coverage"]:.2%}' for s in stats]),
                     compare(*[s["meds"] for s in stats])])
        for i,s in enumerate(stats):
            resources.append([label, "<b>盲探</b>" if i else "<span class=a>直挖</span>",
                              cargo(s["haul"]), s["cores"], s["samples"], cargo(s["stock"]), s["returned"]])
        strata.append((label,part))
    sections.append(table(["出发点","目标 m","抵达","最深 m","横跨 m","秒","覆盖率","药剂总数"],rows))
    sections.append(f'<p>全部 16 对中，累计行动时间 {compare(base["seconds"],survey["seconds"])} 秒，'
                    f'揭雾 {compare(base["seen"],survey["seen"])} 格。'
                    f'增加的 {survey["seen"]-base["seen"]:,} 格伴随 {survey["seconds"]-base["seconds"]:.1f} 秒额外探索。'
                    '横跨和揭雾增加不代表每秒探得更多。</p>')
    sections.append('<h2>材料账本</h2><p>每档四趟合计，顺序为岩板 · 铜矿 · 蓝晶 · 模组 · 遗物。'
                    '背包读返航结算，仓库读前后净变化，包含首次岩芯提炼和矿样等额外入库。'
                    '首层提炼 1 蓝晶，第二层 2 蓝晶和 1 模组，之后每层 3 蓝晶和 1 模组。各趟独立重载，岩芯同层只能领取一次，不可把这里的总计作为单个存档的可重复收入。</p>')
    sections.append(table(["出发点","方式","带回背包","岩芯","新矿样","仓库净变动","生还"],resources))
    for k, item in (("crystal","蓝晶"), ("chip","模组")):
        first = survey["refined"][k]
        net = survey["stock"][k]
        sections.append(f'<p>盲探 16 趟净入库 {item} {net} 份。其中 <b>{first} 份</b>来自各晨档的首次提炼。'
                        f'扣除这部分，直挖与盲探分别为 {compare(base["stock"][k],net-first)} 份，仍含可能的首次矿样收益。</p>')
    sections.append('<h2>深度与生境</h2><p>全体出发区的面积加权结果。每对地图按同一分母单独比较两种策略。'
                    '未到达层也计入，地图最底层不足 20 米时只计实际存在的格数。点击各档可单独检查。</p>')
    if tiles:
        sections.append(f'<p>单看目标深度至少 160 米的四张地图，160 米及以下共 {tiles:,} 格，'
                        f'揭雾 {compare(*[f"{s:,} 格（{s/tiles:.2%}）" for s in seen])}。</p>')
    sections.append(layers(groups,"bands"))
    sections.append("<details><summary>全部 16 种生境</summary>"+layers(groups,"biome")+"</details>")
    for label,part in strata:
        a,b = part
        w,h = a[0]["map"]
        sections.append(f'<details><summary>{label}　{w} × {h} m</summary><div class=graphs>')
        rows = []
        for left,right in zip(a,b):
            sections.append(f'<figure>{graph((left,right))}<figcaption>种子 {left["relief"]}</figcaption></figure>')
            rows.append([left["relief"],compare(left["deep"], right["deep"]),
                         compare(left["width"],right["width"]),compare(left["seconds"],right["seconds"]),
                         compare(*[STOP.get(r["why"],escape(r["why"])) for r in (left,right)]),
                         "、".join(map(str,sorted(right["cores"].values()))) or "—"])
        sections.append('</div><p>以井口为原点，纵横同尺度，按轨迹裁切。两条轨迹重叠时显示盲探线。</p>')
        sections.append(table(["种子","最深 m","横跨 m","秒","结束原因","取得岩芯 m"],rows))
        sections.append(layers(part,"bands")+layers(part,"biome")+"</details>")
    sections.append(free_html)
    sections.append('<h2>口径与局限</h2><ul>'
                    '<li>取 M16 故事录像中的四个未开发区晨档，装备和消耗品照原档。启用 M17 新规则，只改地形种子，'
                    '保留行星身份与井口。每趟独立，未用任务奖励、传送、改包、脚本给物品或自动瞄准。</li>'
                    '<li>控制器只收到相对位置、剩余绳量、血氧、背包、钻头工作状态、环境危险和左右两个探路分数。'
                    '每侧只统计局部未调查格数、当前可见固体和危险液体。未知格不查地形，固体不区分矿种。'
                    '目标层附近按剩余绳长选择横钻，拾取反馈会适当延长横钻。</li>'
                    '<li>以 60 Hz 实际结算，每 6 帧决策一次。横跨为相对井口最东与最西列之差，'
                    '直挖输入占比为正下钻帧除以全部持钻帧。耗时含井下行动，止于发出返航前。'
                    '覆盖率读取返航前的游戏揭雾掩码。分母包括全部内部岩石与难以到达的格子，'
                    '仅去掉第 0 行和最底一行。生境按实际地形边界逐格归属。</li>'
                    '<li>这是同版本策略对照，未模拟玩家主动战斗、逛店或长期养成，不据此推算通关时长。'
                    '上层已开采区的重复收益也不在本试验内。</li></ul>')
    return STYLE+"<main>"+"".join(sections)+"</main>"


STYLE = """<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>深渊厨房 · 盲探对照</title>
<style>
body{margin:0;background:#101c2a;color:#d6e4ee;font:15px/1.8 system-ui,sans-serif;font-variant-numeric:tabular-nums}
main{max-width:1030px;margin:auto;padding:34px 5vw 70px}h1{font-size:clamp(28px,5vw,45px);margin:0}
h2{margin:34px 0 0}p,li{max-width:86ch;color:#acc2d1}li{padding-bottom:8px}.stamp,b{color:#69e0cf}.a{color:#ffd194}
.totals,.graphs{display:grid;grid-template-columns:repeat(4,1fr);gap:12px}.totals{margin:30px 0;color:#b9d2e4}
.totals div{border-left:2px solid #37586d;padding-left:14px}strong{display:block;color:#a6c2d4;font-size:21px}
.scroll{overflow:auto;margin:10px 0 20px}table{border-collapse:collapse;width:100%;white-space:nowrap}td,th{border-bottom:1px solid #2a4253;text-align:right;padding:7px 10px}
th{background:#203447;color:#d4e0ea;font-size:14px}td:first-child,th:first-child{text-align:left}
details{border-top:1px solid #2a4253}summary{cursor:pointer;padding:12px 0;color:#a2e6e6}
figure{margin:0;text-align:center;background:#162839;padding:8px}svg{width:100%;height:250px}figcaption{font-size:13px;color:#a9c0cb}
@media(max-width:760px){.totals,.graphs{grid-template-columns:1fr 1fr}strong{font-size:17px}td,th{padding:6px}}
</style>"""


def main(src, free_path, dest, prefix=None):
    pairs = load(src)
    summary = [summarize([r for r in pairs.values() if r["direct"] == side]) for side in (True,False)]
    free_data, free_html = free_survey(free_path, pairs)
    budgets = matched_budgets(pairs, prefix)
    strata=compare_layers(pairs,budgets)
    consecutive=free_layers(free_data)
    by_day={day:{key:summarize([pairs[day,seed,side] for seed in SEEDS])
                 for key,side in (("direct",True),("survey",False))} for day in DAYS}
    report = {"free":free_data, "direct":summary[0], "survey":summary[1], "trials":list(pairs.values()),
              "equal_ticks":budgets, "equal_fog_verified":prefix is not None,
              "paired_bands":strata, "free_layers":consecutive, "by_day":by_day}
    dest.mkdir(parents=True, exist_ok=True)
    for file,rows in (("ForageLayers.csv",strata),("FreeLayers.csv",consecutive)):
        with (dest/file).open("w",encoding="utf-8-sig",newline="") as f:
            writer=csv.DictWriter(f,fieldnames=list(rows[0]))
            writer.writeheader()
            writer.writerows(rows)
    (dest / "Forage.html").write_text(render(pairs, summary, free_html, budgets)+"</html>", encoding="utf8")
    (dest / "Forage.json").write_text(json.dumps(report, ensure_ascii=False), encoding="utf8")
    print(json.dumps(summary, ensure_ascii=False))


if __name__ == "__main__":
    main(*map(Path,sys.argv[1:]))
