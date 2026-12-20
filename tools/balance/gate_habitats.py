"""Probe the playable gate habitats from the surface or a saved arrival."""
import argparse
import csv
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import json
import os
import subprocess
import tempfile

from guardians import ROOT, KEYS, SEEDS, ATLAS, slot, require


def run(key, options):
    target = options.dest.resolve() / key
    target.mkdir(exist_ok=True, parents=True)
    seed = SEEDS[KEYS.index(key)]
    args = [os.getenv('GODOT','godot'), '--headless', '--fixed-fps', '60', '--audio-driver', 'Dummy',
            'res://tests/gate_habitats.tscn', '--', f'--seed={seed}', f'--expect={key}',
            f'--proof={target}', f'--sample={options.seconds}']
    if options.source:
        path = options.source.resolve() / key / "entry.sav"
        require(path.is_file() and path.parent != target, "Use a separate output folder for replays")
        args.append(f'--door={path}')
    if options.entry_only:
        args.append('--entry-only')
    log = target / 'probe.log'
    with tempfile.TemporaryDirectory() as data, log.open("x", encoding="utf-8") as out:
        trial = subprocess.run(args, cwd=ROOT, env={**os.environ, "XDG_DATA_HOME":data},
                               stdout=out, stderr=subprocess.STDOUT, timeout=360)
    require(not trial.returncode, f'Failed {key}, see {log}')
    return review(key,options)


def review(key, options):
    target = options.dest.resolve() / key
    seed = SEEDS[KEYS.index(key)]
    log = target / 'probe.log'
    raw = log.read_text(encoding="utf-8")
    require('ERROR:' not in raw and '0 failed' in raw and
            f'GATE HABITATS · {key} ·' in raw, f'Failed {key}, see {log}')
    saved = slot(target / 'entry.sav')
    require(saved['warden']==key and saved['seed_id']==seed, f"Wrong native profile {key}")
    tag = 'LANDING ' if options.entry_only else 'HABITAT '
    [row] = [json.loads(line[len(tag):]) for line in raw.splitlines() if line.startswith(tag)]
    print(key, row.get('final',row), row.get('routes',[]), flush=True)
    return row


def table(rows,path):
    require(list(rows)==KEYS,"Complete run required")
    with path.open("w",encoding="utf-8-sig",newline="") as out:
        w=csv.writer(out)
        w.writerow(["编号","守卫","星球种子","测试秒数","入场掩体格","结束掩体格","入场清水格","结束清水格",
                    "入场毒池格","结束毒池格","入场熔岩格","结束熔岩格","横向跨度像素","垂直跨度像素",
                    "累计实际伤害","追击动作","蓄力时重载"])
        for key,r in rows.items():
            a,b=r["entry"],r["final"]
            require(r["restored"] and r["key"]==key and r["low_hp"]>0 and r["damage"]>0,key)
            require(r["frames"]>=2700 and len(r["history"])==1+r["frames"]//300,key)
            require(r["history"][0]==a and r["history"][-1]==b and r["dx"]>40,key)
            require(b["swamp"]==0 if key!="B012" else 0<b["swamp"]<=17,key)
            require((b["water"]>0)==(key in ("B006","B009")),key)
            require((b["lava"]>0)==(key=="B015"),key)
            skills=r["patterns"] if key=="B014" else r["routes"]
            require(len(set(skills))>=2,key+" has no second pursuit")
            w.writerow([key,ATLAS[key]["name"],SEEDS[KEYS.index(key)],r["frames"]/60,
                        a["walls"],b["walls"],a["water"],b["water"],a["swamp"],b["swamp"],
                        a["lava"],b["lava"],r["dx"],r["dy"],r["damage"]," / ".join(skills),"通过"])


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dest",type=Path)
    parser.add_argument("--source",type=Path)
    parser.add_argument("--seconds",type=int,default=45)
    parser.add_argument("--entry-only",action="store_true")
    parser.add_argument("--only",choices=KEYS,nargs="+")
    parser.add_argument("--jobs",type=int,default=2)
    parser.add_argument("--audit",action="store_true",help="Read previous Godot results without running the game")
    parser.add_argument("--table",type=Path,help="Check a complete set of 45-second trials and export CSV")
    options=parser.parse_args()
    chosen=options.only or KEYS
    with ThreadPoolExecutor(options.jobs) as pool:
        tasks={k: pool.submit(review if options.audit else run,k,options) for k in chosen}
        result={k:v.result() for k,v in tasks.items()}
    if options.table:
        require(not options.entry_only,"Need combat observations for table")
        table(result, options.table)
    (options.dest/"habitats.json").write_text(json.dumps(result,ensure_ascii=False,indent=1)+"\n",encoding='utf-8')


if __name__=="__main__":
    main()
