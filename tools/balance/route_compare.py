"""Compare one or two story_trace runs up to a shared objective and dinner.

python3 tools/balance/route_compare.py old/trace new/trace --out artifacts/routes
The default goal 207 is the railway, the last outing of --chapters --until=7.
Read only the JSON files written by tests/story_trace.gd, not packed replays.
"""
import argparse
import base64
from collections import Counter
from html import escape
import json
from pathlib import Path
from statistics import median

HZ = 60
DEPTHS = [(24, "0–24 m"), (52, "25–52 m"), (100, "53–100 m"), (140, "101–140 m"), (999, "141 m 和更深")]
ORES = ("stone", "ore", "crystal", "chip", "relic")
ORE_NAMES = ("岩板", "铜矿", "蓝晶", "模组", "遗物")
TRACK = ("rope", "bit", "drill", "jet", "mask", "lamp", "armor", "oxygen", "pack", "stove", "hangar")
GEAR = ("绳索", "钻头", "冲击钻", "喷气", "面具", "头灯", "护甲", "氧气", "背包", "炉灶", "机库")
GOALS = {0: "寻矿与采鲜", 26: "镜钳岩蟹", 48: "月白蚌", 58: "逐金鼹王", 72: "毒沼琥珀",
         92: "焚脉傀儡", 115: "焰心果", 144: "断层吞掘者"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def controls(part):
    """Expand runs, ignoring instantaneous commands at the same physics tick."""
    result = Counter()
    ticks = part["ticks"]
    events = [(t, op, data) for t, op, data in part["events"] if op in ("d", "recall")]
    require(events and events[0][0] == 0, "Missing first dive controls")
    for i, (t, op, data) in enumerate(events):
        stop = events[i+1][0] if i+1 < len(events) else ticks
        require(0 <= t < stop <= ticks, "Invalid or duplicate motion tick")
        if op == "recall":
            require(t+1 == stop, "Missing recall frames")
            continue
        count = stop - t
        result["active"] += count
        if data[0]:
            result["steer"] += count
        if data[3] or data[4]:
            result["drill"] += count
            if not data[0] and abs(data[3]) < .001 and data[4] > 0:
                result["straight"] += count
        if data[5] or data[6]:
            result["attack"] += count
    require(result["active"] > 0, "No playable dive ticks")
    return result


def survey(start, end):
    """Use the mounted field only. District fields have different dimensions."""
    w0, w1 = start["world"], end["world"]
    require(w0["district"] == w1["district"], "District changed before banking")
    before, after = (base64.b64decode(w.get("seen", ""), validate=True) for w in (w0, w1))
    # caverns.setup places the gate 24 cells above the bottom of a continent.
    width, remainder = divmod(len(after), w1["gate_y"] + 25)
    require(width > 97 and width % 2 and not remainder, "Unexpected chart shape")
    if not before:
        before = bytes(len(after))
    require(len(before) == len(after), "Chart resized during a dive")
    shaft = width // 2 + start["site_x"]
    newly_seen = [pos for pos in range(width, len(after)) if after[pos] and not before[pos]]
    # Retain compact horizontal runs for a hoverable map of first sightings.
    spans = []
    if not w0["district"]:
        for pos in newly_seen:
            y, x = divmod(pos, width)
            if spans and spans[-1][0] == y and spans[-1][1] + spans[-1][2] == x:
                spans[-1][2] += 1
            else:
                spans.append([y, x, 1])
    # Farther than a direct shaft can illuminate at maximum headlamp level.
    # Room lighting, monsters and blasts can contribute to these counts.
    return dict(seen=len(newly_seen), spans=spans, size=[width, len(after)//width],
                remote=sum(abs(pos % width - shaft) >= 16 for pos in newly_seen))


def dive(part, bank):
    start, end = part["state"], bank["state"]
    extra = part["extra"]
    receipt = end["debrief"]
    require(end["phase"] == "base" and start["day"] == end["day"]
            and receipt.get("dead") is False and receipt["haul"] == extra["haul"]
            and receipt["depth"] == extra["depth"], f"Missing or mismatched return on day {start['day']}")
    row = dict(day=start["day"], goal=extra["goal"], title=GOALS.get(extra["goal"], part["title"]),
               shaft=start["site_x"], district=start["world"]["district"],
               depth=extra["depth"], haul=extra["haul"])
    for key in ("kills", "mined"):
        row[key] = end["stats"].get(key, 0) - start["stats"].get(key, 0)
        require(row[key] >= 0, "Stats moved backwards")
    row["discoveries"] = len(end.get("discoveries", {}).keys() - start.get("discoveries", {}).keys())
    old = start["world"]["atlas"].get("assays", {})
    new = end["world"]["atlas"].get("assays", {})
    row["assays"] = {k: v for k, v in new.items() if k not in old}
    row.update(survey(start, end))
    row.update(controls(part))
    return row


def ratio(num, den):
    return round(100 * num / den, 2) if den else None


def summarize(rows):
    total = Counter()
    haul = Counter()
    for row in rows:
        for field in ("active", "steer", "attack", "straight", "drill", "seen", "remote",
                      "kills", "mined", "discoveries"):
            total[field] += row.get(field, 0)
        total["samples"] += len(row["assays"])
        haul.update(row["haul"])
    return dict(total, dives=len(rows), haul=dict(haul), seconds=round(total["active"]/HZ, 2),
                lateral_pct=ratio(total["steer"], total["active"]),
                straight_pct=ratio(total["straight"], total["drill"]),
                median_lateral_pct=round(median(100*r.get("steer", 0)/r["active"] for r in rows), 2),
                no_lateral=sum(not r.get("steer", 0) for r in rows),
                seen_per_dive=round(total["seen"]/len(rows), 1))


def collect(source, goal):
    rows, purchases, upgrades, repairs = [], Counter(), {}, []
    seed = geology = None
    earned = services = invoices = 0
    pending = None
    reached = False
    for index, file in enumerate(sorted(source.glob("*.json"))):
        require(file.name.startswith(f"{index:04d}-"), f"Gap at {file.name}")
        part = json.loads(file.read_text(encoding="utf-8"))
        phase, s, extra = part["phase"], part["state"], part["extra"]
        if index == 0:
            require(phase == "intro" and s["day"] == 1, "Expected a new story")
            seed = s["seed_id"]
            geology = s["world"]["continent"].get("relief")
            require(isinstance(seed, int) and (geology is None or isinstance(geology, int)), "Invalid seeds")
        require(s["mode"] == "story" and s["seed_id"] == seed, "Mixed campaigns")
        if pending is not None:
            rows.append(dive(pending, part))
            pending = None
        if phase == "dive":
            require(s["day"] == len(rows)+1 == services+1, "Expected one dive per day")
            pending = part
        elif phase == "dinner":
            require(len(rows) == s["day"] == services+1, "Missing outing before dinner")
            earned += extra["report"]["earned"]
            services += 1
            if rows[-1]["goal"] == goal:
                reached = True
                break
        elif phase == "base":
            action = extra.get("action")
            if action == "buy":
                item, count = extra["args"]
                purchases[item] += count
                invoices += 1
            elif action == "upgrade":
                upgrades.setdefault(extra["args"][0], []).append(s["day"])
            elif action == "repair":
                repairs.append(s["day"])
    require(reached, f"{source} does not contain a completed goal {goal} and dinner")
    bands = {}
    lo = 0
    for hi, label in DEPTHS:
        members = [r for r in rows if lo <= r["depth"] <= hi]
        if members:
            bands[label] = summarize(members)
        lo = hi+1
    total = summarize(rows)
    total.update(earned=earned, purchases=dict(purchases), invoices=invoices,
                 supply_dives=sum(r["goal"] == 0 for r in rows),
                 minerals_bought=sum(purchases[k] for k in ORES),
                 upgrades=upgrades, repairs=repairs, dishes_served=s["stats"].get("served", 0) + extra["report"]["served"])
    # An extra foraging day can inflate totals even when objectives are unchanged.
    objectives = [row for row in rows if row["goal"] != 0]
    return dict(seed=seed, relief=geology, total=total, bands=bands, outings=rows,
                objectives=summarize(objectives) if objectives else None)


def print_summary(data):
    for name, run in data.items():
        print(name, "seed", run["seed"], "relief", run["relief"])
        print(json.dumps(run["total"], ensure_ascii=False))
        for label, band in run["bands"].items():
            print(label, "dives", band["dives"], "lateral %", band["lateral_pct"],
                  "straight drilling %", band["straight_pct"], "seen", band["seen"], "far", band["remote"])


def landing_map(run):
    """Cells observed for the first time in each dive, referenced to their map."""
    visits = [row for row in run["outings"] if row["district"] == 0]
    if not visits:
        return ""
    width, height = visits[0]["size"]
    paths = []
    for row in visits:
        require(row["size"] == [width, height], "Landing slope resized")
        title = escape(f'第 {row["day"]} 天 · {row["title"]} · 新探明 {row["seen"]} 格')
        d = "".join(f"M{x} {y}h{n}v1h-{n}z" for y, x, n in row["spans"])
        color = "#6cb4c1" if row["day"] % 2 else "#a4eed7"
        paths.append(f'<path fill="{color}" d="{d}"><title>{title}</title></path>')
    return (f'<svg viewBox="0 0 {width} {height}" aria-label="着陆坡已探明区域">'
            + "".join(paths) + '</svg>')


def html(data):
    runs = list(data.values())
    goal = escape(runs[0]["outings"][-1]["title"])
    names = ["原版", "新版"] if len(runs) == 2 else ["实测"]
    cards = "".join(
        f'<section><small>{name} · 行星 {run["seed"]} · 地貌 {run["relief"] or "固定"}</small>'
        f'<h2>{run["total"]["dives"]} 次下潜 · {run["total"]["seconds"]:.1f} 秒</h2>'
        f'横向输入 {run["total"]["lateral_pct"]}%　新探明 {run["total"]["seen"]:,} 格'
        + landing_map(run) + '</section>'
        for name, run in zip(names, runs))

    def table(headers, rows):
        cols = "".join(f"<th>{escape(label)}</th>" for label in headers)
        body = "".join("<tr>" + "".join(f"<td>{escape(str(v))}</td>" for v in row) + "</tr>"
                       for row in rows)
        return f"<div><table><thead><tr>{cols}</tr></thead><tbody>{body}</tbody></table></div>"

    summary = table(["整段航程", *names],
        [[title, *(run["total"][key] for run in runs)] for key, title in [
            ("supply_dives", "专门采集补给的下潜次数"),
            ("no_lateral", "全程无横移输入的下潜次数"), ("median_lateral_pct", "每潜横移占比中位数 %"),
            ("straight_pct", "钻掘时仅向下输入 %"), ("seen_per_dive", "平均新探明格数"),
            ("remote", "距井轴 16 格及以外新探明格数"), ("mined", "采掘计数"), ("kills", "击杀数"),
            ("samples", "入库的不同生境矿样"), ("minerals_bought", "地表采购的矿材件数"), ("earned", "晚市收入"), ("dishes_served", "服务人数")]])
    matched = ""
    ids = [[row["goal"] for row in run["outings"] if row["goal"]] for run in runs]
    if len(ids) == 2 and ids[0] == ids[1] and ids[0]:
        matched = f"<h2>剔除补给日，共同的 {len(ids[0])} 次任务下潜</h2>"
        matched += table(["同序任务", *names],
            [[label, *(r["objectives"][key] for r in runs)] for key, label in [
                ("no_lateral", "全程无横移输入的下潜次数"), ("lateral_pct", "横移时间占比 %"),
                ("seen", "新探明格数"), ("remote", "距井轴 16 格及以外新探明格数"),
                ("kills", "击杀数"), ("seconds", "操作时长（秒）")]])
    depths = table(["最深处", "版本", "下潜", "横移 %", "直挖 %", "新探明", "远处", "击杀", "矿样", "铜矿", "蓝晶", "模组"],
        [[label, name, b["dives"], b["lateral_pct"], b["straight_pct"], b["seen"], b["remote"], b["kills"], b["samples"],
          *(b["haul"].get(k, 0) for k in ("ore", "crystal", "chip"))]
         for _, label in DEPTHS for name, run in zip(names, runs) if (b := run["bands"].get(label))])
    growth = table(["项目", *names], [[label, *(" · ".join(map(str, r["total"]["upgrades"].get(item, []))) or "—"
                                               for r in runs)] for label, item in zip(GEAR, TRACK)] +
                   [["修船", *(" · ".join(map(str, r["total"]["repairs"])) or "—" for r in runs)]])
    trade = table(["矿材", "来源", *names],
                  [[label, source, *(r["total"][key].get(item, 0) for r in runs)]
                   for item, label in zip(ORES, ORE_NAMES)
                   for key, source in [("haul", "下潜入库"), ("purchases", "地表采购")]])
    details = ""
    for name, run in zip(names, runs):
        detail = table(["天", "任务", "矿区", "井位", "深度", "横移 %", "探明", "击杀", "秒"],
                       [[r["day"], r["title"], r["district"], r["shaft"], r["depth"],
                         ratio(r.get("steer", 0), r["active"]), r["seen"], r["kills"], round(r["active"]/HZ, 1)]
                        for r in run["outings"]])
        details += f"<details><summary>{name} · 逐日记录</summary>{detail}</details>"
    return f"""<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>深渊厨房 · 航线实测</title><style>
body{{margin:0 auto;padding:4vw;max-width:980px;background:#091927;color:#e1eef2;
font:16px/1.65 system-ui,sans-serif;font-variant-numeric:tabular-nums}}
small,summary{{color:#ffce86}}section{{flex:1 1 300px;padding:14px 0;border-top:2px solid #487082}}
svg{{display:block;width:100%;background:#050f1b;margin-top:14px;shape-rendering:crispEdges}}path:hover{{fill:#ffcc74}}
h2{{margin:1em 0 .4em;color:#91e1d5;font-size:21px}}section h2{{margin:.25em 0}}
header{{display:flex;gap:24px;flex-wrap:wrap}}div{{overflow:auto}}
table{{width:100%;border-collapse:collapse;white-space:nowrap}}td,th{{text-align:right;padding:8px 10px;border-bottom:1px solid #244154}}
td:first-child,th:first-child{{text-align:left}}th,p{{font-size:14px;color:#b4cad5}}
tbody tr:hover{{background:#12394b}}summary{{cursor:pointer;padding:12px 0}}</style>
<small>深渊厨房　·　自动驾驶实测　/　截至「{goal}」当日晚市</small>
<h1>下潜时，横向输入占多少时间？</h1><header>{cards}</header>
<p>地图只显示起始矿区「着陆坡」。青蓝色和薄荷色区分奇偶日首次探明的区域，鼠标悬停可查看某次下潜。
统计按全部矿区合计。每秒还原 60 个操作时刻。横移按持续左右输入的时间计算，直挖按钻掘期间未按左右键且钻头垂直朝下的输入计算。
排除收绳返航、整备、营业和过场。输入包含战斗走位，也可能被岩石阻挡。该计时不代表真人通关时长。</p>
{summary}{matched}<h2>按单次下潜的最深处归组</h2>
<p>新探明格数由下潜前后同一矿区的地图记忆相减得到，排除地表。远处指距本次井轴至少 16 格，照明和战场也会影响可见面积。
铜矿、蓝晶和模组记录本次背包入库数量，包含沿途较浅处的收获。采购只统计地表材料交易，矿材含岩板、铜矿、蓝晶、模组和遗物。</p>
{depths}<h2>矿材入库与采购</h2>{trade}
<p>按件计数。任务结算和矿样奖励直接进入仓库，单独入账，不计入下潜背包。</p>
<h2>升级和修船发生在第几天</h2>{growth}
<h2>下潜明细</h2>{details}</html>"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path, nargs="?")
    parser.add_argument("--goal", type=int, default=207, help="Last story objective, inclusive")
    parser.add_argument("--out", type=Path, help="Write route_compare.json and route_compare.html in this folder")
    args = parser.parse_args()
    data = {"before": collect(args.before, args.goal)}
    if args.after:
        data["after"] = collect(args.after, args.goal)
        require(data["before"]["seed"] == data["after"]["seed"], "Different planet seeds")
    print_summary(data)
    if args.out:
        args.out.mkdir(parents=True, exist_ok=True)
        (args.out/"route_compare.html").write_text(html(data), encoding="utf-8")
        # Skip the SVG-only geometry in the portable numeric report.
        for run in data.values():
            for row in run["outings"]:
                del row["spans"]
        (args.out/"route_compare.json").write_text(json.dumps(data, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")


if __name__ == "__main__":
    main()
