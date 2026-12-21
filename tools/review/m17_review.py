"""Create a portable M17 product review, using only verified local data.

python3 -B tools/review/m17_review.py
python3 -B tools/review/m17_review.py --out /path/to/M17 --work /path/to/m17

No build-time Python dependencies. ImageMagick encodes the bundled in-game
screenshots when available. The original PNGs are a lossless fallback.
"""
from __future__ import annotations

import argparse
import base64
import json
import shutil
import subprocess
from html import escape
from pathlib import Path

GOALS = {126: "盲区", 181: "最后的领航员", 206: "双月星盘", 207: "余烬列车", 208: "昨日的餐桌"}
IMAGES = [
    ("FirstDive/04-return.png", "井下", "左下只保留一个返航键。左上角显示数量，右下角显示快捷键。"),
    ("FirstDive/10-drill.png", "悬停", "移到快捷格上看当前的钻速、装备属性与用法。"),
    ("FirstDive/09-load.png", "负重", "橙色看重量，绿色看容量。此图使用测试背包展示预警。"),
    ("First.png", "地表", "点上方提示，或按 Enter 下井。"),
    ("Dinner/Overview.png", "首夜", "从选招牌、接单、送客到收摊，按亮起的提示操作。"),
]


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def duration(ticks):
    seconds = int(ticks // 60)
    hh, mm, ss = seconds // 3600, seconds // 60 % 60, seconds % 60
    return f"{hh:d}:{mm:02d}:{ss:02d}" if hh else f"{mm:02d}:{ss:02d}"


def pct(n, total):
    return f"{100*n/total:.2f}%" if total else "—"


def image(path):
    encode = shutil.which("magick") or shutil.which("convert")
    if encode:
        img = subprocess.run(
            [encode, str(path), "-resize", "1440x810>", "-strip", "-quality", "92", "webp:-"],
            capture_output=True, check=False,
        )
        if not img.returncode and img.stdout.startswith(b"RIFF"):
            return "data:image/webp;base64," + base64.b64encode(img.stdout).decode("ascii")
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode("ascii")


def gallery(out):
    shots, tabs = [], []
    for path, title, caption in IMAGES:
        hidden = " hidden" if shots else ""
        shots.append(
            f'<figure class="pane"{hidden}><button class="zoom" aria-label="放大{title}实机画面">'
            f'<img alt="{title}实机截图" src="{image(out / path)}"><span>放大 ↗</span></button>'
            f'<figcaption>{caption}</figcaption></figure>')
        tabs.append(title)
    return f'<div class="gallery switch">{selector(tabs)}{"".join(shots)}</div>'


def selector(labels):
    return '<div class="tabs">' + "".join(
        f'<button aria-pressed="{str(i == 0).lower()}">{escape(label)}</button>'
        for i, label in enumerate(labels)) + '</div>'


def heading(tag, title):
    return f'<h2><span>{tag}</span>{title}</h2>'


def tape(path):
    if not path.is_file():
        return ""
    reel = read(path)
    rows = reel["chapters"]
    if not (str(reel["version"]).startswith("0.17.") and reel["frames"] == sum(r[6] for r in rows)
            and reel["dive"] == reel["dinner"] and rows[-1][3:6] == ["endless", 2, "base"]
            and reel["story"]["parts"] == 3):
        raise ValueError(f"Missing the complete M17 voyage in {path}")
    highlights = ["胡椒号迫降", "寻矿与采鲜", "晚市", "易碎的冰卵", "星镜残片", "双月星盘",
                  "余烬列车", "改装 ·", "过载 ·", "断层吞掘者", "昨日的餐桌", "最后的领航员",
                  "收舱启航", "新星球着陆"]
    keep = {next((r[0] for r in rows if name in r[2]), None) for name in highlights}
    chapters = []
    for n, _, title, mode, day, phase, ticks, _, _, _, _, start in rows:
        attr = "data-featured" if n in keep else "hidden"
        chapters.append(
            f'<li {attr}><small>第 {n} 章</small><span>{escape(title)}</span>'
            f'<time>{duration(start)}</time></li>')
    return f"""
<section id="tape">{heading("录像", "从坠机到星海")}
<div class="reel"><div><strong>{duration(reel["frames"])}</strong>
<p>{len(rows)} 章 · {reel["dive"]} 次下潜 · {reel["dinner"]} 场晚市</p>
<p>在 {escape(str(reel["version"]))} 的标题画面按 <kbd>F8</kbd>，选《{escape(reel["title"])}》。
回车播放，点击播放栏片名选章。单独下载的录像可按 <kbd>I</kbd> 导入。</p>
<p class="small">空格暂停，＋ / − 调速，Esc 退出。时间为自动操作录像的播放长度，无法据此推算真人通关时长。</p></div>
<div class="search"><label for="find">找章节</label>
<input type="search" id="find" placeholder="搜索片名或章号" autocomplete="off"><button id="expand">显示全部</button>
<ol id="list">{"".join(chapters)}</ol><p hidden id="empty">未找到匹配的章节。</p></div></div></section>"""


def task_panel(pair, band, key):
    a, b = pair["16"], pair["17"]
    u, v = a["bands"][band], b["bands"][band]
    if u["area"] != v["area"] or a["count"] != b["count"]:
        raise ValueError(f"Unpaired mission comparison in {key}")
    span_delta = v["straight"] - u["straight"]
    if not span_delta:
        change = f"两版均直挖 {u['straight']:,} 帧"
    else:
        verb = "减少" if span_delta < 0 else "增加"
        change = f"直挖{verb} {abs(span_delta):,} 帧"
        if u["straight"]:
            change += f"（{abs(span_delta)/u['straight']:.2%}）"
    cols = [
        ("直挖占比", pct(u["straight"], u["dig"]), pct(v["straight"], v["dig"])),
        ("新增揭雾率", pct(u["new"], u["area"]), pct(v["new"], v["area"])),
        ("横跨中位数", f"{u['span_median']:.2f} m", f"{v['span_median']:.2f} m"),
        ("完成并返航", f"{a['success']} / {a['count']}", f"{b['success']} / {b['count']}"),
    ]
    summary = ''.join(f'<div><small>{k}</small><p>{first} <i>→</i> <b>{last}</b></p></div>'
                      for k, first, last in cols)
    scale = max(u["dig"], v["dig"], 1)
    graph = "".join(
        f'<div class="bar"><span>M{number}</span><div class="track">'
        f'<span style="width:{100*r["straight"]/scale:.4f}%"></span>'
        f'<i style="width:{100*(r["dig"]-r["straight"])/scale:.4f}%"></i></div>'
        f'<strong>{r["straight"]:,} <i>/</i> {r["dig"]:,}</strong></div>'
        for number, r in [(16, u), (17, v)])
    pre = (u["frames"] - u["active"], v["frames"] - v["active"])
    if pre[0] == pre[1] and key == "terminal":
        extra = (f'接通机关前，两版在这段深度都用了 {pre[0]:,} 帧，下井路线仍偏直。'
                 f'接通后，行动从 {u["active"]:,} 帧增至 {v["active"]:,} 帧，'
                 '更多时间花在两侧的机关和回程上。')
    else:
        extra = f'原任务接通后，这段深度内的行动帧从 {u["active"]:,} 变为 {v["active"]:,}。'
    return f"""
<div class="stats">{summary}</div>
<div class="cols"><div><h3>直挖帧 <em>＋ 其他钻掘帧</em></h3>
{graph}
<p class="small">同一刻度，右侧数字为直挖帧 / 钻掘总帧。合计 {a['count']} 对，游戏每秒采样 60 帧。</p></div>
<div><p><strong>{change}</strong>。{extra}</p>
<p>每版计 {u["area"]:,} 格，含未挖开的岩壁。新增揭雾从 {u["new"]:,} 格变为 {v["new"]:,} 格。</p></div></div>"""


def missions(folder):
    src = folder / "summary.json"
    if not src.is_file():
        return ""
    source = read(src)
    trials = [json.loads(row) for row in (folder / "trials.jsonl").read_text(encoding="utf-8").splitlines()]
    if len(trials) != sum(r["count"] for r in source["all"].values()):
        raise ValueError("Blind report and trial count disagree")
    names, panes = [], []
    for group, band, name in [
            ("terminal", "161+", "终章 · 161 米起"),
            ("matched.terminal", "161+", "终章 · 双方完成"),
            ("stations", "101+", "星盘与列车 · 101 米起"),
            ("matched.stations", "101+", "星盘与列车 · 双方完成"),
            ("126", "101+", "盲区 · 101 米起")]:
        pair = source.get(group, {})
        if all(pair.get(v, {}).get("bands", {}).get(band) for v in ("16", "17")):
            inner = task_panel(pair, band, group)
            attr = " hidden" if panes else ""
            panes.append(f'<div class="pane"{attr}>{inner}</div>')
            names.append(name)
    failures, diagnoses = [], []
    brief = folder / "brief.json"
    reruns = read(brief).get("diagnostics", []) if brief.is_file() else []
    reasons = {"task timeout": "机关操作超时", "approach timeout": "抵达前超时",
               "missing bank receipt": "未取得回执", "lost signal": "信号中断",
               "death or recovery": "阵亡或回收", "timeout": "超时"}
    for r in trials:
        if not r["receipt"]:
            title = f'M{r["version"]} · {GOALS[r["goal"]]} · 种子 {r["relief"]}'
            failures.append(title + "　" + escape(reasons.get(r["status"], r["status"]))
                            + ("，已返航" if r["returned"] else "，未返航"))
            for trial in reruns:
                if "复测" in trial["case"] and all(trial[k] == r[k] for k in ("version", "goal", "relief")):
                    status = "完成" if trial["status"] == "done" else "未完成"
                    diagnoses.append(f'<li>{title}　{escape(trial["case"])}，{status}</li>')
    seeds = "、".join(map(str, sorted({t["relief"] for t in trials})))
    failure_list = "".join(f"<li>{item}</li>" for item in failures)
    diagnostics = ('<details><summary>单独复测的结果</summary>'
                   '<p>下列测试只改机器人的操作方式，未替换上面的首轮记录。</p>'
                   f'<ul>{"".join(diagnoses)}</ul></details>') if diagnoses else ""
    return f"""
<section id="route">{heading("主线", "向下钻了多久，向两侧走了多远？")}
<p>地质种子 {seeds}。同一任务用相同的旧版井口存档和装备开局，只改变地质与版本。
机器人根据自身状态、可见地形和任务仪表操作，接收不到怪物或物品坐标。终章组只跑「昨日的餐桌」与「最后的领航员」。数据按 M16 → M17 排列。</p>
<div class="switch">{selector(names)}{"".join(panes)}</div>
<div class="warn"><h3>所有任务组共 {len(trials)} 次首测，其中 {len(failures)} 次未完成</h3>
<ul>{failure_list or "<li>首轮都取得回执。</li>"}</ul>
<p class="small">首轮失败保留，超时也会增加覆盖。「双方完成」只统计新旧两版都拿到回执的同一组任务。</p>{diagnostics}</div>
<details><summary>如何计算直挖、横跨和揭雾</summary>
<p>以界面深度每 20 米分段。无横向移动输入、正朝下开钻算直挖，分母是所有钻掘输入帧。每次下井取选定深度内最宽一段的左右跨度，再求中位数。揭雾分子是相对出发时新增的可见格，分母是对应区段的整片地图面积。不同下潜独立计数。统计不含其他任务和单独的遗迹访问。</p>
<p>为控制装备差异，两版从相同的 M16 井口存档出发。终章均已收集 16 枚镶片，两版都没装深井改装件。录像中的新版养成路线另行核算。</p>
</details></section>"""


def field_map(data):
    f = data["free"]
    trips = f["trips"]
    sample = next(t for t in data["trials"] if t["day"] == trips[0]["day"] and t["relief"] == f["relief"])
    width, depth = sample["map"]
    x0 = width // 2 + sample["x"]
    colors = ["#69dbc4", "#f6bd73", "#9ebeff", "#ed9fba"]
    lines = []
    for y in range(0, depth, 40):
        lines.append(f'<line x1="0" x2="{width}" y1="{y}" y2="{y}" stroke="#35455a" stroke-width=".45"/>'
                     f'<text x="-4" y="{y+3}" text-anchor="end" font-size="8" fill="#a9bdd4">{y}</text>')
    lines.append(f'<line x1="{x0}" x2="{x0}" y1="0" y2="{depth}" stroke="#8b9bb8" stroke-dasharray="3 3" stroke-width=".6"/>')
    entries = []
    for i, trip in enumerate(trips):
        color = colors[i % len(colors)]
        path = " ".join(f"{x+x0},{y}" for _, x, y in trip["route"])
        lines.append(f'<polyline points="{path}" fill="none" stroke="{color}" stroke-linejoin="round" stroke-width="1.8"/>')
        entries.append(f'<span style="color:{color}">━ 第 {trip["day"]} 天</span>')
    return f"""
<div class="graph"><svg aria-label="四天的井下轨迹，虚线表示井轴" role="img" viewBox="-23 -5 {width+28} {depth+10}">
{"".join(lines)}</svg><div class="legend">{"".join(entries)}</div></div>"""


def forage(path):
    if not path.is_file():
        return ""
    data = read(path)
    rows = [r for r in data["free_layers"] if r["field"] == "bands"]
    size, seen, walked = (sum(r[k] for r in rows) for k in ("tiles", "seen", "walked"))
    grid = []
    for r in rows:
        n, opened, passed = r["tiles"], r["seen"], r["walked"]
        grid.append(f'<tr><td>{escape(r["name"])}</td><td>{n:,}</td>'
                    f'<td>{opened:,} · {pct(opened,n)}</td><td>{passed:,} · {pct(passed,n)}</td></tr>')
    a, b = data["direct"], data["survey"]
    if a["tiles"] != b["tiles"] or a["runs"] != b["runs"]:
        raise ValueError("Foraging trials are not paired")
    trips = data['free']['trips']
    prev = f'{a["runs"]} 对'
    equal = ""
    if data.get("equal_fog_verified"):
        seen_a, seen_b = (sum(p[key]["seen"] for p in data["equal_ticks"]) for key in ("direct", "survey"))
        equal = (f'按每对中较早的返航时间截断，等时揭雾率为 '
                 f'<b>{pct(seen_a,a["tiles"])} → {pct(seen_b,b["tiles"])}</b>。')
    return f"""
<section id="foot">{heading("自由探索", "看过的地方和真正走过的地方")}
<div class="cols">{field_map(data)}<div>
<h3>落星口 · 地质种子 {data["free"]["relief"]}</h3>
<p>在同一存档里连续下井 {len(trips)} 次，逐日保留地图，按未见区域选择下次分岔。井口到地图底层共计 {size:,} 格。</p>
<div class="metric"><span>揭雾</span><b>{pct(seen,size)}</b><small>{seen:,} 格</small></div>
<div class="metric"><span>实走</span><b>{pct(walked,size)}</b><small>{walked:,} 格</small></div>
<p class="small">同一个格子只算一次。揭雾按已探索的地图记录，实走按每帧角色中心所在格统计，排除自动回收。均排除地表和底边一行。</p></div></div>
<details><summary>分层查看揭雾与实走</summary><div class="scroll"><table><thead>
<tr><th>地图深度</th><th>总格数</th><th>揭雾</th><th>实走</th></tr></thead><tbody>{"".join(grid)}</tbody></table></div></details>
<h3 class="topspace">同版两种走法 · {prev}独立下潜</h3>
<p>M17 中，直挖用时 {a['seconds']:g} 秒，横探用时 {b['seconds']:g} 秒。按每次全图面积累加，各 {a['tiles']:,} 格，揭雾率为
{pct(a['seen'],a['tiles'])} → {pct(b['seen'],b['tiles'])}。{equal}
平均每秒揭雾 {a['cells_per_second']:.1f} → {b['cells_per_second']:.1f} 格。独立下潜会重复使用同一份起始库存，不能累加为一名玩家的产出。</p></section>"""


def supply(path):
    if not path.is_file():
        return ""
    data = read(path)
    if data["items"] != ["crystal", "chip", "relic"]:
        raise ValueError("Unrecognized material order")
    mats = ("蓝晶", "模组", "遗物")
    changes = "".join(f'<div><small>{name}</small><p>{old} <i>→</i> <b>{new}</b></p></div>'
                      for name, old, new in zip(mats, data["old_ceiling"], data["new_ceiling"]))
    old = data["story"]["M16"]
    fresh = data["story"].get("M17")
    story = ""
    if fresh:
        def amounts(name, nums):
            return f"<tr><td>{name}</td>" + "".join(f"<td>{x}</td>" for x in nums) + "</tr>"
        totals = fresh["totals"]
        rows = [amounts("M16 片尾余量", old["stock"]), amounts("M17 片尾余量", fresh["stock"]),
                amounts("M17 累计获得", fresh["earned"]), amounts("其中由委托获得", totals["reports"]),
                amounts("M17 累计消耗", fresh["spent"]), amounts("其中用于永久改装", totals["rig"]),
                amounts("其中用于单次过载", totals["boost"])]
        for book in [old, fresh]:
            if [a-b for a, b in zip(book["earned"], book["spent"])] != book["stock"]:
                raise ValueError("Supply ledger does not reconcile")
        story = f"""
<h3 class="topspace">从开局到片尾的实际收支</h3><div class="cols"><table>
<thead><tr><th>件数</th><th>蓝晶</th><th>模组</th><th>遗物</th></tr></thead>
<tbody>{"".join(rows)}</tbody></table>
<div><p>两次验收都用地质种子 {fresh["seed"]}，M16 下潜 {old["dives"]} 次，M17 下潜 {fresh["dives"]} 次。
两条路线的任务与购物选择不同，片尾差额包含路线变化的影响。</p>
<p>委托物资实际领取 {len(old["orders"])} → {len(fresh["orders"])} 份。保留 M17 的消费顺序，
若全程不领委托物资，中途最大缺口分别为{ "、".join(f"{m} {q} 件" for m,q in zip(mats, fresh["without_orders_gap"])) }。</p>
<p class="small">实际收支按相邻库存和支出记录核对，适用于这条验收路线。</p>
</div></div>"""
    return f"""
<section id="economy">{heading("养成", "委托能提供多少稀有材料？")}
<p>把 {data["offer_count"]} 份常规委托全部换成物资，M16 与 M17 的报价上限分别如下。选择星币或残骸时，实际收入更低。</p>
<div class="stats stock">{changes}</div>
<p>岩芯按每 20 米一个深度带结算。走出井轴后横钻岩壁，存活返航才能提炼。换井不会重置已提炼的深度带。
达到 100 米和 140 米后，地表装备工坊依次开放两档改装。按 <kbd>G</kbd> 进入，<kbd>Enter</kbd> 安装，<kbd>X</kbd> 为下一趟过载。</p>
{story}</section>"""


CHECKS = [
    ("快捷条", "查看 J、Q、1、2、3 五个格子。数量在左上角，快捷键在右下角。鼠标悬停查看属性，移开后名称随之收起。"),
    ("背包", "橙色显示重量，绿色显示容量。各自达到 80% 后提示，满载变红。悬停查看精确数值，点任意一条都可打开背包。"),
    ("唤潮螺", "获得后没有常驻选择条。按 <kbd>5</kbd> 切换守卫，按 <kbd>4</kbd> 召唤。也可以在背包内点唤潮螺。"),
    ("收摊", "首夜结账后，分别点「收摊」右沿、下沿和图标。整块都可点击，连点只结算一次。"),
    ("上手引导", "新建剧情档，跟随可点击的提示下井和开店。设置里可关闭「新手引导与悬停提示」。"),
    ("脉冲斜射", "在岩台两侧瞄准露出掩体的敌人，检查伤害和光束终点。麦穗蜥属于食材生物，靠近按 <kbd>E</kbd> 采收。"),
    ("截图切回", "打开失焦暂停，在井下切到截图工具再返回。游戏应自动恢复。手动暂停时应保留菜单。"
              "测试环境为 Linux 桌面，Windows 截图工具仍待实机复核。"),
    ("返航", "首次带回物资时留意左下角。点「返航」或按 <kbd>R</kbd>，确认后按 <kbd>Enter</kbd> 回船。"),
]


def checklist():
    rows = []
    for idx, (title, body) in enumerate(CHECKS):
        rows.append(f'<li><input type="checkbox" id="check{idx}">'
                    f'<label for="check{idx}"><b>{title}</b><span>{body}</span></label></li>')
    return f"""<section id="check"><div class="sectionhead">{heading("上手", "第一天的操作验收")}
<small id="count" role="status">本次勾选 0 / {len(CHECKS)}</small></div>
<ul id="items">{"".join(rows)}</ul></section>"""


STYLES = """
:root{color-scheme:dark;--paper:#0b1422;--ink:#f3f2e9;--dim:#a6bbcf;--mint:#79e1cd;--amber:#ffce89;--edge:#2b4055;--shore:#18324b}
*{box-sizing:border-box}html{scroll-padding-top:1.5rem}
body{margin:0;color:var(--ink);background:radial-gradient(ellipse 62rem 32rem at 74% 9rem,#27345166,transparent),var(--paper);
font:16px/1.75 "PingFang SC","Microsoft YaHei","Noto Sans CJK SC",sans-serif;font-variant-numeric:tabular-nums}
header,main,footer{width:min(1180px,91%);margin:auto}header,nav,.sectionhead,.metric,.stats,.bar,.search label{display:flex;align-items:center}
header,.sectionhead{justify-content:space-between}header{border-bottom:1px solid var(--edge);min-height:76px}
.brand{color:var(--ink);font-weight:700;display:flex;gap:.6rem;align-items:center;letter-spacing:1px}
.brand img{width:36px;height:36px}nav{gap:1.5rem;line-height:2}
button,a,input{font:inherit}button,a{color:var(--dim);cursor:pointer;background:none;padding:0;border:none;text-decoration:none}
a:hover,button:hover,.tabs button[aria-pressed=true]{color:var(--amber)}:focus-visible{outline:2px solid var(--amber);outline-offset:4px}
h1,h2,h3,p,ul,figure{margin:0}h1,h2,h3{line-height:1.4;letter-spacing:.03em}
h1{font-size:clamp(2.5rem,4.8vw,4.15rem);margin:.21em 0 .35em;color:#fff2d8}
h2{font-size:clamp(1.4rem,2.1vw,1.9rem);margin-bottom:1.15rem}
h2 span,.tag{display:block;color:var(--mint);font-size:.84rem;letter-spacing:.18em;font-weight:700;margin-bottom:.45rem}
h2 span:before,.tag:before{content:"";display:inline-block;width:8px;height:8px;background:currentColor;margin-right:.6rem;transform:rotate(45deg) translateY(-2px)}
h3{font-size:1.08rem;margin-bottom:.6rem}p,li,td{color:#d5e0e7}
p{max-width:62em}p+p{margin-top:.76rem}b,strong{color:var(--ink)}small,.small,footer,figcaption{color:var(--dim);font-size:.88rem}
kbd{font:600 .9em/1.5 monospace;border:1px solid #526981;background:#162a3b;color:#d6ede8;padding:.07em .4em;border-radius:4px}
main>section{border-top:1px solid var(--edge);padding:2.3rem 0}
main .opening{padding:2rem 0 2.4rem;display:grid;grid-template-columns:34fr 66fr;align-items:center;gap:4%;border:none}
.opening p{font-size:1.07rem;text-wrap:pretty}.lead{color:var(--amber);display:inline-block;padding-bottom:.2rem;border-bottom:1px solid #846646;margin-top:1.4rem}
.gallery{min-width:0;display:grid;grid-template-columns:1fr auto;align-items:center}
.tabs{display:flex;gap:1.3rem;flex-wrap:wrap}.tabs button{font-weight:600;padding:.4rem 0;border-bottom:2px solid transparent}
.tabs button[aria-pressed=true]{border-color:currentColor}
.gallery .tabs{grid-row:2;grid-column:2;gap:1rem;z-index:1}
figure{grid-row:1/3;grid-column:1/3;min-width:0}
figcaption{margin-right:10.5rem;padding:.65rem 0 .42rem}
.gallery .tabs{align-self:end}
.zoom{display:block;position:relative;width:100%;cursor:zoom-in;border-radius:7px;overflow:hidden;background:#050c15}
.zoom img{width:100%;display:block;aspect-ratio:16/9;object-fit:contain}
.zoom span{position:absolute;top:0;right:0;background:#0a1121db;color:white;padding:.4em .9em;opacity:0;transition:opacity .15s}
.zoom:hover span,.zoom:focus-visible span{opacity:1}
dialog{padding:0;background:#060c14;border:none;max-width:98vw;max-height:96vh;overflow:auto}
dialog::backdrop{background:#030815f2}dialog img{display:block;width:min(98vw,1500px);height:auto;cursor:zoom-in}
dialog img.large{width:auto;cursor:zoom-out}dialog button{position:fixed;background:#0d1b2c;color:var(--ink);font-size:.95rem;padding:.4rem 1rem;border:1px solid #9cb8cc;right:2vw;top:2vh;z-index:3}
#items{padding:0;list-style:none}#items li{display:flex;gap:1.05rem;align-items:flex-start;padding:.85rem 0;border-bottom:1px solid #22374a}
#items li:last-child{border:0;padding-bottom:0}#items label{cursor:pointer;display:grid;grid-template-columns:7em 1fr;gap:.6rem;width:100%}
#items input{accent-color:var(--mint);margin:.26rem 0 0 .1rem;width:1.16rem;height:1.16rem;flex-shrink:0}#items input:checked+label b{color:var(--mint)}
.sectionhead small{align-self:flex-start;white-space:nowrap}#count{font:600 .86rem/2 monospace;color:var(--amber);letter-spacing:.03em}
.cols,.reel{display:grid;grid-template-columns:1fr 1fr;gap:5%;align-items:center}
.reel{grid-template-columns:2fr 3fr;align-items:start}
.reel strong{color:var(--amber);font:600 clamp(2rem,4vw,3rem)/1.35 ui-monospace,monospace}
.search{display:grid;grid-template-columns:auto 1fr auto;align-items:center;gap:.8rem}
#find{min-width:0;border:1px solid #455e72;border-radius:5px;padding:.35em .65em;background:#132435;color:var(--ink)}
#expand{color:var(--mint)}#list,#empty{grid-column:1/-1}#list{list-style:none;margin:0;padding:0;max-height:288px;overflow:auto;scrollbar-color:#57718a var(--paper)}
#list li{display:grid;grid-template-columns:4.6em 1fr auto;gap:.5rem;align-items:center;padding:.52rem .4rem .52rem 0;border-bottom:1px dotted #2a455d}
#list time{color:var(--amber);font:500 .93rem ui-monospace,monospace}
[hidden]{display:none!important}
#route .tabs{margin-top:1rem;border-bottom:1px solid var(--edge)}
.stats{display:grid;grid-template-columns:repeat(4,1fr);gap:1rem;margin:1.7rem 0 2.2rem}
.stats p{white-space:nowrap;font-size:clamp(1rem,1.9vw,1.45rem);letter-spacing:-.02em;color:var(--dim)}
.stats b,.metric b{color:var(--mint)}i,em{font-style:normal;color:#81a1b2}
.bar{gap:.85rem;margin:.65rem 0}.bar strong{min-width:8.2em;text-align:right;font-weight:500}.bar strong,.bar span{font-size:.94rem}
.track{display:flex;flex:1;background:#102035;min-height:16px}.track span{background:var(--amber)}.track i{background:#54748d}
#route h3:not(.warn h3){color:var(--amber)}h3 em{font-weight:400;font-size:.94em}
.warn{border-left:2px solid #efac85;padding:.2em 1.15em;margin-top:1.5rem}.warn h3{color:#ffbf95}.warn ul{list-style:none;padding:0;margin-bottom:.35em}
details{margin-top:1.25rem}summary{cursor:pointer;color:var(--mint)}details[open] summary{margin-bottom:1rem}.scroll{overflow:auto}
.graph{padding:.9rem 0 0}svg{width:100%;display:block;overflow:visible}.legend{display:flex;justify-content:center;flex-wrap:wrap;gap:.4rem 1rem;font-size:.85rem}
.metric{gap:1rem;margin:.55rem 0}.metric b{min-width:4em;font-size:1.28rem}
.topspace{margin-top:1.65rem}table{width:100%;border-collapse:collapse;white-space:nowrap;text-align:right}
th,td{padding:.45em .7em;border-bottom:1px solid var(--edge);font-size:.94rem}th{color:var(--dim);font-weight:500}
th:first-child,td:first-child{text-align:left;padding-left:0}td:last-child{color:var(--mint)}.stock{max-width:740px;grid-template-columns:repeat(3,1fr);margin:1rem 0}
footer{padding:1rem 0 2rem;border-top:1px solid var(--edge);display:flex;justify-content:space-between;gap:.8rem}
@media(max-width:950px){
  header{gap:.4rem;flex-wrap:wrap;padding:1rem 0}nav{gap:.85rem}main .opening{grid-template-columns:1fr;gap:1.35rem}
  .intro{display:grid;grid-template-columns:auto 1fr;gap:0 1.8rem;align-items:center}.tag{margin:0}
  .intro h1{grid-column:1;grid-row:2;margin:0}.intro p{grid-row:1/3;grid-column:2}
  .lead{display:none}.stats:not(.stock){grid-template-columns:repeat(2,1fr);gap:.7rem 1rem}
  .cols,.reel{grid-template-columns:1fr;gap:1.4rem}.graph{width:min(100%,610px);margin:auto}
}
@media(max-width:650px){
  body{font-size:.94rem}header{display:block}nav{margin-top:.68rem;gap:.9rem;font-size:.88rem;flex-wrap:wrap}
  header .brand img{width:30px;height:30px}.intro,.gallery{display:block}
  .intro h1{margin:.3rem 0 .6rem}.intro p{font-size:1rem}figcaption{margin-right:0;padding-bottom:0}
  main>section,main .opening{padding:1.6rem 0}.tabs,.gallery .tabs{gap:.1rem 1rem}
  .tabs button{font-size:.89rem}.gallery .tabs{margin-bottom:.65rem}
  #items label{display:block}#items span{display:block;margin-top:.18em}#items li{gap:.75rem}
  .sectionhead{display:block}.sectionhead h2{margin-bottom:.35rem}
  .stats{margin:1rem 0 1.5rem}.stats p{font-size:1.03rem}.stats.stock p{font-size:1rem}
  .bar{gap:.6rem}.bar strong,.bar span{font-size:.85rem}.warn{padding-left:.8rem}
  #list li{font-size:.87rem;gap:.28rem;grid-template-columns:4.2em 1fr auto}
  #list small,#list time{font-size:.77rem}.search{gap:.52rem}.legend{gap:.18rem .7rem}
  footer{flex-wrap:wrap}#economy table th,#economy table td{padding-right:.27em;font-size:.88rem}
}
@media(max-width:360px){.stats p,.stats.stock p{font-size:.9rem}.stats{gap:.75rem}.metric{gap:.75rem}}
@media print{body{background:white!important}body,main *:not(kbd){color:#132437!important}nav,dialog,.lead,.search,#count,#items input{display:none}section,figure{break-inside:avoid}}
"""

SCRIPT = """
'use strict';
for(const group of document.querySelectorAll('.switch')) {
  const controls=Array.from(group.querySelectorAll('.tabs button')),
        panes=Array.from(group.querySelectorAll('.pane'));
  controls.forEach((btn,i)=>btn.addEventListener('click',()=>{
    controls.forEach((b,j)=>b.setAttribute('aria-pressed',String(i===j)));
    panes.forEach((p,j)=>p.hidden=i!==j);
  }));
}
const dlg=document.querySelector('dialog'), shot=dlg.querySelector('img');
for(const btn of document.querySelectorAll('.zoom')) btn.addEventListener('click',()=>{
  const pic=btn.querySelector('img');
  shot.src=pic.src; shot.alt=pic.alt; shot.classList.remove('large');
  dlg.showModal(); dlg.scrollTo(0,0);
});
dlg.querySelector('button').addEventListener('click',()=>dlg.close());
shot.addEventListener('click',()=>shot.classList.toggle('large'));
dlg.addEventListener('click',e=>{if(e.target===dlg)dlg.close()});
const ch=document.querySelector('#items'), result=document.querySelector('#count');
const recount=()=>result.textContent='本次勾选 '+ch.querySelectorAll(':checked').length+' / '+ch.children.length;
ch.addEventListener('change',recount);recount();
const filter=document.querySelector('#find');
if(filter) {
  const list=document.querySelector('#list'), more=document.querySelector('#expand'),
        items=[...list.children], zero=document.querySelector('#empty');
  let expanded=false;
  const update=()=>{
    let match=0;
    const q=filter.value.trim().toLowerCase();
    for(const [idx,li] of items.entries()){
      li.hidden=q?(/^\\d+$/.test(q)?Number(q)!==idx+1:!li.textContent.toLowerCase().includes(q)):
                   (!expanded&&!li.hasAttribute('data-featured'));
      if(!li.hidden) match++;
    }
    list.scrollTop=0;zero.hidden=match>0;more.textContent=q?'清除搜索':expanded?'只看重点':'显示全部';
  };
  filter.addEventListener('input',update);
  more.addEventListener('click',()=>{if(filter.value.trim()) filter.value='';else expanded=!expanded; update()});
  update();
}
"""


def build(out, blind, index, dest):
    icon = Path(__file__).resolve().parents[2] / "game/assets/mark.svg"
    logo = "data:image/svg+xml;base64," + base64.b64encode(icon.read_bytes()).decode("ascii")
    sections = [
        ("check", "上手", checklist()),
        ("tape", "录像", tape(index)),
        ("route", "主线", missions(blind)),
        ("foot", "探索", forage(out / "Forage.json")),
        ("economy", "养成", supply(out / "Supply.json")),
    ]
    nav = "".join(f'<a href="#{key}">{caption}</a>' for key, caption, body in sections if body)
    content = "".join(body for _, _, body in sections)
    body = f"""<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="referrer" content="no-referrer">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'; script-src 'unsafe-inline'">
<title>深渊厨房 · 横穿深渊 | M17 验收</title>
<style>{STYLES}</style>
<header id="home"><div class="brand"><img alt="" src="{logo}">深渊厨房 · 地心美食</div><nav aria-label="页内导航">{nav}</nav></header>
<main><section class="opening"><div class="intro">
<div class="tag">M17　/　游戏验收</div><h1>横穿深渊</h1>
<p>先试井下快捷条、背包和首夜收摊。再看 160 米以下，两条原有主线如何把玩家带向井道两侧。</p>
<a class="lead" href="#check">开始验收　↓</a></div>
{gallery(out)}</section>
{content}</main>
<footer><span>《深渊厨房》M17　·　自动模拟用于比较路线，实际体验请以试玩为准。</span><a href="#home">回到顶部 ↑</a></footer>
<dialog aria-label="查看实机画面"><button>关闭 ×</button><img alt=""></dialog><script>{SCRIPT}</script></html>"""
    dest.write_text(body, encoding="utf-8")
    print(dest, f"{dest.stat().st_size:,} bytes", [caption for _, caption, part in sections if part])
    print("Mission results", blind)
    if index.is_file():
        print("Voyage index", index)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, default=Path("/workspace/output/M17"))
    p.add_argument("--work", type=Path, default=Path("/workspace/scratch/m17"))
    p.add_argument("--blind", type=Path, help="Directory containing paired summary.json and trials.jsonl")
    p.add_argument("--index", type=Path, help="Full voyage index.json")
    p.add_argument("--dest", type=Path, help="Alternative output HTML, e.g. for layout tests")
    args = p.parse_args()
    blind = args.blind or args.work / "blind/final"
    if not args.blind and not (blind / "summary.json").exists():
        blind = args.work / "blind/terminal"
    index = args.index or args.work / "customer/index.json"
    build(args.out, blind, index, args.dest or args.out / "Review.html")
