"""Assemble labelled M11 comparisons from the actual Godot clips.

Use the original shot and timing files. No UI replacement, generated combat
frames or cutscene editor needed. Output is silent H.264 at 1280×800.
"""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

FONT=os.getenv("CJK_FONT","/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc")
SEA="0x80eacf"
GOLD="0xffcf80"
WHITE="0xfff6e0"
FOG="0xb4cbdd"
BG="0x0a1726"
FF=["ffmpeg","-v","error","-nostdin","-threads","1","-filter_threads","1","-filter_complex_threads","1","-y"]
ENC=["-an","-c:v","libx264","-pix_fmt","yuv420p","-preset","veryfast","-threads","2",
     "-crf","18","-r","24","-video_track_timescale","24000"]
PLACES=[
    ("16 m","菇伞苗圃","取穗、收绳嫁接、催芽和修剪","第 4 日    ·    1.15×"),
    ("38 m","飞鳍洄湾","凿开鱼巢，借头灯引鱼回湾","第 7 日    ·    1.15×"),
    ("79 m","浮鲸葬谷","压骨锁珠，潜入毒池取回鲸心","第 15 日    ·    1.8×"),
    ("104 m","冠羽猎场","诱敌俯冲，击碎头冠与胸囊","第 20 日    ·    1.0×")]


def label(x,y,words,px=25,col=WHITE):
    return f"drawtext=fontfile='{FONT}':text='{words}':x={x}:y={y}:fontsize={px}:fontcolor={col}"


def header(tag,title,detail,info):
    return [label(35,29,tag,22,SEA),label(168,24,title,30),
            label(410,30,detail,21,FOG),label("w-tw-35",30,info,21,GOLD),
            f"drawbox=0:78:iw:2:0x27505c:t=fill"]


def pair(src,work,water):
    fields=[]
    for i in (0,3):
        if water:
            fields+=["-i",str(src/f"toxin{i}.mp4")]
        else:
            assert len(list((src/"flight").glob(f"jet{i}-*.jpg")))==50
            fields+=["-framerate","12","-i",str(src/"flight"/f"jet{i}-%02d.jpg")]
    if water:
        tags=header("M11","毒池横渡","同一毒池、同一路线，观察出水瞬间","对照试验    ·    1.6×")
        left,right="初始防护","三级面具"
        results=["耐久 100 → 46","耐久 100 → 100"]
        hint="液面之下持续受侵蚀。进气口离水后，呼吸气泡停止。"
    else:
        tags=header("M11","喷气背包","同一竖井，静止起喷，耗尽后自由落地","对照试验    ·    1.0×")
        left,right="初始背包","三级背包"
        results=["0.64 秒    ·    连喷上升 4.06 米","1.50 秒    ·    连喷上升 10 米"]
        hint="高度只统计点火至燃尽。惯性还会让角色继续上升一段。"
    for i,x,name,c in [(0,320,left,GOLD),(1,960,right,SEA)]:
        tags+=[label(f"{x}-tw/2",130,name,30,c),label(f"{x}-tw/2",609,results[i],28,c)]
    tags+=[label("(w-tw)/2",703,hint,23,FOG), "drawbox=639:194:2:360:0x597685:t=fill"]
    graph="".join(f"[{i}:v]fps=24,scale=640:360:flags=lanczos,setsar=1[a{i}];" for i in range(2))
    graph+=f"[a0][a1]hstack=shortest=1,pad=1280:800:0:194:{BG},"+",".join(tags)
    tgt=work/("pond.mp4" if water else "jets.mp4")
    subprocess.run(FF+fields+["-filter_complex",graph,*ENC,str(tgt)],check=True)
    return tgt


def shot(work,src,tag,title,detail,info,still=False):
    target=work/(src.stem+".mp4")
    fields=["-loop","1","-framerate","24","-t","3.5"] if still else []
    filters=["scale=1280:720:flags=lanczos","setsar=1",f"pad=1280:800:0:80:{BG}",*header(tag,title,detail,info)]
    subprocess.run(FF+fields+["-i",str(src),"-vf",",".join(filters),*ENC,str(target)],check=True)
    return target


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("source",type=Path)
    p.add_argument("output",type=Path)
    args=p.parse_args()
    src=args.source.resolve()
    args.output.parent.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory() as tmp:
        work=Path(tmp)
        parts=[pair(src,work,True),pair(src,work,False)]
        for name,title,action in (("mask","面具图纸","岩蟹或牦王解锁第一级，逐层研究滤材"),
                                  ("jet","喷气改装","飞鳍洄湾与月白蚌都能解锁第二级")):
            parts.append(shot(work,src/"pics"/(name+".jpg"),"U",title,action,"工坊实机截图",True))
        for i,place in enumerate(PLACES):
            parts.append(shot(work,src/f"e{i}.mp4",*place))
        parts.append(shot(work,src/"pics"/"tray.jpg","晚市","逐潮四味","选采鲜，签收后解锁本星厨艺","四菜备餐测试截图",True))
        listing=work/"parts.txt"
        listing.write_text("".join("file '"+str(p)+"'\n" for p in parts))
        subprocess.run(FF+["-f","concat","-safe","0","-i",str(listing),"-c","copy",
                           "-movflags","+faststart",str(args.output)],check=True)


if __name__=="__main__":
    main()
