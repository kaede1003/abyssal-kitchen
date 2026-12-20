"""Join sequential story_campaign screen captures at their actual frame numbers.

Usage: python3 tools/review/assemble_campaign.py destination.mp4 part00.mp4 ...
Each clip must have its recorder .mp4.tsv next to it. Requires numpy and FFmpeg.
The picture is stream copied. The soundtrack is a post-production mix of the
game's score, opening dialogue and effects, not the muted Godot test output.
"""
import argparse
import csv
import functools
import json
from pathlib import Path
import re
import subprocess
import tempfile
import wave

import numpy as np


ROOT = Path(__file__).resolve().parents[2]
AUDIO = ROOT / "game" / "audio"
RATE = 48000
FPS = 24
SPF = RATE // FPS
KEYS = {
    "ignite":"灯盏峡 · 铁雨", "ember 1":"引火", "ember 2":"熔脉", "ember 3":"结霜", "letter":"点灯人的回信",
    "title": "迫降与主厨设定", "dive 26": "镜钳岩蟹", "dive 48": "月白蚌与深层料理",
    "dive 58": "逐金鼹王", "dive 72": "毒沼琥珀", "dive 92": "焚脉傀儡",
    "dive 115": "焰心果", "dive 144": "古门守卫", "research": "舰载工艺",
    "ending": "收舱起飞", "credits": "故事结局", "orbit": "驶向下一颗星",
    "rescue doctor":"救援 · 分氧", "rescue engineer":"救援 · 涡轮重启",
    "rescue lookout":"救援 · 盲区", "rescue captain":"救援 · 最后的领航员",
    "trial bellows":"逆潮泵井", "trial skiff":"驳船拦截",
    "trial seam":"断层缝针", "trial whale":"鲸落航道",
    "landing": "无尽模式 · 新店开张",
    "handbook C": "主厨 · 背包 · 图鉴 · 勋章", "journal": "黑匣子与船员来讯",
    "commission rescue": "护送灯雀", "commission tune": "听潮古钟",
    "commission fossil": "寻访化石", "commission pollinate": "月翼传粉",
    "commission jet": "采集浮空籽", "bounty event/rescue": "委托 · 星币与物资",
    "course dawn": "私房菜 · 初露羹", "course shell": "私房菜 · 月港釜饭",
    "course ember": "私房菜 · 火种宴", "new morning": "新星的清晨",
}


def probe(path):
    return json.loads(subprocess.check_output([
        "ffprobe", "-loglevel", "error", "-select_streams", "v:0",
        "-show_streams", "-of", "json", str(path)
    ]))["streams"][0]


def read_cuts(clips):
    markers = []
    frames = 0
    signature = None
    for path in clips:
        stream = probe(path)
        key = tuple(stream[name] for name in ["width", "height", "codec_name", "time_base", "pix_fmt"])
        if signature is not None and key != signature:
            raise ValueError(f"Incompatible stream in {path}")
        signature = key
        if stream["avg_frame_rate"] != "24/1" or stream["codec_name"] != "h264":
            raise ValueError(f"Unsupported frame rate or codec in {path}")
        length = int(stream["nb_frames"])
        with Path(str(path) + ".tsv").open(encoding="utf-8") as f:
            last = -1
            for row in csv.DictReader(f, delimiter="\t"):
                frame = int(row["frame"])
                if not last <= frame < length:
                    raise ValueError(f"Marker out of bounds at {frame} in {path}")
                row.update(frame=frames+frame, day=int(row["day"]), district=int(row["district"]))
                row.pop("seconds")
                markers.append(row)
                last = frame
        frames += length
    return markers, frames


def chapter_list(markers):
    side = markers and markers[0]["scene"] == "ignite"
    seen = set()
    result = {}
    for cut in markers:
        label = cut["scene"].strip()
        if label in seen:
            continue
        if label.startswith("district "):
            title = "航灯 · " + label.split(" ", 1)[1]
        elif label == "dive 0":
            title = "第一次下井"
        elif label == "service":
            title = "灯菇汤上桌" if side else "首晚营业"
        elif label == "workbench 3":
            title = "第一次修船"
        elif label == "haul" and side:
            title = "满载返航"
        elif label == "relay log":
            title = "深井手记"
        elif label == "underground map":
            title = "井下地图"
        elif label in KEYS:
            title = KEYS[label]
        else:
            continue
        result[cut["frame"]] = title
        seen.add(label)
    return result


def ffmpeg_input(path):
    return np.frombuffer(subprocess.check_output([
        "ffmpeg", "-nostdin", "-v", "error", "-threads", "1", "-i", str(path),
        "-ar", str(RATE), "-ac", "2", "-f", "f32le", "-"
    ]), np.float32).reshape(-1, 2)


@functools.lru_cache(maxsize=48)
def samples(track):
    folder, stem = track.split("/")
    if folder == "music":
        return ffmpeg_input(AUDIO / folder / (stem + ".ogg"))
    path = AUDIO / folder / (stem + ".wav")
    with wave.open(str(path)) as audio:
        if audio.getsampwidth() != 2 or audio.getnchannels() != 2 or audio.getframerate() != 44100:
            return ffmpeg_input(path)
        data = np.frombuffer(audio.readframes(audio.getnframes()), "<i2").reshape(-1, 2)
    axis = np.arange(len(data))
    target = np.arange(0, len(data), 44100 / RATE)
    return np.stack([np.interp(target, axis, ch) for ch in data.T], axis=1).astype("f") / 32768.


def mix(markers, frames):
    audio = np.zeros((frames * SPF, 2), dtype="f")
    rng = np.random.default_rng(731)
    length = frames / FPS
    def sound(stem, at, amp=.39, group="fx"):
        start = int(at * RATE)
        if start < 0 or start >= len(audio):
            return
        src = samples(group + "/" + stem)
        n = min(len(src), len(audio)-start)
        audio[start:start+n] += src[:n]*amp

    # Keep a coherent score across short individual dinners. Reset the music
    # at the actual boss fight, orbital map and landing, never every cut.
    side = markers and markers[0]["scene"] == "ignite"
    score = [(0., "battle", .63) if side else (0., "intro", .28)]
    for m in markers:
        at, day, which = m["frame"]/FPS, m["day"], m["scene"].strip()
        if which == "intro":
            for i, offset in enumerate([1., 4.24, 10.06, 13.17]):
                sound(str(i+1), at+offset, .84, "vocals")
            opening = (ROOT/"game/art/opening.gd").read_text().split("const FX := [")[1].split("const LEFT")[0]
            for sec, fx, db in re.findall(r'\[([.\d]+),"([a-z0-9_]+)",([-\d.]+)\]', opening):
                sound(fx, at+float(sec), .29*10**(float(db)/20))
        choice = ""
        if which == "camp 0" and day == 1 and m["district"] == 0 and at < 40: choice = "base"
        if which == "dive 26" and day < 8: choice = "battle"
        if which == "dive 48" and day < 16: choice = "dive"
        if which == "dive 92" and day < 23: choice = "depths"
        if which == "dive 144": choice = "boss"
        if which == "reserve moss": choice = "dinner"
        if side and which == "haul": choice = "dinner"
        if side and which == "letter": choice = "base"
        if side and which in ("warning","volley","ignite","letter"):
            sound({"warning":"seal","volley":"shoot","ignite":"bell","letter":"open"}[which],at,.36)
            if which=="volley": sound("hit",at+.09,.28)
        if side and which.startswith("ember "): sound("win" if which=="ember 4" else "pickup",at,.41)
        if which == "ending": choice = "space"
        if which == "credits": choice = "credits"
        if which == "orbit": choice = "space"
        if which == "landing": choice = "dinner"
        if which.startswith("district ") and m["district"] in (1,4,7,10,13):
            choice = {1:"dive",4:"battle",7:"depths",10:"base",13:"battle"}[m["district"]]
        if choice and score[-1][1] != choice:
            score.append((at, choice, .61))
    for j,(at,name,amp) in enumerate(score):
        end = score[j+1][0] if j+1<len(score) else length
        src = samples("music/"+name)
        a = max(0,round((at-.25)*RATE))
        b = min(len(audio),round((end+.3)*RATE))
        if b<=a: continue
        band = audio[a:b]
        for start in range(0,len(band),len(src)):
            n = min(len(src),len(band)-start)
            band[start:start+n]+=src[:n]*amp
        # Equal-length transition handles short sections such as credits.
        ramp = min(len(band)//2, int(.48*RATE))
        if ramp:
            band[:ramp] *= np.linspace(.25,1,ramp,dtype="f")[:,None]
            if j+1<len(score): band[-ramp:] *= np.linspace(1,.25,ramp,dtype="f")[:,None]
    # Screen events are sampled on the edit timeline. Space similar sounds
    # apart during accelerated passages to avoid rapid-fire menu noise.
    latest = {}
    for i,m in enumerate(markers):
        a = m["frame"]/FPS
        b = markers[i+1]["frame"]/FPS if i+1<len(markers) else length
        key = m["scene"].strip()
        if b<=a: continue
        duration = b-a
        section = key.split()[0]
        def cue(fx, after=0., amp=.39, gap=1.5):
            t = a+after
            if t >= b or t-latest.get(fx,-100.) < gap:return
            latest[fx]=t
            sound(fx,t,amp)
        if section in ["hangar","outfit","underground","research","handbook","relay","journal"]:
            cue("open",0,.3)
        elif section=="course":cue("cook",.09,.29,2.5)
        elif section=="bounty":cue("cash",.12,.28)
        elif section in ("commission","rescue","trial"):
            cue("bell" if key=="commission tune" else "pickup",duration*.67,.29)
        elif section=="workbench":
            cue("upgrade",duration*.53,.37,3)
        elif section=="camp" and duration>.9:cue("servo",0,.28,4.)
        elif section=="menu":cue("select",.04,.25,4.)
        elif section=="bill":cue("cash",.015,.33,3.)
        elif section=="service":
            cue("bell",.02,.25,3.7)
            cue("cook",.4,.3,2.8)
            if duration>1.5:cue("serve",duration*.63,.38)
        elif section=="haul":cue("pickup",.02,.27,3.)
        elif section=="dive":
            goal=int(key.split()[1])
            for dt in np.arange(.03, duration*.65, .48):
                cue(rng.choice(["dig","dig2","dig3"]),float(dt),.29,.32)
            if goal in (26,58,92,144):
                start = duration*(.53 if goal!=144 else .63)
                cue("roar",start,.40,1.5)
                for dt in np.arange(start,duration-.16,.36):
                    cue("shoot",float(dt),.27,.3)
                    cue("hit",float(dt+.07),.35,.35)
                cue("break",max(0,duration-.17),.39)
            if goal==144:cue("win",max(0,duration-.48),.55)
            elif goal in (48,72,115):cue("pickup",duration-.13,.3)
        elif section=="ending":
            cue("servo",.2,.42)
            cue("launch",duration*.53,.54)
        elif section=="orbit":
            cue("thruster",1.3,.43)
            cue("bell",duration*.80,.23)
        elif section=="landing":cue("landing",duration*.56,.45)
        elif section=="new":cue("bell",.35,.35)
    last=min(len(audio),RATE)
    audio[-last:] *= np.linspace(1.,0.,last,dtype="f")[:,None]
    if not np.isfinite(audio).all():raise ValueError("Invalid audio data")
    return audio


def assemble(out,files):
    markers,frames=read_cuts(files)
    chapters=chapter_list(markers)
    if not markers or markers[0]["frame"]!=0:raise ValueError("Missing opening marker")
    with tempfile.TemporaryDirectory() as tmp:
        cuts=Path(tmp)/"shots.ffconcat"
        cuts.write_text("".join("file '"+str(f.resolve()).replace("'", "'\\''")+"'\n" for f in files))
        meta=Path(tmp)/"titles.ffmeta"
        content=";FFMETADATA1\ntitle=深渊厨房 · 地心美食　M12 · 活礁沉城\n"
        for start,end in zip(chapters,list(chapters)[1:]+[frames]):
            content+=f"[CHAPTER]\nTIMEBASE=1/{FPS}\nSTART={start}\nEND={end}\ntitle={chapters[start]}\n"
        meta.write_text(content)
        pcm=mix(markers,frames)
        command=["ffmpeg","-nostdin","-v","error","-y","-threads","1","-filter_threads","1",
                "-f","concat","-safe","0","-i",str(cuts),"-i",str(meta),"-f","f32le","-ac","2","-ar",str(RATE),"-i","pipe:0",
                "-map","0:v:0","-map","2:a:0","-map_metadata","1","-map_chapters","1","-c:v","copy","-c:a","aac","-b:a","144k",
                "-af","volume=3.6dB,alimiter=limit=0.78:level=0:latency=1","-movflags","+faststart",str(out)]
        with subprocess.Popen(command,stdin=subprocess.PIPE) as proc:
            for start in range(0,len(pcm),RATE):
                proc.stdin.write(pcm[start:start+RATE].tobytes())
            proc.stdin.close()
            if proc.wait(): raise RuntimeError("Export failed")
    if int(probe(out)["nb_frames"])!=frames:raise RuntimeError("Missing picture frames")
    out.with_suffix(".json").write_text(json.dumps(dict(fps=FPS,frames=frames,chapters=chapters,events=markers),ensure_ascii=False,indent=1))
    print("Conformed",len(files),"clips,",frames,"frames,",len(chapters),"chapters")


if __name__=="__main__":
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument("destination",type=Path)
    args.add_argument("clips",nargs="+",type=Path)
    options=args.parse_args()
    assemble(options.destination,options.clips)
