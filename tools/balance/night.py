"""Rebuild M9 through M12 from live Godot runs or a pair of archived milestone ledgers."""
from pathlib import Path
import argparse
import json
import re

from collect import read
from milestone import RUNS, STANDARD, DATA, ledger, play, load, build

TIMING = r"^Convoy leg (\d+) · approach ([\d.]+) · active ([\d.]+) · hp (\d+) · air ([\d.]+)$"
RECEIPT = r"^Convoy · day (\d+) · map ([01]) · rail ([01]) · steps (\[[01], [01], [012]\]) · "
M9_RUNS = {key: val+["--convoy"] if key in STANDARD else val
           for key, val in RUNS.items() if key != "frontload"}
M9_RUNS["local51"] = ["convoy_watch", "--planet=51"]


def train(log, row=None, letter=True):
    samples = re.findall(TIMING, log, re.M)
    assert [m[0] for m in samples] == ["0", "1", "2"], "Require three consecutive legs"
    depth = [110, 125, 141]
    if not letter:
        result = re.findall(r"^TRAIN 51 leg depths (\[.*?\]) picks", log, re.M)
        assert len(result) == 1
        depth = json.loads(result[0])
        assert len(depth) == 3 and depth == sorted(depth) and depth[0] == 110
    legs = [dict(depth=depth[int(index)], approach=float(approach), active=float(active),
                 hp=int(hp), air=float(air)) for index, approach, active, hp, air in samples]
    assert all(min(x.values()) > 0 for x in legs)
    times = re.findall(r"^Field time 9 · day (\d+) · approach ([\d.]+) · active ([\d.]+)$", log, re.M)
    paid = re.findall(RECEIPT, log, re.M)
    assert len(times) == len(paid) == 1 and times[0][0] == paid[0][0]
    day, approach, active = times[0]
    for key, value in [("approach", approach), ("active", active)]:
        assert abs(sum(s[key] for s in legs) - float(value)) < .003
    total = float(approach) + float(active)
    if row is None:
        row = dict(depth=depth[-1], goal=209, dive=total, port=14)
    assert row["goal"] == 209 and row["port"] == 14 and abs(total-row["dive"]) < .052
    row.update(legs=legs, picks=json.loads(paid[0][3]), site="夜航专列", map=int(paid[0][1]),
               rail=int(paid[0][2]), approach=float(approach), active=float(active))
    if letter:
        letters = re.findall(r"^Convoy letter · (\{.+\})$", log, re.M)
        assert len(letters) == 1
        row["note"] = json.loads(letters[0])
        assert isinstance(row["note"]["served"], bool)
    return int(day), row


def gather(folder, base, reentry, version="M9"):
    data = {k: base[k] for k in ("shifts", "maps", "treks", "referenceRows", "localSites")}
    data["version"] = version
    crossed = version in ("M10", "M11", "M12")
    data["routes"] = {}
    for name in M9_RUNS:
        path = folder / f"{name}.log"
        text = read(path)
        if name == "local51":
            data["localTrain"] = train(text, letter=False)[1]
            assert (data["localTrain"]["picks"][2] == 2) == crossed
            continue
        route = ledger(path, convoy=True, wilds=version in ("M11","M12"), reef=version=="M12")
        data["routes"][name] = route
        ids = [n for n, row in enumerate(route["rows"]) if row["goal"] == 209]
        if name in ("normal", "active", "relic"):
            assert len(ids) == 1
            n = ids[0]
            day, row = train(text, route["rows"][n])
            assert day == n+1
            assert (row["picks"][2] == 2) == (crossed and name in ("normal","relic"))
            if crossed and name == "relic":
                assert "Rail kit · " in text and "cores 2 to 1" in text
            history = {r["goal"]:r["choice"] for r in route["rows"][:n] if "choice" in r}
            assert (history[206],history[207]) == (row["map"],row["rail"])
        else:
            assert not ids and "Convoy leg " not in text
    assert [r["stage"] for r in reentry] == [1, 2]
    assert all(r["seed"] == 42 and 0 < r["express"] <= r["base"] for r in reentry)
    data["reentry"] = reentry
    if version in ("M11","M12"):
        from habitat import attach_samples
        attach_samples(data, load(DATA/"m11-ecology.json"))
        earliest = ledger(folder/"dash-early.log", convoy=True, wilds=True)
        late = data["routes"]["dash"]
        for key in ("equipment","protection","seed","speed","claims","rotating","crew","cinema"):
            assert earliest["info"][key] == late["info"][key], key
        data["jetTiming"] = []
        for option in (earliest,late):
            day = next(g["day"] for g in option["gear"] if g["id"]=="jet")
            assert any(r["goal"]==12 for r in option["rows"][:day-1])
            data["jetTiming"].append({"day":day,**option["info"]})
        assert data["jetTiming"][0]["day"] < data["jetTiming"][1]["day"]
    if version=="M12":
        from reef import samples
        samples(data, load(DATA/"m12-reef.json"))
    return data


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("out", type=Path)
    group = cli.add_mutually_exclusive_group()
    group.add_argument("--reef", action="store_true", help="M11/M12 reef, chamber and weapon experiments")
    group.add_argument("--wilds", action="store_true", help="M10/M11 ecology, suits and propulsion")
    group.add_argument("--crossroads", action="store_true", help="Rebuild the M9/M10 pair and collect the new path")
    cli.add_argument("--base", type=Path)
    cli.add_argument("--current", type=Path)
    cli.add_argument("--logs", type=Path)
    cli.add_argument("--reentry", type=Path, default=DATA/"m9-reentry.json")
    cli.add_argument("--run", action="store_true")
    cli.add_argument("--photos", type=Path)
    cli.add_argument("--clip", type=Path)
    args = cli.parse_args()
    version = "M12" if args.reef else "M11" if args.wilds else "M10" if args.crossroads else "M9"
    args.base = args.base or DATA/f"m{int(version[1:])-1}.json"
    args.current = args.current or DATA/(version.lower()+".json")
    if args.current.resolve() == args.base.resolve():
        cli.error("Keep the previous archive intact")
    if args.run and not args.logs:
        cli.error("--run requires --logs")
    if args.run:
        runs = M9_RUNS.copy()
        if args.crossroads or args.wilds or args.reef:
            for key in STANDARD:
                runs[key] = runs[key]+["--crossroads"]+(["--wilds"] if args.wilds or args.reef else [])+(["--reef"] if args.reef else [])
            runs["local51"] = ["convoy_watch","--planet=51","--chapters","--convoy","--crossroads"]
        if args.wilds or args.reef:
            runs["dash-early"] = runs["dash"]+["--early-jet"]
        play(args.logs, runs)
    base = load(args.base)
    if args.logs:
        after = gather(args.logs, base, load(args.reentry), version)
        if args.crossroads:
            after["switchTrials"] = load(DATA/"m10-rail.json")
        args.current.write_text(json.dumps(after, indent=1, ensure_ascii=False)+"\n", encoding="utf-8")
    else:
        after = load(args.current)
    if args.crossroads:
        after["trials"] = load(DATA/"m10-trials.json")
    if after["version"] != version:
        cli.error("The selected ledger is from another milestone")
    build(base, after, args)


if __name__ == "__main__":
    main()
