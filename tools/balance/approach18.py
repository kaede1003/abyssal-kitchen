"""Build the self-contained M18 approach review from paired in-game blind runs.

python tools/balance/approach18.py --out /workspace/output/M18 \
    /workspace/scratch/m18/missions/{base,gulf,direct}.jsonl
"""
from __future__ import annotations

import argparse
import csv
import json
import re
from collections import Counter
from itertools import product
from pathlib import Path
from statistics import median

ROOT = Path(__file__).resolve().parents[2]
GOALS = {206: ("旧星坞", "双月星盘"), 207: ("月轮坑", "余烬列车"),
         208: ("薄暮沼", "昨日的餐桌"), 181: ("落星口", "最后的领航员")}
SEEDS = (107, 923, 3793, 7617)
ARMS = {"base": "M17", "gulf": "M18", "direct": "M18 直行"}
SURVEY = ("area", "prior", "walked", "new")
ACTION = ("frames", "straight", "contact", "broken", "dig", "riding", "walk")
SIDE = ("horizontal_contact", "horizontal_broken")
SAMPLE = ("frames", "depth", "straight", "contact", "broken", "walked", "new", "span", "hp", "oxygen", "x")


def validate(t):
    """Distinguish invalid instruments from legitimate failed attempts."""
    if (not t["valid"] or not re.fullmatch(r"[a-fA-F0-9]{64}", t["source"])
            or t["arrived"] != (t["status"] == "arrived")):
        raise ValueError("invalid source or final state")
    if [b["zone"] for b in t["habitats"]] != list(range(1, 17)):
        raise ValueError("expected sixteen habitat rows")
    if [b["start"] for b in t["bands"]] != list(range(0, t["bands"][-1]["end"] + 1, 20)):
        raise ValueError("non-contiguous bands")
    if t["variant"] == "direct" and (t["dig"] != t["straight"] or t["riding"]):
        raise ValueError("straight control used side drilling or a current")
    if t["variant"] != "base" and "boss_encounters" not in t:
        raise ValueError("missing M18 major combat telemetry")
    if "shot_frames" in t and not 0 <= t["attacks"] <= t["shot_frames"] <= t["frames"]:
        raise ValueError("inconsistent firing counters")
    if "up_frames" in t and not 0 <= t["up_broken"] <= t["up_contact"] <= t["up_frames"] <= t["dig"] - t["straight"]:
        raise ValueError("inconsistent upward drill counters")
    extras = SIDE if "horizontal_contact" in t else ()
    if t["variant"] == "gulf" and (not extras or "prepared" not in t or "rides" not in t):
        raise ValueError("missing M18 horizontal telemetry")
    for r in [t, *t["bands"], *t["habitats"]]:
        if not (0 <= r["new"] <= r["area"] - r["prior"] <= r["area"] and 0 <= r["walked"] <= r["area"]):
            raise ValueError("inconsistent coverage")
        if "frames" in r and not (0 <= r["broken"] <= r["contact"] <= r["straight"] <= r["dig"] <= r["frames"]
                                  and 0 <= r["riding"] <= r["frames"]):
            raise ValueError("inconsistent drill counters")
        if extras and "frames" in r and not (0 <= r["horizontal_broken"] <= r["horizontal_contact"] <= r["dig"] - r["straight"]):
            raise ValueError("inconsistent lateral drill counters")
    for section, fields in [("bands", SURVEY + ACTION + extras), ("habitats", SURVEY)]:
        for key in fields:
            if abs(sum(r[key] for r in t[section]) - t[key]) > 0.001:
                raise ValueError(f"mismatched total {section}/{key}")
    series = t["samples"]
    if ([s[0] for s in series] != [*range(0, t["frames"], 30), t["frames"]]
            or any(len(s) != len(SAMPLE) for s in series)):
        raise ValueError("incomplete sampling")
    if any(a[i] > b[i] for a, b in zip(series, series[1:]) for i in range(2, 8)):
        raise ValueError("nonmonotonic sample counters")
    if any(abs(t[key] - series[-1][i]) > 0.001 for i, key in enumerate(SAMPLE[:-1])):
        raise ValueError("terminal sample disagrees with trial")


def indexed(paths):
    runs = {}
    for path in paths:
        for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            try:
                t = json.loads(line)
                key = t["goal"], t["relief"], t["variant"]
                if key in runs:
                    raise ValueError(f"duplicate trial {key}")
                validate(t)
                runs[key] = t
            except (ValueError, KeyError, IndexError) as exc:
                raise ValueError(f"{path.name} line {n}: {exc}") from exc
    return runs


def load_trials(paths, goals=tuple(GOALS), seeds=SEEDS):
    if len(goals) != len(set(goals)) or len(seeds) != len(set(seeds)) or 0 in seeds:
        raise ValueError("goals and seeds must be unique, seed zero is reserved for the aggregate")
    runs = indexed(paths)
    required = set(product(goals, seeds, ARMS))
    if runs.keys() != required:
        raise ValueError(f"missing {sorted(required - runs.keys())}, extra {sorted(runs.keys() - required)}")
    for g in goals:
        reference = runs[g, seeds[0], "base"]
        for seed, arm in product(seeds, ARMS):
            t, base = runs[g, seed, arm], runs[g, seed, "base"]
            if (any(t[k] != reference[k] for k in ("source", "day", "file", "target", "initial_hp", "initial_oxygen"))
                    or [b["area"] for b in t["bands"]] != [b["area"] for b in base["bands"]]):
                raise ValueError(f"unmatched start or canvas {g}, {seed}, {arm}")
    return [runs[k] for k in product(goals, seeds, ARMS)]


def audit_rechecks(runs, original, repeated, followup=()):
    """Verify that *every* revised run replaces its original, including failures."""
    final = {(r["goal"], r["relief"], r["variant"]): r for r in runs if r["variant"] != "base"}
    first, second, third = indexed(original), indexed(repeated), indexed(followup)
    if first.keys() != final.keys() or not second or not third.keys() <= second.keys() <= first.keys():
        raise ValueError("recheck inputs must contain all initial M18 cases and a subset of repeats")
    audit = []
    for key, before in first.items():
        middle = second.get(key, before)
        after = third.get(key, middle)
        if (after != final[key] or not before["source"] == middle["source"] == after["source"]
                or not before.keys() <= middle.keys() <= after.keys()):
            raise ValueError(f"incorrect recheck replacement {key}")
        audit.append(dict(goal=key[0], relief=key[1], variant=key[2], repeated=key in second,
                          followup=key in third, intermediate=middle["status"], intermediate_returned=middle["returned"],
                          followup_changed=[k for k in middle if middle[k] != after[k]],
                          changed=[k for k in before if before[k] != after[k]],
                          shot_frames=after.get("shot_frames"), attacks=after.get("attacks"), shot_broken=after.get("shot_broken"),
                          initial=before["status"], final=after["status"],
                          initial_returned=before["returned"], final_returned=after["returned"]))
    return audit


def common_samples(left, right):
    """Last identical measured timestamp. No extrapolation after a loss."""
    stamps = {s[0]: s for s in left["samples"]}
    other = next(s for s in reversed(right["samples"]) if s[0] in stamps)
    return [dict(zip(SAMPLE, s)) for s in (stamps[other[0]], other)]


def totals(rows, fields):
    return {k: round(sum(r[k] for r in rows), 5) for k in fields}


def overview(rows):
    if not rows:
        return {}
    stock = Counter()
    haul = Counter()
    for t in rows:
        if t["returned"]:
            stock.update(t["net"])
            haul.update(t["bag"])
    stats = dict(
        n=len(rows), arrived=sum(t["arrived"] for t in rows), returned=sum(t["returned"] for t in rows),
        statuses=Counter(t["status"] for t in rows), bank=stock, haul=haul,
        lowest_hp=min(t["min_hp"] for t in rows), span_median=median(t["span"] for t in rows),
        **totals(rows, SURVEY + ACTION + ("span", "damage", "drain", "air", "med", "peak_rope", "oxygen")),
    )
    if all("horizontal_contact" in t for t in rows):
        stats.update(**totals(rows, SIDE), prepared=sum(t["prepared"] for t in rows),
                     rides=sum(len(t["rides"]) for t in rows))
    if all("boss_encounters" in t for t in rows):
        stats["boss_encounters"] = sum(t["boss_encounters"] for t in rows)
    if all("up_frames" in t for t in rows):
        stats.update(totals(rows, ("up_frames", "up_contact", "up_broken")))
    stats["bands"] = {}
    for start in sorted({b["start"] for t in rows for b in t["bands"]}):
        layer = [b for t in rows for b in t["bands"] if b["start"] == start]
        stats["bands"][start] = dict(end=max(b["end"] for b in layer), n=len(layer),
                                     **totals(layer, SURVEY + ACTION + ("span",)))
    stats["habitats"] = {i + 1: totals([t["habitats"][i] for t in rows], SURVEY) for i in range(16)}
    return stats


def comparisons(runs, groups, seeds):
    # Cache identical cohorts. Successful pairs and all attempts can be identical.
    index = {(t["goal"], t["relief"], t["variant"]): i for i, t in enumerate(runs)}
    data = {}
    for group, seed, control, matched in product(groups, [0, *seeds], ("base", "direct"), (0, 1)):
        pairs = [(index[g, s, control], index[g, s, "gulf"])
                 for g in groups[group] for s in seeds if not seed or seed == s]
        if matched:
            pairs = [(a, b) for a, b in pairs if runs[a]["arrived"] and runs[b]["arrived"]]
        if not pairs:
            continue
        key = f"{group}.{seed}.{control}.{matched}"
        if matched and pairs == data[key[:-1] + "0"]["pairs"]:
            # Resolve this alias when displaying the smaller HTML payload.
            data[key] = key[:-1] + "0"
            continue
        arms = [overview([runs[i] for i in side]) for side in zip(*pairs)]
        windows = [common_samples(runs[a], runs[b]) for a, b in pairs]
        for arm, side in zip(arms, zip(*windows)):
            arm["equal"] = totals(side, SAMPLE[:-1])
        data[key] = dict(pairs=pairs, arms=arms)
    return data


def write_csv(runs, out):
    labels = ["矿区", "任务", "地质号", "组别"]
    counts = ["统计帧", "直挖输入帧", "直挖接触帧", "直挖破块", "全部钻掘帧", "乘风帧", "横移累计米"]
    coverage = ["区域总格", "起始亮格", "唯一实走格", "新增亮格"]
    with (out / "Approach.csv").open("w", encoding="utf-8-sig", newline="") as a, \
            (out / "Approach-layers.csv").open("w", encoding="utf-8-sig", newline="") as b:
        trial, layer = csv.writer(a), csv.writer(b)
        additions = ["横钻接触帧", "横钻破块"]
        trial.writerow([*labels, "状态", "已接通", "返航核账", "耗时秒", "直挖输入秒", "直挖接触秒",
                        *counts, *coverage, "跨度米", "最低生命", "累计损血", "累计耗氧", "剩余氧气", "最远用绳米",
                        "绳长米", "医疗包净消耗", "氧气罐净消耗", "停表背包", "库存变化", "井口存档 SHA256",
                        *additions, "乘风次数", "获得助力", "大型战斗次数", "武器", "开火输入帧", "实际发射次数", "射击破块",
                        "上钻输入帧", "上钻接触帧", "上钻破块"])
        layer.writerow([*labels, "深度段或生境", *coverage, *counts, "跨度米", *additions])
        names = habitat_names()
        for t in runs:
            ids = [*GOALS[t["goal"]], t["relief"], ARMS[t["variant"]]]
            trial.writerow([*ids, t["status"], t["arrived"], t["returned"],
                            *(round(t[k] / 60, 4) for k in ACTION[:3]),
                            *(t[k] for k in ACTION + SURVEY + ("span", "min_hp", "damage", "drain", "oxygen", "peak_rope",
                                                             "rope_limit", "med", "air")),
                            json.dumps(t["bag"]), json.dumps(t["net"]), t["source"],
                            *(t.get(k, "") for k in SIDE), len(t["rides"]) if "rides" in t else "", t.get("prepared", ""),
                            *(t.get(k, "") for k in ("boss_encounters", "weapon", "shot_frames", "attacks", "shot_broken",
                                                    "up_frames", "up_contact", "up_broken"))])
            for r in t["bands"]:
                layer.writerow([*ids, f'{r["start"]+1}–{r["end"]+1} 米', *(r[k] for k in SURVEY + ACTION + ("span",)),
                                *(r.get(k, "") for k in SIDE)])
            for r in t["habitats"]:
                layer.writerow([*ids, names[r["zone"]], *(r[k] for k in SURVEY), *([""] * (len(ACTION) + 1 + len(SIDE)))])


def habitat_names():
    source = (ROOT / "game/world/habitats.gd").read_text(encoding="utf-8")
    names = re.findall(r'"([^"]*)"', source.split("const NAMES", 1)[1].split("]", 1)[0])
    if len(names) != 17:
        raise ValueError("unexpected habitat catalog")
    return names


def report(runs, out, audit=None):
    out.mkdir(parents=True, exist_ok=True)
    seeds = sorted({t["relief"] for t in runs})
    goals = {g: title for g, title in GOALS.items() if any(t["goal"] == g for t in runs)}
    groups = {"all": list(goals), "late": [g for g in goals if g in (208, 181)],
              "mid": [g for g in goals if g in (206, 207)], **{str(g): [g] for g in goals}}
    groups = {k: v for k, v in groups.items() if v}
    stats = comparisons(runs, groups, seeds)
    summary = {k: stats[v] if isinstance(v, str) else v for k, v in stats.items()}
    (out / "Approach-summary.json").write_text(json.dumps(summary, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    (out / "Approach.jsonl").write_text("".join(json.dumps(t, ensure_ascii=False) + "\n" for t in runs), encoding="utf-8")
    if audit:
        (out / "Approach-recheck.json").write_text(json.dumps(audit, ensure_ascii=False, indent=2), encoding="utf-8")
    write_csv(runs, out)
    catalog = (ROOT / "game/core/catalog.gd").read_text(encoding="utf-8").split("const RECIPES", 1)[0]
    items = dict(re.findall(r'"(\w+)": \["([^"]+)"', catalog))
    atlas = json.loads((ROOT / "game/field/atlas.json").read_text(encoding="utf-8"))
    items.update({i["id"]: i["name"] for i in atlas["items"] if any(i["id"] in r["bag"] for r in runs)})
    payload = dict(goals=goals, seeds=seeds, groups=groups, variants=ARMS, habitats=habitat_names(), items=items,
                   stats=stats, runs=runs, audit=audit, subset=set(goals) != set(GOALS) or tuple(seeds) != SEEDS)
    icon = (ROOT / "game/assets/mark.svg").read_text(encoding="utf-8")
    page = Path(__file__).with_name("approach18.html").read_text(encoding="utf-8")
    encoded = json.dumps(payload, ensure_ascii=False, separators=(",", ":"), allow_nan=False).replace("<", r"\u003c")
    (out / "Approach.html").write_text(page.replace("@@ICON@@", icon).replace("@@DATA@@", encoded), encoding="utf-8")
    for key, entry in summary.items():
        if key.split(".")[1] == "0":
            print(key, *[
                f'{s["arrived"]}/{s["n"]} arrived, {s["straight"]/60:.2f}s input, {s["contact"]/60:.2f}s contact, '
                f'{s["frames"]/60:.2f}s total, {s["walked"]} visited, {s["new"]} lit, {s["area"]} total tiles'
                for s in entry["arms"]
            ], sep=" | ")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", nargs="+", type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--goals", nargs="+", type=int, choices=GOALS, default=tuple(GOALS))
    parser.add_argument("--seeds", nargs="+", type=int, default=SEEDS)
    parser.add_argument("--original", nargs="+", type=Path, help="full initial M18 JSONL before combat revision")
    parser.add_argument("--recheck", nargs="+", type=Path, help="M18 reruns made after combat revision")
    parser.add_argument("--followup", nargs="+", type=Path, default=[], help="additional repeats after recovery fix")
    args = parser.parse_args()
    if bool(args.original) != bool(args.recheck) or (args.followup and not args.recheck):
        parser.error("supply both --original and --recheck")
    trials = load_trials(args.files, args.goals, args.seeds)
    audit = audit_rechecks(trials, args.original, args.recheck, args.followup) if args.original else None
    report(trials, args.out, audit)
    if audit:
        for suffix, files in (("original", args.original), ("reruns", args.recheck), ("followup", args.followup)):
            if not files:
                continue
            text = "".join(f.read_text(encoding="utf-8").strip() + "\n" for f in files)
            (args.out / f"Approach-{suffix}.jsonl").write_text(text, encoding="utf-8")
