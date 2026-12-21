"""Compare deep travel in two real 60 Hz story_trace runs.

Use tests/deep_metrics16.tscn with --trace-to=ABSOLUTE_DIR --metrics=ABSOLUTE_DIR
on each matching version. The observer can run on individual trace fragments
before joining them. Its cache key uses the bytes, not the final scene number.
Then run python3 tools/balance/deep_compare.py OLD_TRACE OLD_METRICS NEW_TRACE
NEW_METRICS --out OUTPUT_DIR. --through=207 ends on the railway dinner.
"""
from collections import Counter
import argparse
import base64
import csv
from hashlib import sha256
import json
import re
from pathlib import Path
from statistics import median

if __package__:
    from .route_compare import GOALS, controls, ratio, require
else:
    from route_compare import GOALS, controls, ratio, require

RARE = ("crystal", "chip", "relic")
FIRST = 101
SIDE = 5
HZ = 60
# Absolute HUD depth, not the deepest point reached on the same outing.
BANDS = [(101, 120), (121, 140), (141, 160), (161, 192)]
NAMES = {**GOALS, 223: "千门沉城 · 负城巨螯", 209: "潮汐信标 · 雷帆螳虾"}
FIELDS = ("frames", "drill", "straight", "steer", "travel", "crossings",
          "cuts", "side_cuts", "side_rare", "new", "remote", "chests", "keepers")


def inlay_labels():
    # Keep the offline report in sync with the actual reward definitions.
    source = Path(__file__).resolve().parents[2] / "game/core/inlays.gd"
    if not source.exists():
        return {}
    text = source.read_text(encoding="utf-8")
    data = {}
    for key in ("NAMES", "TASK", "TARGET", "BONUS", "QUEST", "ENHANCED"):
        start = re.search(rf"^const {key}\s*:?=\s*", text, re.M)
        require(start, f"Missing inlay list {key}")
        data[key] = json.JSONDecoder().raw_decode(text[start.end():])[0]
    return {str(i): [data[k][i] for k in data] for i in range(1, len(data["NAMES"]))}


def new_cells(start, end, shaft):
    """Count cells newly revealed this outing. A lamp or blast may reveal a cell."""
    old = base64.b64decode(start.get("seen", ""), validate=True)
    fresh = base64.b64decode(end["seen"], validate=True)
    width, rem = divmod(len(fresh), end["gate_y"] + 25)
    require(width > 97 and width % 2 and not rem and len(old) in (0, len(fresh)),
            "Unexpected survey dimensions")
    old = old or bytes(len(fresh))
    counts = Counter()
    for i in range(width * FIRST, len(fresh)):
        if fresh[i] and not old[i]:
            y, x = divmod(i, width)
            counts[y, int(abs(x - width // 2 - shaft) >= 16)] += 1
    return counts


def chambers(start, end, shaft):
    """Only transitions on the active field. Room numbers repeat in other fields."""
    before = start.get("sites", {}).get("progress", {})
    sites = end.get("sites", {})
    events = []
    for n, x, y, direction, *_ in sites.get("layout", []):
        key = f"R{n:03d}"
        current = sites["progress"][key]
        chest = current.get("looted", False) and not before.get(key, {}).get("looted", False)
        keeper = key in end.get("keepers", {}) and key not in start.get("keepers", {})
        if chest or keeper:
            # game/field/site_map.gd places the chest at local (2,3) or (12,6).
            events.append(dict(id=key, x=x + direction * (2 if n == 1 else 12) - shaft,
                               depth=y + (3 if n == 1 else 6), chest=chest,
                               keeper=keeper, solved=current.get("open", False)))
    return events


def path_stats(trace, sight, rooms, lo, hi):
    values = Counter({key: 0 for key in FIELDS})
    edges = set()
    route = []
    prev = None
    for tick, x, y, steer, drill, attack, boss in trace["path"]:
        if not lo <= y <= hi:
            prev = None
            continue
        # A travelling guardian can pursue a diver drilling a straight shaft.
        # Keep that mining. Drop non-drilling combat, recoil and passive drift.
        travel = bool(drill or (not attack and not boss))
        values["frames"] += 1
        values["drill"] += bool(drill)
        values["straight"] += drill == 1
        values["travel"] += travel
        values["steer"] += bool(steer and travel)
        col = (x + 50) // 100
        if prev and prev[0] + 1 == tick and travel and steer and (x - prev[1]) * steer > 0:
            a, b = sorted((col, prev[2]))
            edges.update(range(a, b))
        prev = (tick, x, col)
        if lo == FIRST and hi == 192 and travel:
            route.append((col, y))
    values["crossings"] = len(edges)
    cuts = []
    for tick, x, y, material, blast in trace["cuts"]:
        if blast or not lo <= y <= hi:
            continue
        values["cuts"] += 1
        if abs(x) >= SIDE:
            values["side_cuts"] += 1
            values["side_rare"] += material in RARE
        cuts.append([x, y, material])
    for (y, remote), count in sight.items():
        if lo <= y <= hi:
            values["new"] += count
            values["remote"] += count * remote
    for room in rooms:
        if lo <= room["depth"] <= hi:
            values["chests"] += room["chest"]
            values["keepers"] += room["keeper"]
    return dict(values), sorted(set(route)), cuts


def score(part, receipt, metrics, digest):
    s, e = part["state"], part["extra"]
    w, after = s["world"], receipt["world"]
    day = s["day"]
    require(receipt["phase"] == "base" and day == receipt["day"] and
            receipt["debrief"].get("dead") is False and receipt["debrief"]["haul"] == e["haul"]
            and receipt["debrief"]["depth"] == e["depth"] and w["district"] == after["district"],
            f"Missing or inconsistent debrief on day {day}")
    moves = controls(part)
    goal = e["goal"]
    row = dict(day=day, goal=goal, title=NAMES.get(goal, part["title"]), district=w["district"],
               shaft=s["site_x"], depth=e["depth"], active=moves["active"], haul=e["haul"],
               kills=receipt["stats"].get("kills", 0) - s["stats"].get("kills", 0),
               rooms=chambers(w, after, s["site_x"]), all_drill=moves["drill"],
               tuning=w["atlas"].get("tuned_inlay", 0),
               all_straight=moves["straight"], trace=digest, deep={}, bands={})
    row["delivered"] = {k: receipt["stock"].get(k, 0) - s["stock"].get(k, 0) for k in RARE}
    was = w["atlas"].get("inlays", {})
    now = after["atlas"].get("inlays", {})
    row["inlays"] = {k: now[k] for k in now if k not in was}
    for stamp in row["inlays"].values():
        require(stamp["day"] == day and stamp["district"] == row["district"], "Misdated equipment")
    if row["depth"] < FIRST:
        return row
    path = metrics / (digest + ".json")
    require(path.is_file(), f"Missing physics trace for day {day}: {path}")
    trace = json.loads(path.read_bytes())
    samples = trace["path"]
    require(trace["format"] == 1 and digest == trace["source_sha256"] and day == trace["day"]
            and part["ticks"] == trace["ticks"] and len(samples) == moves["active"]
            and max(s[2] for s in samples) == row["depth"]
            and sum(s[4] > 0 for s in samples) == moves["drill"]
            and sum(s[4] == 1 for s in samples) == moves["straight"],
            f"Inconsistent movement on day {day}")
    row["version"] = trace["version"]
    sight = new_cells(w, after, s["site_x"])
    stats, route, cuts = path_stats(trace, sight, row["rooms"], FIRST, 192)
    row.update(deep=stats, route=route, cuts=cuts)
    for lo, hi in BANDS:
        row["bands"][f"{lo}–{hi}"] = path_stats(trace, sight, row["rooms"], lo, hi)[0]
    return row


def summary(rows, band=None):
    count = Counter({k: 0 for k in FIELDS})
    widths = []
    for row in rows:
        data = row["bands"].get(band) if band else row["deep"]
        if data:
            count.update(data)
            if data["frames"]:
                widths.append(data["crossings"])
    lo, hi = map(int, band.split("–")) if band else (FIRST, 192)
    inlays = sum(lo <= stamp["depth"] <= hi for r in rows for stamp in r["inlays"].values())
    return dict(count, inlays=inlays, dives=len(widths), lateral_5=sum(w >= SIDE for w in widths),
                median=median(widths) if widths else None,
                straight_pct=ratio(count["straight"], count["drill"]),
                side_pct=ratio(count["side_cuts"], count["cuts"]))


def read_run(source, metrics, through=None):
    seed = relief = pending = None
    rows, upgrades, repairs = [], {}, []
    purchases, delivered, rare_haul, ids = Counter(), Counter(), Counter(), Counter()
    claims, claim = {}, None
    services = service_ticks = 0
    for i, file in enumerate(sorted(source.glob("*.json"))):
        require(file.name.startswith(f"{i:04d}-"), f"Gap before {file.name}")
        raw = file.read_bytes()
        part = json.loads(raw)
        s, e, phase = part["state"], part["extra"], part["phase"]
        if i == 0:
            require(phase == "intro" and s["day"] == 1, "Start at crash landing")
            seed, relief = s["seed_id"], s["world"]["continent"]["relief"]
        require(s["mode"] == "story" and s["seed_id"] == seed and s["world"]["continent"]["relief"] == relief,
                "Mixed campaigns")
        if claim:
            key, previous = claim
            require(s.get("commissions", {}).get(key) == "gear" and key not in claims,
                    f"Repeated or unclaimed assignment {key}")
            claims[key] = dict(day=s["day"], items={k: s["stock"].get(k, 0) - previous.get(k, 0) for k in RARE})
            claim = None
        if pending:
            row = score(pending[0], s, metrics, pending[1])
            # Goal 181 is shared by the ram in district 0 and the last pilot in 23.
            task = f"{row['goal']}.{row['district']}"
            ids[task] += 1
            row["key"] = f"{task}.{ids[task]}"
            rows.append(row)
            delivered.update(row["delivered"])
            rare_haul.update({k: row["haul"].get(k, 0) for k in RARE})
            pending = None
        if phase == "dive":
            require(s["day"] == len(rows) + 1 == services + 1, "Missing morning")
            pending = part, sha256(raw).hexdigest()
        elif phase == "dinner":
            require(len(rows) == s["day"] == services + 1, "Unpaired dinner")
            services += 1
            service_ticks += part["ticks"]
            if rows[-1]["goal"] == through:
                break
        elif phase == "base":
            action = e.get("action")
            if action == "buy":
                purchases[e["args"][0]] += e["args"][1]
            elif action == "materials":
                claim = (e["args"][0], s["stock"])
            elif action == "upgrade":
                upgrades.setdefault(e["args"][0], []).append(s["day"])
            elif action == "repair":
                repairs.append(s["day"])
        elif phase == "credits" and through is None:
            require(s["story_complete"] and s["repaired"] == 3 and s["boss_dead"], "Missing ending")
            break
    else:
        raise ValueError(f"Missing target or credits in {source}")
    versions = {r["version"] for r in rows if r["deep"]}
    require(len(versions) == 1 and len(rows) == services and not pending, "Incomplete or mixed metrics")
    total = dict(days=services, supply=sum(r["goal"] == 0 for r in rows),
                 ruin_days=sum(r["goal"] >= 500 for r in rows),
                 active_seconds=round(sum(r["active"] for r in rows) / HZ, 2),
                 service_seconds=round(service_ticks / HZ, 2),
                 inlays=sum(len(r["inlays"]) for r in rows),
                 inlay_routes=dict(Counter(v["via"] for r in rows for v in r["inlays"].values())),
                 chests=sum(room["chest"] for r in rows for room in r["rooms"]),
                 keepers=sum(room["keeper"] for r in rows for room in r["rooms"]),
                 purchases=dict(purchases), bought={k: purchases[k] for k in RARE},
                 tuning=[dict(day=r["day"], zone=r["tuning"]) for i, r in enumerate(rows)
                         if r["tuning"] != (rows[i-1]["tuning"] if i else 0)],
                 claims=claims, claimed={k: sum(a["items"][k] for a in claims.values()) for k in RARE},
                 delivered=dict(delivered), rare_haul=dict(rare_haul), upgrades=upgrades, repairs=repairs)
    return dict(version=versions.pop(), seed=seed, geology=relief, total=total, outings=rows)


def compare(before, after, through):
    require((before["seed"], before["geology"]) == (after["seed"], after["geology"]),
            "Use the same planet and relief seeds")
    common = set.intersection(*({r["key"] for r in run["outings"] if 0 < r["goal"] < 500}
                                for run in (before, after)))
    require(common, "No matching objectives")
    mixed = {r["key"] for run in (before, after) for r in run["outings"]
             if r["key"] in common and r["inlays"]}
    for run in (before, after):
        rows = run["outings"]
        matched = [r for r in rows if r["key"] in common]
        run.update(same=summary(matched), all=summary(rows), paired=len(common),
                   combined=summary([r for r in matched if r["key"] in mixed]),
                   unchanged=summary([r for r in matched if r["key"] not in mixed]),
                   new=summary([r for r in rows if r["goal"] >= 500]),
                   supplies=summary([r for r in rows if r["goal"] == 0]),
                   layers={f"{lo}–{hi}": summary(rows, f"{lo}–{hi}") for lo, hi in BANDS})
        for row in rows:
            row["paired"] = row["key"] in common
            row["combined"] = row["key"] in mixed
    return dict(hz=HZ, min_depth=FIRST, side=SIDE, through=through, before=before, after=after,
                equipment=inlay_labels())


def structure(source):
    """Summarize static approaches, distinct from the physics measurements."""
    with source.open(encoding="utf-8-sig", newline="") as stream:
        entries = list(csv.DictReader(stream))
    groups = {}
    for row in entries:
        key = (row["mode"], row["geology"], row["district"])
        groups.setdefault(key, []).append(row)
        require(int(row["path_to_pot"]) > 0 and int(row["rope_grade"]) <= 4 and int(row["bit_floor"]) <= 8,
                "Missing grid path or equipment out of range")
    require(groups, "No structural samples")
    deep = [r for r in entries if int(r["chest_depth"]) >= FIRST]
    counts = [sum(int(r["chest_depth"]) >= FIRST for r in rows) for rows in groups.values()]
    return dict(grids=len(groups), layouts=len({r["layout"] for r in entries}),
                story=sum(k[0] == "story" for k in groups),
                sizes=len({(r["width"], r["height"]) for r in entries
                           if r["mode"] == "endless" and not int(r["district"])}),
                districts=sum(k[2] != "0" for k in groups), rooms=len(entries), deep=len(deep),
                min_deep=min(counts), max_deep=max(counts), spans=dict(Counter(abs(int(r["chest_offset"])) for r in entries)),
                cut_range=[min(int(r["shaft_cuts"]) for r in deep), max(int(r["shaft_cuts"]) for r in deep)],
                deepest=max(int(r["chest_depth"]) for r in deep), max_rope=max(int(r["rope_budget"]) for r in deep),
                max_detour=max(int(r["path_to_pot"]) - int(r["chest_depth"]) - int(r["approach"]) for r in deep))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("old_trace", "old_metrics", "new_trace", "new_metrics"):
        parser.add_argument(name, type=Path)
    parser.add_argument("--through", type=int, help="End at the first dinner after this goal (e.g. 207)")
    parser.add_argument("--strata", type=Path, help="CSV from tests/strata_metrics16.tscn")
    parser.add_argument("--summary", type=Path, help="Optional compact JSON without the individual traces")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    data = compare(read_run(args.old_trace, args.old_metrics, args.through),
                   read_run(args.new_trace, args.new_metrics, args.through), args.through)
    if args.strata:
        data["structure"] = structure(args.strata)
        print("Map checks", data["structure"])
    args.out.mkdir(parents=True, exist_ok=True)
    text = json.dumps(data, ensure_ascii=False, allow_nan=False)
    (args.out / "deep_compare.json").write_text(text + "\n", encoding="utf-8")
    if args.summary:
        small = {k: v for k, v in data.items() if k not in ("before", "after", "equipment")}
        for name in ("before", "after"):
            small[name] = {k: v for k, v in data[name].items() if k != "outings"}
        args.summary.write_text(json.dumps(small, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    template = Path(__file__).with_suffix(".html").read_text(encoding="utf-8")
    (args.out / "deep_compare.html").write_text(template.replace("@@DATA@@", text.replace("<", r"\u003c")),
                                                encoding="utf-8")
    for run in (data["before"], data["after"]):
        print(run["version"], run["total"]["days"], "dinners,", run["total"]["supply"], "supply dives,",
              run["total"]["bought"], "purchased")
        for key in ("all", "same", "unchanged", "combined", "new"):
            print(key, json.dumps(run[key], ensure_ascii=False))


if __name__ == "__main__":
    main()
