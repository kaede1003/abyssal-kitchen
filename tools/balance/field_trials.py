"""Normalize an independent set of M10 input trials for the offline comparison.
Do not use these deliberately selected maneuvers to estimate the win probability.
"""
import csv
import json
import re
import sys
from pathlib import Path

from collect import read
from night import TIMING


def table(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def measurements(folder):
    attack = table(folder / "intercept.csv")
    shield = table(folder / "偏转棱镜实测.csv")
    assert len(attack) == 9 and len(set(x["编号"] for x in attack)) == 9
    assert len(shield) == 6
    for delay in (0, 8, 16):
        pair = [row for row in shield if int(row["移动延迟帧"]) == delay]
        assert [x["偏转棱镜"] for x in pair] == ["不用","使用"]
        for key in ("种子","天数","有效命中","发射数","起始耐久","首领初始生命","取得地心焰","战斗时长秒"):
            assert pair[0][key] == pair[1][key]
    groups = [read(folder / name) for name in ["normalControl.log","normal-uncovered.log","normal.log"]]
    resumes = [re.findall(r"^RESUME 7 · day (\d+) · (\w+)$", text, re.M) for text in groups]
    assert len(resumes[0]) == 1 and resumes[0] == resumes[1] == resumes[2]
    assert all(f"CHECKPOINT 7 · {resumes[0][0][1]}" in text for text in groups)
    legs = [re.findall(TIMING, text, re.M) for text in groups]
    assert all([leg[0] for leg in trip] == ["0","1","2"] for trip in legs)
    assert legs[0][:2] == legs[1][:2] == legs[2][:2]
    assert [last[2][1] for last in legs].count(legs[0][2][1]) == 3
    assert '"roof": 3' in groups[2] and '"roof": 3' not in groups[1]
    controls = []
    for mode, journey in zip(["正面截击","绕行 · 无护网","绕行 · 架护网"], legs):
        _,approach,active,hp,air = journey[2]
        controls.append(dict(mode=mode,approach=float(approach),active=float(active),hp=int(hp),air=float(air)))
    fall=json.loads((folder/"fall.json").read_text(encoding="utf-8"))
    assert fall["off"]["hp"] == fall["ignore"]["hp"]
    assert fall["off"]["ticks"] == fall["ignore"]["ticks"]
    for key in ("reel","jet"):
        cues = fall[key]["notices"]
        assert len(cues) == len(fall[key]["inputs"]) == 2
        assert all(b-a == 12 for a,b in zip(cues,fall[key]["inputs"]))
    return {"morning":resumes[0][0][1],"pairs":controls,"duels":attack,"gate":shield,"fall":fall}


if __name__ == "__main__":
    data = measurements(Path(sys.argv[1]))
    Path(sys.argv[2]).write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
