"""Paired analysis of M16/M17 in-game cue-only mission runs, including losses."""
from __future__ import annotations

import argparse
import csv
import json
from collections import Counter
from itertools import product
from pathlib import Path
from statistics import median

SEEDS = (107, 923, 3793, 7617)
GOALS = {206: "双月星盘", 207: "余烬列车", 208: "昨日的餐桌", 181: "最后的领航员", 126: "盲区"}


def load_trials(files, partial=False):
    trials = {}
    for filename in files:
        for line in filename.read_text(encoding="utf-8").splitlines():
            t = json.loads(line)
            key = (t["goal"], t["relief"], t["version"])
            if key in trials:
                raise ValueError(f"duplicate trial {key} in {filename}")
            if not t["valid"] or not t["source"] or sum(r["frames"] for r in t["bands"]) != t["frames"]:
                raise ValueError(f"invalid trial {key} in {filename}")
            if any(not (0 <= r["new"] <= r["area"] - r["prior"]
                        and 0 <= r["straight"] <= r["dig"] <= r["frames"]) for r in t["bands"]):
                raise ValueError(f"invalid meter {key} in {filename}")
            if t["status"] == "done" and not t["receipt"]:
                t["status"] = "missing bank receipt"
            trials[key] = t
    if not partial:
        required = set(product(GOALS, SEEDS, (16, 17)))
        if trials.keys() != required:
            raise ValueError(f"missing {sorted(required - trials.keys())}, extra {sorted(trials.keys() - required)}")
    for (goal, seed, _), t in trials.items():
        for version in (16, 17):
            pair = trials.get((goal, seed, version))
            if pair and (pair["source"] != t["source"] or [r["area"] for r in pair["bands"]] != [r["area"] for r in t["bands"]]):
                raise ValueError(f"unmatched starting state or chart dimensions in {goal}/{seed}")
    return [trials[key] for key in sorted(trials)]


def ratio(n, d):
    return round(100 * n / d, 3) if d else None


def bucket(trials, low, high):
    """Aggregate by count, not a mean of per-run percentages. Zero visits count."""
    rows = [row for t in trials for row in t["bands"] if low <= row["start"] < high]
    if not rows:
        return {}
    values = {key: sum(r[key] for r in rows) for key in ("dig", "straight", "new", "prior", "area", "frames", "active", "walk")}
    return dict(
        count=len(trials),
        visited=sum(any(low <= r["start"] < high and r["frames"] for r in t["bands"]) for t in trials),
        straight_pct=ratio(values["straight"], values["dig"]),
        coverage_pct=ratio(values["new"], values["area"]),
        span_median=round(median(max((r["span"] for r in t["bands"] if low <= r["start"] < high), default=0) for t in trials), 2),
        **values,
    )


def aggregate(trials):
    if not trials:
        return {}
    buckets = {str(start + 1): bucket(trials, start, start + 20) for start in range(0, 200, 20)}
    for key, low in (("all", 0), ("101+", 100), ("161+", 160)):
        buckets[key] = bucket(trials, low, 1000)
    loot = Counter()
    for t in trials:
        if t["returned"]:
            loot.update(t["bag"])
    return dict(
        count=len(trials),
        success=sum(t["receipt"] for t in trials),
        returned=sum(t["returned"] for t in trials),
        statuses=Counter(t["status"] for t in trials),
        damage=round(sum(t["damage"] for t in trials), 1),
        drain=round(sum(t["drain"] for t in trials), 1),
        med=sum(t["med"] for t in trials),
        air=sum(t["air"] for t in trials),
        seconds=round(sum(t["frames"] for t in trials) / 60, 2),
        bag=loot,
        bands=buckets,
    )


def report(trials, root, repeat=None):
    root.mkdir(parents=True, exist_ok=True)
    summary = {}
    paired = {k: {v for v in (16, 17) if any(t["goal"] == k[0] and t["relief"] == k[1] and t["version"] == v and t["receipt"]
                                             for t in trials)} for k in product(GOALS, SEEDS)}
    groups = {"all": GOALS, "terminal": (208, 181), "stations": (206, 207), **{str(g): (g,) for g in GOALS}}
    for label, goals in groups.items():
        group = [t for t in trials if t["goal"] in goals]
        summary[label] = {str(v): aggregate([t for t in group if t["version"] == v]) for v in (16, 17)}
        matched = [t for t in group if paired.get((t["goal"], t["relief"])) == {16, 17}]
        summary["matched." + label] = {str(v): aggregate([t for t in matched if t["version"] == v]) for v in (16, 17)}
    with (root / "seeds.csv").open("w", encoding="utf-8-sig", newline="") as f:
        out = csv.writer(f)
        out.writerow(["地质编号", "考察组", "版本", "回执", "尝试", "直挖输入帧", "钻掘输入帧", "直挖%",
                      "新增已见", "区域总格", "新增覆盖%", "分段峰值跨度中位米", "模拟总秒", "耐久损耗", "氧气损耗"])
        for seed in SEEDS:
            for label, key, start in (("终章自161米起", "terminal", 160), ("星盘与列车自101米起", "stations", 100),
                                      ("盲区自101米起", "126", 100)):
                for version in (16, 17):
                    ts = [t for t in trials if t["goal"] in groups[key] and t["relief"] == seed and t["version"] == version]
                    if not ts:
                        continue
                    b = bucket(ts, start, 1000)
                    out.writerow([seed, label, "M" + str(version), sum(t["receipt"] for t in ts), len(ts), b["straight"], b["dig"],
                                  b["straight_pct"], b["new"], b["area"], b["coverage_pct"], b["span_median"],
                                  round(sum(t["frames"] for t in ts) / 60, 2), round(sum(t["damage"] for t in ts), 1),
                                  round(sum(t["drain"] for t in ts), 1)])
    (root / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    (root / "trials.jsonl").write_text("".join(json.dumps(t, ensure_ascii=False) + "\n" for t in trials), encoding="utf-8")
    with (root / "trials.csv").open("w", encoding="utf-8-sig", newline="") as f, (root / "bands.csv").open("w", encoding="utf-8-sig", newline="") as g:
        runs, bands = csv.writer(f), csv.writer(g)
        headers = ["任务", "地质编号", "版本"]
        runs.writerow(headers + ["开始日", "激活帧", "模拟秒", "最深米", "状态", "安全返航", "有效回执", "耐久净损耗累计", "氧气净损耗累计", "修复包净用量", "氧气瓶净用量", "末帧背包", "原始片段SHA256"])
        bands.writerow(headers + ["HUD起深米", "HUD止深米", "起始已见", "新增已见", "区域总格", "新增覆盖%", "横向跨度米", "横向行程米", "直挖输入帧", "钻掘输入帧", "直挖%", "行动帧", "原任务激活后帧"])
        for t in trials:
            ids = [GOALS[t["goal"]], t["relief"], "M" + str(t["version"])]
            runs.writerow(ids + [t["day"], t["activation"], round(t["frames"] / 60, 2), t["deepest"], t["status"], t["returned"],
                                  t["receipt"], round(t["damage"], 2), round(t["drain"], 2), t["med"], t["air"],
                                  json.dumps(t["bag"], ensure_ascii=False), t["source"]])
            for r in t["bands"]:
                bands.writerow(ids + [r["start"] + 1, r["end"] + 1, r["prior"], r["new"], r["area"], ratio(r["new"], r["area"]),
                                      round(r["span"], 2), round(r["walk"], 2), r["straight"], r["dig"], ratio(r["straight"], r["dig"]),
                                      r["frames"], r["active"]])
    # Offline, no network dependencies. Display only post-run observations.
    page = Path(__file__).with_name("chart.html").read_text(encoding="utf-8")
    text = json.dumps(trials, ensure_ascii=False, separators=(",", ":")).replace("<", r"\u003c")
    page = page.replace("@@TRIALS@@", text).replace("@@GOALS@@", json.dumps(GOALS, ensure_ascii=False))
    note = ""
    if repeat is not None:
        identical = sum(not r["changed"] for r in repeat)
        note = f"终章已按发布版本同策略重测，{identical} / 8 趟记录与初测逐项一致，此页采用复核值。"
    page = page.replace("@@FROZEN@@", note)
    (root / "Blind.html").write_text(page, encoding="utf-8")
    for key, rows in summary.items():
        for version, stats in rows.items():
            if not stats:
                continue
            print(key, version, f'{stats["success"]}/{stats["count"]}', "active s", stats["seconds"],
                  "101+ straight %", stats["bands"]["101+"].get("straight_pct"),
                  "161+ coverage %", stats["bands"]["161+"].get("coverage_pct"),
                  "161+ median peak width", stats["bands"]["161+"].get("span_median"))


def check_frozen(trials, repeated):
    """Keep the first measurement immutable. Prefer final terminal controls if their outcomes differ."""
    keys = set(product((208, 181), SEEDS))
    before = {(t["goal"], t["relief"]): t for t in trials if t["goal"] in (208, 181) and t["version"] == 17}
    after = {(t["goal"], t["relief"]): t for t in repeated if t["version"] == 17}
    if set(before) != keys or set(after) != keys or len(repeated) != len(keys):
        raise ValueError("Repeat requires 8 M17 terminal trials, one per original goal and geology")
    check = []
    for goal, seed in sorted(keys):
        a = before[goal, seed]
        b = after[goal, seed]
        if a["source"] != b["source"] or a.keys() != b.keys():
            raise ValueError(f"Mismatched input or schema in repeat {goal}/{seed}")
        changed = [k for k in a if a[k] != b[k]]
        check.append({"goal": goal, "relief": seed, "changed": changed})
    measured = [after[t["goal"], t["relief"]] if t["version"] == 17 and t["goal"] in (208, 181) else t for t in trials]
    return measured, check


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("files", type=Path, nargs="+")
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--partial", action="store_true", help="Permit incomplete development data for diagnosis")
    p.add_argument("--frozen", type=Path, help="Recheck eight final M17 terminal trials and preserve the original measurements")
    args = p.parse_args()
    initial = load_trials(args.files, args.partial)
    if args.frozen:
        fresh = load_trials([args.frozen], partial=True)
        final, diff = check_frozen(initial, fresh)
        report(final, args.out, diff)
        (args.out / "frozen-check.json").write_text(json.dumps(diff, indent=2), encoding="utf-8")
        for name, stream in (("original", initial), ("frozen", fresh)):
            lines = "".join(json.dumps(t, ensure_ascii=False, separators=(",", ":")) + "\n" for t in stream)
            (args.out / (name + ".jsonl")).write_text(lines, encoding="utf-8")
        print("Terminal repeat", sum(not d["changed"] for d in diff), "of 8 identical")
    else:
        report(initial, args.out)
