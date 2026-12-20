"""Run real campaigns, archive the ledger, then compare to the previous milestone.
An archived pair can also be replayed offline using only Python 3 and Node.js."""
import argparse
import csv
import json
import os
import re
import subprocess
import tempfile
from pathlib import Path

from collect import campaign, read

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
DATA = ROOT / "docs/balance"
STANDARD = ("normal", "kitchen", "active", "relic")
RUNS = {
    "normal": ["story_campaign", "--chapters"],
    "kitchen": ["story_campaign", "--chapters", "--kitchen-route"],
    "active": ["story_diversity", "--chapters"],
    "relic": ["story_campaign", "--chapters", "--relic-route"],
    "frontload": ["story_campaign", "--chapters", "--frontload"],
    "dash": ["campaign_clock", "--classic", "--set=dash"],
    "slow": ["campaign_clock", "--classic", "--set=full", "--pace=1", "--watch", "--no-claims", "--no-pair"],
}
PLANS = {"normal": range(1, 9), "active": range(1, 9), "frontload": range(1, 9),
         "kitchen": [1, 2, 3, 4, 8], "relic": [1, 2, 5, 6, 7]}
BANDS = [
    ["0–19", 30, "蜜帆果园", "初始装备", "接花粉，引蜂折返", "蜂巢挂袋", "扩充容积与负重，支持长距离采集。"],
    ["20–39", 48, "风琴焙坊", "钻 1 · 绳 2", "凿开风道，调节风箱", "风箱喷嘴", "着地更快回充，为穿越断层留余量。"],
    ["40–64", 72, "月弧育珠", "钻 3 · 绳 3 · 灯", "取光、反射、调灯育珠", "月贝气腔", "下水时省氧，可转向水下遗藏。"],
    ["65–89", 90, "雾林伏猎", "钻 4 · 绳 3 · 面具", "引电甲虫撞破花壳", "离子滤芯", "配面具节省毒液中的氧气。"],
    ["90–109", 90, "逆火铸钟鳐", "钻 5 · 绳 3", "拆双鳍，闪避钟锤，打心脏", "铸钟弹簧", "受伤回充喷气，改装需与修船竞争甲核。"],
    ["110–129", 108, "双月星盘", "钻 6 · 绳 4", "凿通双翼，耦合月轮", "双月缓冲器", "降低坠落伤害，便于纵向穿井。"],
    ["130–159", 96, "余烬列车", "钻 7 · 绳 4", "打轨灯、钻车闸、上下换轨", "岔轨钻翼", "横向破岩加速，保留硬层限制。"],
    ["160+", 66, "昨日的餐桌", "钻 8 · 绳 4", "联动齿轮，给昨天发信或送餐", "昨日餐盒", "改变尾声。每潜首次使用补给额外恢复。"],
]
assert sum(r[1] for r in BANDS) == 600


def play(folder, runs=RUNS):
    folder.mkdir(exist_ok=True, parents=True)
    for name, (scene, *flags) in runs.items():
        print("Godot", name, flush=True)
        # No player saves are read or written by this pilot.
        with tempfile.TemporaryDirectory(dir=folder.resolve()) as tmp, (folder / f"{name}.log").open("w") as file:
            subprocess.run([os.getenv("GODOT", "godot"), "--headless", "--fixed-fps", "60",
                            "--audio-driver", "Dummy", f"res://tests/{scene}.tscn", "--", *flags],
                           cwd=ROOT, env=dict(os.environ, XDG_DATA_HOME=tmp),
                           stdout=file, stderr=subprocess.STDOUT, check=True)


def ledger(path, convoy=False, wilds=False, reef=False):
    log = read(path)
    route = campaign(path)
    rows = route["rows"]
    if path.stem in STANDARD:
        assert not re.search(r"^Dive \d+ · goal 0 .*\{\s*\}$",log,re.M), "Empty resupply dive"
    assert all(r["depth"] > 0 and r["dive"] > 0 and r["guests"] > 0 for r in rows)
    assert sum(r["goal"] == 0 for r in rows) == route["info"]["supply"]
    times = re.findall(r"^Field time (\d+) · day (\d+) · approach ([\d.]+) · active ([\d.]+)", log, re.M)
    receipts = re.findall(r"^Chapter (\d+) · (.+?) · day (\d+) · choice ([01]) ·", log, re.M)
    if reef:
        from reef import verify
        times = verify(path.stem, log, times, route)
    if wilds:
        from habitat import reconcile
        times = reconcile(path.stem, log, times, route)
    if convoy:
        times = [m for m in times if m[0] != "9"]
    planned = list(PLANS.get(path.stem, ()))
    assert [int(t[0]) for t in times] == [int(r[0]) for r in receipts] == planned, path
    assert [r["goal"] - 200 for r in rows if 201 <= r["goal"] <= 208] == planned
    for (index, day, approach, active), (_, title, returned, choice) in zip(times, receipts):
        row = rows[int(day)-1]
        assert day == returned and row["goal"] == 200+int(index) and title == BANDS[int(index)-1][2]
        assert min(float(approach), float(active)) > 0
        assert abs(float(approach)+float(active)-row["dive"]) <= .052, (row, times)
        row.update(site=title, approach=float(approach), active=float(active), choice=int(choice))
    return route


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def archive(base, args):
    raw = {k: base[k] for k in ("shifts", "maps", "treks")}
    raw["version"] = args.version
    raw["referenceRows"] = base.get("referenceRows", base["routes"]["active"]["rows"])
    raw["routes"] = {r: ledger(args.logs / (r + ".log")) for r in RUNS}
    sites = load(args.sites)
    assert [s["index"] for s in sites] == list(range(8))
    assert all(s["seed"] == 51 and min(s["active"], s["approach"], s["depth"]) > 0 for s in sites)
    raw["localSites"] = sites
    args.current.write_text(json.dumps(raw, ensure_ascii=False, indent=1)+"\n", encoding="utf-8")
    return raw


def export(folder, name, records):
    with (folder / f"{name}.csv").open("w", encoding="utf-8-sig", newline="") as f:
        csv.writer(f).writerows(records)


def build(before, after, args):
    import base64
    out = args.out
    out.mkdir(exist_ok=True, parents=True)
    pair = {"before": before, "after": after, "bands": BANDS, "routes": STANDARD,
            "from": before.get("version", args.base.stem.upper()), "to": after["version"]}
    payload = json.dumps(pair, ensure_ascii=False, separators=(",", ":"))
    result = subprocess.run(["node", HERE / "compare.js"], input=payload, capture_output=True, encoding="utf-8")
    if result.returncode:
        raise RuntimeError(result.stderr)
    (out/"模拟结果.json").write_text(result.stdout, encoding="utf-8")
    comparison = json.loads(result.stdout)
    for name, table in comparison["tables"].items():
        export(out, name, table)
    photos = {}
    if args.photos:
        for path in args.photos.glob("*.jpg"):
            photos[path.stem] = "data:image/jpeg;base64," + base64.b64encode(path.read_bytes()).decode()
    movie = ""
    if args.clip:
        movie = "data:video/mp4;base64," + base64.b64encode(args.clip.read_bytes()).decode()
    template = {"M11":"habitat.html","M12":"reef.html"}.get(after["version"],"compare.html")
    html = (HERE/template).read_text(encoding="utf-8")
    for marker, suffix in [("STYLE","style.css"), ("HELPERS","ui.js"), ("TIMELINE","time.js")]:
        if "@"+marker+"@" in html:
            html = html.replace("@"+marker+"@", (HERE/("field_"+suffix)).read_text(encoding="utf-8"))
    for field, data in {"PAIR": payload, "SUMMARY": result.stdout, "MODEL": (HERE/"model.js").read_text(encoding="utf-8"),
                        "PHOTOS": json.dumps(photos), "CLIP": json.dumps(movie)}.items():
        html = html.replace("@"+field+"@", data.replace("</script>", r"<\/script>"))
    report_name = {"M12":"活礁沉城对比.html", "M11":"逐潮纪对比.html", "M10": "回声栈道对比.html", "M9": "夜航专列对比.html"}.get(after["version"],"深井航记对比.html")
    (out/report_name).write_text(html, encoding="utf-8")
    print(*comparison["tables"]["模拟分位数"], sep="\n")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("out", type=Path)
    p.add_argument("--base", type=Path, default=DATA/"m7.json")
    p.add_argument("--current", type=Path, default=DATA/"m8.json")
    p.add_argument("--version", default="M8")
    p.add_argument("--clip", type=Path, help="Optional silent H.264 clip of the 95m duel")
    p.add_argument("--photos", type=Path, help="Optional Godot captures 0.jpg … 7.jpg")
    p.add_argument("--sites", type=Path, default=DATA/"m8-planet51.json")
    p.add_argument("--logs", type=Path, help="Rebuild current archive from validated campaign logs")
    p.add_argument("--run", action="store_true", help="Run the Godot campaigns in --logs before rebuilding")
    args = p.parse_args()
    if args.base.resolve() == args.current.resolve():
        p.error("Preserve the previous version in a separate archive")
    if args.run:
        if not args.logs:
            p.error("--run requires --logs")
        play(args.logs)
    base = load(args.base)
    current = archive(base, args) if args.logs else load(args.current)
    build(base, current, args)


if __name__ == "__main__":
    main()
