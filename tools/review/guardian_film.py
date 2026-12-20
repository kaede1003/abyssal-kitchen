"""Chaptered last strikes, from the final save of each verified long fight."""
import argparse
import base64
import json
import re
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np
from tidefilm import FF, ENC, BG, header

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tools/balance"))
from guardians import ATLAS, KEYS, audit, require, write_report

FRAMES=142
FPS=24
BLOW=46
RATE=48000
SAMPLES=FRAMES*RATE//FPS


def clock(seconds):
    m,s = divmod(round(seconds),60)
    return f"{m} 分 {s:02d} 秒"


def segment(logs, clips, work, key):
    r=audit(logs,key)
    proof=(clips/f"{key}.log").read_text(encoding="utf-8")
    require("ERROR:" not in proof and f"GATE FINISH REEL · {key} ·" in proof and " 0 failed" in proof,key)
    impact=re.search(rf"^REEL IMPACT {key} tick (\d+) frame {BLOW} clock ([\d.]+) core 1$",proof,re.M)
    require(impact is not None, "Missing impact")
    final_clock=r["opening"]["arrival"]+r["battle"]["time"]
    require(abs(float(impact[2])-final_clock)<.0011, "Kill time differs from full battle")
    require(f"boss {r['last_hp']} pilot " in proof, "Checkpoint HP mismatch")
    source=clips/f"{key}.mp4"
    meta=json.loads(subprocess.check_output(["ffprobe","-v","error","-select_streams","v:0",
        "-show_entries","stream=width,height,nb_frames,r_frame_rate","-of","json",str(source)]))["streams"][0]
    require((int(meta["nb_frames"]),meta["width"],meta["height"],meta["r_frame_rate"])==(FRAMES,1280,720,"24/1"),key)
    b=r["battle"]
    labels=header(key,r["opening"]["name"],"全战 "+clock(b["time"])+"    ·    有效输出 "+clock(b["effective"]),"终击回放    "+key[-2:]+" / 16")
    filters=[f"pad=1280:800:0:80:{BG}",*labels]
    part=work/(key+".mp4")
    subprocess.run(FF+["-i",str(source),"-vf",",".join(filters),*ENC,str(part)],check=True)
    return r


def decode(path):
    raw=subprocess.check_output(FF+["-i",str(path),"-ac","2","-ar",str(RATE),"-f","f32le","-"])
    return np.frombuffer(raw,dtype="<f4").reshape(-1,2)


def score(work):
    # Retain true playback speed. Audio is mixed separately from the game's
    # original score and sounds, aligned to the confirmed hit frame.
    audio=ROOT/"game/audio"
    n=len(KEYS)*SAMPLES
    music=decode(audio/"music/boss.ogg")
    music=np.tile(music, ((n+len(music)-1)//len(music),1))[:n]
    mix=music*(.064/max(np.sqrt(np.mean(music**2)),.001))
    clips={}
    for k in range(len(KEYS)):
        for offset,name,gain in [(-1.55,"shoot",.033),(-.87,"shoot2",.035),(-.4,"hit",.025),
                                 (0,"blast",.125),(.16,"break2" if k%2 else "break",.068),
                                 (.67,"pickup",.047)]:
            if name not in clips:clips[name]=decode(audio/"fx"/(name+".wav"))
            fx=clips[name]
            pos=k*SAMPLES+round((BLOW/FPS+offset)*RATE)
            size=min(n-pos,len(fx))
            mix[pos:pos+size]+=fx[:size]*min(3.,gain/max(.001,np.sqrt(np.mean(fx**2))))
    mix[:RATE//5]*=np.linspace(0.,1.,RATE//5)[:,None]
    mix[-RATE:]*=np.linspace(1.,0.,RATE)[:,None]
    np.tanh(mix).astype("<f4").tofile(work/"score.raw")


def join(rows,work,target):
    chapters=[";FFMETADATA1","title=深渊厨房 · 十六守卫终击"]
    for i,r in enumerate(rows):
        chapters.extend(["[CHAPTER]",f"TIMEBASE=1/{FPS}",f"START={i*FRAMES}",f"END={(i+1)*FRAMES}",
                         "title="+r["opening"]["key"]+" "+r["opening"]["name"]])
    (work/"chapters").write_text("\n".join(chapters)+"\n",encoding="utf-8")
    (work/"clips").write_text("".join(f"file '{key}.mp4'\n" for key in KEYS),encoding="utf-8")
    score(work)
    target.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run(FF+["-f","concat","-safe","0","-i",str(work/"clips"),
                       "-f","f32le","-ar",str(RATE),"-ac","2","-i",str(work/"score.raw"),
                       "-f","ffmetadata","-i",str(work/"chapters"),"-map","0:v:0","-map","1:a:0",
                       "-map_metadata","2","-map_chapters","2","-c:v","copy","-c:a","aac",
                       "-b:a","160k","-movflags","+faststart",str(target)],check=True)


def publish(rows, folder, clips, movie):
    def embed(raw):
        return base64.b64encode(raw).decode("ascii")

    preview=folder/"guardians.mp4"
    subprocess.run(FF+["-i",str(movie),"-vf","scale=960:600:flags=lanczos","-threads","2",
                       "-c:v","libx264","-preset","veryfast","-crf","23","-pix_fmt","yuv420p",
                       "-c:a","copy","-movflags","+faststart",str(preview)],check=True)
    poster=subprocess.check_output(FF+["-i",str(clips/(KEYS[0]+".png")),"-frames:v","1",
        "-vf","scale=960:540,pad=960:600:0:30:0x081420","-f","image2pipe","-q:v","2","-vcodec","mjpeg","-"])
    page=Path(__file__).with_name("guardians.html").read_text(encoding="utf-8")
    public=[]
    for row in rows:
        desc=ATLAS[row["opening"]["key"]]
        public.append(dict(row,relic=desc["relic"],decor=desc["decor"]))
    page=page.replace("@FRAMES@",str(FRAMES))
    page=page.replace("@DATA@",json.dumps(public,ensure_ascii=False).replace("</","<\\/"))
    page=page.replace("@VIDEO@",embed(preview.read_bytes())).replace("@POSTER@",embed(poster))
    page=page.replace("@CSV@",embed((folder/"守卫逐场记录.csv").read_bytes()))
    (folder/"古门十六战.html").write_text(page,encoding="utf-8")


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("logs",type=Path)
    p.add_argument("clips",type=Path)
    p.add_argument("output",type=Path)
    args=p.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        work=Path(tmp)
        rows=[segment(args.logs,args.clips,work,k) for k in KEYS]
        write_report(args.logs,args.output.parent,rows)
        join(rows,work,args.output)
        publish(rows,args.output.parent,args.clips,args.output)


if __name__=="__main__":
    main()
