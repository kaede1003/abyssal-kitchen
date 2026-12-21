"""Reconcile the story portions of the M16/M17 review recordings.

Generate the game-derived quote sheet and validated M16 checkpoints first:
  godot --headless tests/supply17.tscn -- --supply-out=$OUT --market=$M16/market
  python3 tools/balance/supply17.py --quotes $OUT/quotes.json --reports $OLD_REPORTS \
      --m16 $M16 --m17 $M17 --out $OUT
Each campaign directory contains joined/*.json and field/ledger.json.
Without --m17 only the historical run and fixed-choice comparisons are printed.
No inventory data or log is read during pilot control.
"""
import argparse
import json
from collections import defaultdict
from itertools import pairwise
from pathlib import Path

ITEMS = ("crystal", "chip", "relic")
INCOME = ("haul", "guards", "assays", "cores", "inlays", "chapters", "districts", "reports")
COSTS = ("equipment", "ship", "reef", "rig", "boost")
LABELS = ("背包净拾取", "野外守卫", "矿样", "横向岩芯", "镶片", "主线章节", "地区餐厅", "委托",
          "常规装备与餐厅", "飞船修复", "礁区枪械", "永久改装", "单次过载")


class Amount(tuple):
    """Signed [crystal, chip, relic]. Keep deficits instead of flooring at zero."""
    def __new__(cls, data=(0, 0, 0)):
        if isinstance(data, dict):
            data = [data.get(k, 0) for k in ITEMS]
        return super().__new__(cls, data)

    def __add__(self, other):
        return Amount(a+b for a, b in zip(self, other, strict=True))

    def __sub__(self, other):
        return Amount(a-b for a, b in zip(self, other, strict=True))

    def __str__(self):
        return "/".join(map(str, self))


def check(ok, message):
    if not ok:
        raise ValueError(message)


def read(path):
    return json.loads(path.read_bytes())


def checkpoints(data, tag, path):
    """Reprice only the choices already made at each checkpoint. No new rewards."""
    report = read(path)
    report = report.get("M16", report)
    offers = {r["offer"]: r for r in report["offers"]}
    check(len(offers) == len(report["offers"]) and report["complete"], f"{tag} history")
    check(not any(Amount(report["bought"])), f"{tag} bought restricted materials")
    rows = []
    for save in data[tag]:
        old, new = Amount(), Amount()
        for key, choice in save["paid"].items():
            check(choice == "gear" and offers[key]["day"] <= save["day"], f"{tag} {key}")
            check(data["offers"][key]["old"] == offers[key]["chosen"], f"{tag} quote drift {key}")
            old += Amount(offers[key]["chosen"])
            new += Amount(data["offers"][key]["new"])
        stock = Amount(save["stock"])
        rows.append(dict(day=save["day"], seed=save["seed"], digest=save["digest"],
                         paid=list(save["paid"]), old=old, new=new, stock=stock,
                         projected=stock-old+new, without_reports=stock-old))
    check(len(rows) == 5 and rows[-1]["old"] == Amount(report["reports"]), f"{tag} repayments")
    check(len(rows[-1]["paid"]) == len(offers), f"{tag} missing payments")
    return {"bag": Amount(report["mined"]), "stages": rows}


def trace(root):
    """Stream adjacent boundaries. Stop before the stock is carried to another planet."""
    for index, path in enumerate(sorted((root / "joined").glob("*.json"))):
        check(int(path.name.split("-")[0]) == index, f"missing segment before {path.name}")
        row = read(path)
        if row["state"]["mode"] != "story":
            break
        yield row


def fresh(a, b, key):
    prev, cur = a.get(key, {}), b.get(key, {})
    check(prev.keys() <= cur.keys(), f"missing {key} receipts")
    return [(int(k), v) for k, v in cur.items() if k not in prev]


def grants(book, prev, cur):
    """Once-per-planet receipts. These are banked separately from the diver's bag."""
    for key in ("cores", "inlays", "assays", "chapters", "wilds", "reef"):
        for n, row in fresh(prev, cur, key):
            value = book[key][n]
            if key in ("chapters", "reef"):
                value = value[row["choice"]]
            elif key == "assays":
                value = {value: 1}
            yield "chapters" if key in ("wilds", "reef") else key, Amount(value)
    convoy = cur.get("convoy", {})
    if convoy.get("paid") and not prev.get("convoy", {}).get("paid"):
        yield "chapters", Amount(book["convoy"][convoy["steps"][0]])
    for area, stars in cur["stars"].items():
        if prev["stars"].get(area, 0) < 2 <= stars:
            yield "districts", Amount({"chip": 2})


def ledger(data, root, modern):
    evidence = defaultdict(list)
    for g in read(root / "field/ledger.json"):
        evidence[g["day"]].append(g["id"])
    schedule, book = data["guards"], data["yields"]
    totals = defaultdict(Amount)
    entries, cores, seen = [], {}, []
    samples, claims = {}, []
    report_gap = Amount()
    stock, dives, last = Amount(), 0, None
    for seq, (row, nxt) in enumerate(pairwise(trace(root))):
        s, t = row["state"], nxt["state"]
        a, b = s["world"]["atlas"], t["world"]["atlas"]
        action = row["extra"].get("action", row["phase"])
        where = f"{root.name} #{seq} D{s['day']} {action}"
        check(bool(a.get("crosscut")) == modern and stock == Amount(s["stock"]), where)
        lines = defaultdict(Amount)
        if action == "dive":
            dives += 1
            haul = row["extra"]["haul"]
            check(haul == t["debrief"]["haul"] and not t["debrief"]["dead"], where+" debrief")
            expected = evidence.pop(s["day"], [])
            if modern:
                old = a.get("field_guardians", {})
                added = [k for k in b.get("field_guardians", {}) if k not in old]
                check(set(expected) <= set(old) | set(added), where+" missing guardian")
                expected = added
            for key in expected:
                lines["guards"] += Amount(schedule["new"][len(seen)] if modern else schedule["old"])
                seen.append(key)
            # Never count a field boss a second time as extracted ore.
            lines["haul"] = Amount(haul)-lines["guards"]
            check(min(lines["haul"]) >= 0, where+" overflow needs a separate cache receipt")
        for key, amount in grants(book, a, b):
            lines[key] += amount
        for band, depth in fresh(a, b, "cores"):
            cores[band] = {"day": s["day"], "depth": depth}
        for key, choice in t.get("commissions", {}).items():
            if key in s.get("commissions", {}) or choice != "gear":
                continue
            if key.startswith("hunt/") and key[5:] in a.get("wreckage", {}):
                # Unfitted ship debris replaces the supply bundle.
                part = dict(ram="servo", bell="gyro", moth="igniter")[key[5:]]
                if t["stock"][part] > s["stock"][part]:
                    continue
            lines["reports"] += Amount(data["offers"][key]["new" if modern else "old"])
            claims.append(key)
        if action == "rig":
            item, charge = row["extra"]["args"]
            rig = t["deep_rig"]
            if charge:
                check(rig["charge"] == int(item), where+" overdrive")
                lines["boost"] = Amount(book["boost"])
            else:
                check(s.get("deep_rig", {}).get(item, 0)+1 == rig[item], where+" rig rank")
                lines["rig"] = Amount(book["rig"][int(item)][rig[item]-1])
        # The reef weapon may be fitted between the dinner and next base segment.
        bits = t.get("reef_arm", {}).get("built", 0) & ~s.get("reef_arm", {}).get("built", 0)
        if bits:
            lines["reef"] = Amount((2*(bits & 3).bit_count(), (bits & 12).bit_count(), 0))
        expected = stock + sum((lines[k] for k in INCOME), Amount()) - sum((lines[k] for k in COSTS), Amount())
        actual = Amount(t["stock"])
        if action in ("upgrade", "repair"):
            check(min(expected-actual) >= 0, where+" unexpected grant")
            lines["ship" if action == "repair" else "equipment"] = expected-actual
        else:
            check(expected == actual, f"{where} expected {expected}, got {actual}")
        stock = actual
        for key, amount in lines.items():
            totals[key] += amount
        # Fixed spending order, excluding report materials. Later hauls
        # cannot retroactively fund a missing item on an earlier morning.
        shortage = totals["reports"] - stock
        report_gap = Amount(max(x, y) for x, y in zip(report_gap, shortage))
        if action == "dive":
            for depth in (40, 80, 100, 120, 140, 160, 180):
                if depth not in samples and t["debrief"]["depth"] >= depth:
                    samples[depth] = {"day": s["day"], "stock": stock, "reports": totals["reports"]}
        if any(any(v) for v in lines.values()) or action == "dive":
            entries.append({"part": seq, "day": s["day"], "action": action,
                            "lines": {k: v for k, v in lines.items() if any(v)}, "stock": stock})
        last = nxt
    check(last and last["phase"] == "credits" and not evidence, f"{root} incomplete story")
    check(len(set(seen)) >= 15, f"{root} missing guardian evidence")
    earned = sum((totals[k] for k in INCOME), Amount())
    spent = sum((totals[k] for k in COSTS), Amount())
    check(earned-spent == stock, f"{root} residual")
    old_quotes = sum((Amount(data["offers"][key]["old"]) for key in claims), Amount())
    return dict(seed=last["state"]["world"]["continent"]["relief"], dives=dives, earned=earned,
                spent=spent, stock=stock, totals=totals, guards=seen, cores=cores, samples=samples,
                orders=claims, old_quotes=old_quotes, without_orders_gap=report_gap, entries=entries)


def document(result):
    runs = result["story"]
    columns = "|".join(runs)
    bars = "|:--|" + "--:|"*len(runs)
    rows = [
        "# 稀有材料收支核对",
        "",
        "每组三个数字依次为蓝晶、模组、遗物，单位为件。各路线都使用地质种子 42。"
        "这里核对的是验收录像和旧存档，未将脚本操作计入盲探测试。",
        "",
        "## 从开局到片尾",
        "",
        "逐段读取相邻库存，按实收背包、守卫战报、已兑现的地图记录和升级动作核对。"
        "背包净拾取含矿物、遗迹和生物掉落，已扣除单列的野外守卫奖励。岩芯只在活着返航、首次存入该深度层时入账。",
        "",
        f"|项目|{columns}|", bars,
    ]
    for name, key in zip(LABELS, INCOME + COSTS):
        rows.append(f"|{name}|" + "|".join(str(run["totals"][key]) for run in runs.values()) + "|")
    for name, key in [("累计收入", "earned"), ("累计支出", "spent"), ("片尾库存", "stock"), ("下潜次数", "dives")]:
        rows.append(f"|**{name}**|" + "|".join(str(run[key]) for run in runs.values()) + "|")
    if "M17" in runs:
        new = runs["M17"]
        installments = [entry for entry in new["entries"] if "rig" in entry["lines"]]
        charges = [entry for entry in new["entries"] if "boost" in entry["lines"]]
        gross = new["stock"] + new["totals"]["rig"] + new["totals"]["boost"]
        rows += ["", f"M17 实收 {len(new['cores'])} 层岩芯，永久改装 {len(installments)} 次，过载 {len(charges)} 次。"
                  f"仅将改装和过载成本加回，账面结余为 {gross}。没有重演缺少这些装备的战斗。",
                  "", f"同一批 {len(new['orders'])} 份委托物资，旧报价合计 {new['old_quotes']}，"
                  f"本次实领 {new['totals']['reports']}。若改收现金且不改变消费时点，各项最大缺口为 "
                  f"{new['without_orders_gap']}。额外采集可以补缺，商店无法补货。",
                  "", "## 首次达到各深度的返航库存", "",
                  "每格依次列出游戏日和返航入库后的库存。两次录像的行动顺序不同，片尾差额同时受选路和配装影响。",
                  "", f"|深度|{columns}|", bars]
        for depth in sorted(set().union(*(s["samples"] for s in runs.values()))):
            cells = []
            for run in runs.values():
                sample = run["samples"].get(depth)
                cells.append(f"第 {sample['day']} 天 · {sample['stock']}" if sample else "—")
            rows.append(f"|{depth} 米|" + "|".join(cells) + "|")
    rows += [
        "",
        "## 单独检验委托依赖",
        "",
        f"按全部 {result['offer_count']} 份常规物资报价相加，旧版为 {result['old_ceiling']}，"
        f"新版为 {result['new_ceiling']}。这是报价上限，选择星币或坠船残骸都会减少实际所得。",
        "",
        "下表只替换旧档实际选择的委托物资，保留原本的拾取、其他赠品和消费。"
        "负数表示照旧路线走到该节点前，至少还要另找多少材料。未计入新版的岩芯、改装、额外采矿或后续选项变化。",
        "",
        "|旧存档|日期|物资单数|旧委托累计|新报价累计|旧库存|只换报价后|",
        "|:--|--:|--:|--:|--:|--:|--:|",
    ]
    for mode, run in result["fixed_orders"].items():
        for row in run["stages"]:
            rows.append(f"|{mode}|{row['day']}|{len(row['paid'])}|{row['old']}|{row['new']}|"
                        f"{row['stock']}|{row['projected']}|")
    rows += ["", "两条旧路线分别选取五个清晨存档，每个节点先验证存档摘要，再按已领取的委托清单重新报价。"
             "它们与长线录像属于不同存档，不合并求和。"]
    return "\n".join(rows)+"\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("quotes", "reports", "m16", "m17", "out"):
        parser.add_argument("--"+arg, type=Path, required=arg != "m17")
    args = parser.parse_args()
    data = read(args.quotes)
    offers = data["offers"].values()
    result = {"items": ITEMS, "offer_count": len(offers),
              "old_ceiling": sum((Amount(x["old"]) for x in offers), Amount()),
              "new_ceiling": sum((Amount(x["new"]) for x in offers), Amount()),
              "fixed_orders": {"野外": checkpoints(data, "base", args.reports/"FieldContracts.json"),
                               "厨房": checkpoints(data, "alt", args.reports/"KitchenComparison.json")},
              "story": {"M16": ledger(data, args.m16, False)}}
    if args.m17:
        result["story"]["M17"] = ledger(data, args.m17, True)
    for run in result["fixed_orders"].values():
        check(all(s["seed"] == 42 for s in run["stages"]), "unexpected checkpoint seed")
    for version, run in result["story"].items():
        check(run["seed"] == 42, "unexpected trace seed")
        print(version, run["dives"], "dives", run["earned"], "-", run["spent"], "=", run["stock"])
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out/"Supply.json").write_text(json.dumps(result, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    (args.out/"Supply.md").write_text(document(result), encoding="utf-8")


if __name__ == "__main__":
    main()
