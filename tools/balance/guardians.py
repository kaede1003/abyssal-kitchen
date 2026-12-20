"""Run or audit one full-health Godot trial per guardian on continental maps."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[2]
# The story start is always 42. All others use the planet's native roll.
SEEDS = [12, 24, 51, 1, 4, 13, 19, 2, 31, 6, 7, 16, 17, 42, 9, 21]
KEYS = [f"B{i:03d}" for i in range(1, 17)]
ATLAS = {b["id"]: b for b in json.loads((ROOT/"game/field/atlas.json").read_text(encoding="utf-8"))["bosses"]}
SLOTS = ("entry", "last", "returned")


def require(value, note):
    if not value:
        raise ValueError(note)


def slot(path):
    header, blob = path.read_bytes().split(b"\n", 1)
    require(hashlib.sha256(blob).hexdigest() == header.decode().strip(), f"Invalid save {path}")
    return json.loads(blob)


def audit(folder, key):
    """Do not trust the summary alone. Check all three persisted states."""
    path = folder/(key+".log")
    if not path.exists():
        path = folder/key/"trial.log"
    log = path.read_text(encoding="utf-8")
    require(not re.search("ERROR:|SCRIPT ERROR|Assertion failed|Parse Error", log), "engine error")
    require(re.search(r"^GATE ENDURANCE · \d+ checks \| 0 failed$", log, re.M), "unfinished trial")
    [row] = [json.loads(s[6:]) for s in log.splitlines() if s.startswith("CLEAR ")]
    point, a, b = row["opening"], row["control"], row["battle"]
    played = [json.loads(s[12:]) for s in log.splitlines() if s.startswith("WARD RESULT ")]
    require(played == [a,b], "Missing or mismatched branch results")
    d0, d1, home = [slot(folder/key/(name+".sav")) for name in SLOTS]
    require(key == a["key"] == b["key"] == point["key"], "wrong guardian")
    require(key in ATLAS and point["name"] == ATLAS[key]["name"], "unmatched atlas")
    require(point["seed"] == a["seed"] == b["seed"] == SEEDS[KEYS.index(key)], "wrong seed")
    require(point["mode"] == ("story" if key=="B014" else "endless"),"wrong mode")
    require(a["stationary"] and not a["won"] and a["hp"] == 0 and a["shots"] > 0, "standing control")
    require(not b["stationary"] and b["won"] and b["hp_min"] > 0, "no living kill")
    require(a["total"] == b["total"] == b["damage"] == point["guard"] and b["remaining"] == 0, "damage not reconciled")
    require(0 < b["hits"] <= b["shots"] and 600 <= b["effective"] <= b["time"], "effective fire")
    require(0 < row["saved_hp"] < b["total"]*.73 and b["travel"] > 0, "no mid-fight save or movement")
    require(row["patterns"] and row["trace"][0][1] == b["total"], "no attack evidence")
    require(row["trace"][-1][0]/60 < b["time"] <= row["trace"][-1][0]/60+30.001,"missing samples")
    require(row["trace"][-1][-1] <= b["effective"] <= row["trace"][-1][-1]+30.2,"firing time gap")
    require(all(x[0] < y[0] and x[1] >= y[1] and x[4] <= y[4] for x, y in zip(row["trace"],row["trace"][1:])), "non-monotonic history")
    for s in (d0, d1, home):
        require(s["seed_id"] == point["seed"] and s["warden"] == key and s["mode"] == point["mode"], "mismatched profile")
        require(s["world"]["continent"]["version"] == 1 and s["day"] == point["day"], "map or day")
        require(s["weapon"] == "pulse" and set(s["modules"]) == {"ward","overdrive"}, "weapon or module")
        require(all(s["gear"][name] == 4 for name in ("ward","overdrive","armor","oxygen","pulse")), "equipment grades")
        require(s["support"]["slot"] == 2 and s["support"]["2"] == 2, "support")
    for s in (d0, d1):
        require(s["phase"] == "dive" and not s["boss_dead"] and s["dive"]["hp"] > 0, "in-dive state")
        require(s["bag"].get("core",0) + s["stock"]["core"] == 0, "early payout")
        [boss] = [m for m in s["dive"]["foes"] if m["kind"]=="boss"]
        require(boss.get("warden","B014") == key and boss["total"] == boss["gate_pool"] == b["total"], "wrong pool")
        if key == "B014":
            require(len(boss["plates"])==6 and boss["hp"] == boss["skull_hp"]+sum(boss["plates"]), "plate accounting")
        if s is d0:
            require(boss["hp"] == boss["total"] and abs(s["dive"]["hp"]-point["hp"]) < .001, "damaged entry")
        else:
            require(0 < boss["hp"] <= 400 and boss["hp"] == s["world"]["guardian_hp"], "no live last stand")
            row["last_hp"] = boss["hp"]
    require(home["phase"] == "base" and home["evening"] and not home["debrief"]["dead"], "return")
    require(home["boss_dead"] and home["world"]["guardian_hp"]==0 and not home["dive"] and not home["bag"], "unfinished landing")
    require(home["stock"]["core"] == home["debrief"]["haul"]["core"] == row["core"] == 1, "banked core")
    require(home["stats"]["dives"] == point["dives"]+1 and home["stats"].get("deaths",0)==d0["stats"].get("deaths",0), "unexpected clone")
    stamps = [key,ATLAS[key]["relicId"],ATLAS[key]["decorId"]]
    require(stamps==row["collection"] and all(tag in home["book"]["seen"] for tag in stamps), "missing collection")
    require("guardian/"+key in home["discoveries"] and "guardian/"+key in home["world"]["atlas"]["traces"], "journal")
    row["planet"] = home["planet"]
    return row


def run(folder,key,seed):
    target=folder/key
    target.mkdir(exist_ok=True,parents=True)
    command=[os.getenv("GODOT","godot"),"--headless","--audio-driver","Dummy","--fixed-fps","60",
             "res://tests/gate_endurance.tscn","--",f"--seed={seed}",f"--expect={key}",f"--proof={target}"]
    # Isolate user data and use a new destination for every run.
    log=folder/(key+".log")
    with tempfile.TemporaryDirectory() as data, log.open("x",encoding="utf-8") as out:
        subprocess.run(command,cwd=ROOT,env={**os.environ,"XDG_DATA_HOME":data},stdout=out,stderr=subprocess.STDOUT,check=True)
    audit(folder,key)
    print("OK",key,flush=True)


def summary(row):
    a,b,c = row["opening"],row["control"],row["battle"]
    return [a["key"],a["name"],"故事" if a["mode"]=="story" else "无尽",a["seed"],a["gate"],
            c["total"],round(a["arrival"],3),b["time"],b["cause"],c["time"],c["effective"],
            round(100*c["effective"]/c["time"],2),c["shots"],c["hits"],round(c["hp_min"],2),
            round(c["air_min"],2),c["shields"],row["saved_hp"],row["last_hp"],c["remaining"],
            row["core"],*row["collection"][1:]]


def write_report(folder,dest,rows):
    dest.mkdir(parents=True,exist_ok=True)
    data=json.dumps(rows,ensure_ascii=False,separators=(",",":"))
    (dest/"records.json").write_text(data,encoding="utf-8")
    with (dest/"守卫逐场记录.csv").open("w",encoding="utf-8-sig",newline="") as f:
        w=csv.writer(f)
        w.writerow(["编号","守卫","模式","种子","古门室深度 m","初始耐久","到场秒","站桩阵亡秒","阵亡原因","走位击杀秒",
            "有效输出秒","输出占比 %","开火","命中帧","最低机体耐久","最低氧气秒","偏转次数","读档时敌方耐久","终局片段前敌方耐久","终局耐久","地心焰入库","遗物","装饰"])
        w.writerows(map(summary, rows))
    with ZipFile(dest/"守卫验收存档.zip","w",compression=ZIP_DEFLATED,compresslevel=6) as z:
        for row in rows:
            key=row["opening"]["key"]
            path=folder/(key+".log")
            z.write(path if path.exists() else folder/key/"trial.log",key+"/trial.log")
            for name in SLOTS:z.write(folder/key/(name+".sav"),key+"/"+name+".sav")
        for path in ("records.json","守卫逐场记录.csv"):z.write(dest/path,path)
        z.writestr("说明.txt", """古门十六战 · M13

每位守卫一份独立的大地图测试档，开局预置装备和三条线索。
entry.sav 为开战前，last.sav 为临近击杀，returned.sav 为返航入库后。
trial.log 为同档站桩与走位测试日志。复测使用独立目录，无需覆盖个人存档。

在游戏源码根目录执行 python3 tools/balance/guardians.py 解压目录 可复核整套记录。
复测单场和录像的方法见仓库 docs/QA.md。
""")



def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("folder",type=Path)
    p.add_argument("--run",action="store_true",help="Run fresh trials in an empty directory")
    p.add_argument("--jobs",type=int,default=2)
    p.add_argument("--only",choices=KEYS,nargs="+")
    p.add_argument("--report",type=Path)
    opts=p.parse_args()
    chosen=opts.only or KEYS
    folder=opts.folder.resolve()
    if opts.run:
        with ThreadPoolExecutor(opts.jobs) as pool:
            jobs=[pool.submit(run,folder,key,SEEDS[KEYS.index(key)]) for key in chosen]
            for job in jobs:job.result()
    rows=[]
    for key in chosen:
        try:
            row=audit(folder,key)
        except (ValueError, OSError, KeyError) as err:
            raise SystemExit(f"{key}: {err}") from err
        rows.append(row)
        print(*summary(row)[:12])
    if opts.report:
        require([r["opening"]["key"] for r in rows]==KEYS,"All 16 guardians required")
        write_report(folder,opts.report,rows)


if __name__=="__main__":
    main()
