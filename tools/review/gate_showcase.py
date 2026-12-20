"""Build an effects reel from the live Godot previews and their 60 Hz cue sheets."""
import argparse
import base64
import csv
import json
from pathlib import Path
import subprocess
import tempfile

import numpy as np

from guardian_film import ATLAS, KEYS, ROOT, RATE, decode, require
from tidefilm import FF, ENC, BG, FOG, WHITE, label

FPS = 24
BOLD = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
# Short editorial titles. The game screen is never cropped or covered.
SCENES = [
    ("灯菌长廊","长舌俯冲","浮灯归巢","a6e997","收绳躲长舌。扑击前往侧面走，留意落点两侧的孢光。"),
    ("彩岩矿桥","滚甲截击","岩层剥落","ffba78","将背龟引向岩台。它撞上掩体会停顿，岩台也可能被撞碎。"),
    ("漏沙古庭","沙脊突袭","逆流沙漏","ffd38b","砂浪追着上一次落脚点拱起。别停在同一块高台上。"),
    ("树冠索桥","垂藤伏击","花冠爆绽","bddb77","看藤条展开的扇面。主藤落空后，避开两侧果锤再反击。"),
    ("滴石瀑廊","落锥追击","九滴悬河","97e8ff","留意岩檐下的滴水顺序。向侧方移动，引开石龙的下扑。"),
    ("七帆浅滩","沿潮横渡","碎帆回浪","72e2e9","浪线跟着水位移动，越过浪尖后还要躲返程的螺壳。"),
    ("云伞台地","折翼回旋","风送浮伞","ebb9ff","翼尖掠向岩壁时，先找其折返点，再离开回程的孢子带。"),
    ("冰棱镜厅","镜间折返","鹿角碎光","a7d7ff","诱使鹿皇冲向冰岩，利用冲锋被拦停的间隙出手。"),
    ("溺星沉港","破浪吞吸","鲸落星海","70d8ff","先与吸水口拉开距离，再躲开从水面向上追击的喷流。"),
    ("晶管乐厅","折射追音","晶翼终曲","e4aeff","第一束晶光落到岩面后会转向。离开反射路径，别跟着亮点跑。"),
    ("蚀月神社","双影夹击","日月离轨","ffb5c7","看两道影子合拢的位置。穿过第一道后，留意回身的第二击。"),
    ("白骨渡口","毒潮摆渡","引魂夜航","b1edbb","绕开骨筏两侧的毒浪，跃过水面再避开直上的骨刺。"),
    ("磁暴山脊","极性折雷","双极解离","89ddff","雷鸟借侧壁转向。躲开红蓝极线的交点，防备下一根落雷。"),
    ("废弃掘进井","钻岩追猎","断层崩裂","ffa16b","沿侧洞引开钻头，离开锁定的地刺，或挖掉它的支撑。断甲之后回转更紧。"),
    ("熔城铸井","越堤熔弹","炉心喷发","ff9062","左堤可被母炉击破。钻开右堤底部的黑曜石引走熔岩，两岸都排空后熔弹停发。"),
    ("星核天文台","回响震脉","星钟逆转","ffe28f","钟声标记旧脚印，避开回响的落点。钟身前移后，别立刻回到它原来的位置。"),
]
GIANTS = {"B009","B014","B015","B016"}


def cue(events, name):
    [event] = [e for e in events if e['type']==name]
    return int(event['frame'])


def inspect(folder, key):
    proof=(folder/(key+".log")).read_text(encoding="utf8")
    require("ERROR:" not in proof and f"GATE SHOWCASE · {key} ·" in proof and " 0 failed" in proof, key)
    require("guardian clipped 0 pilot outside 0" in proof, "Framing "+key)
    src=folder/(key+".mp4")
    probe=json.loads(subprocess.check_output(["ffprobe","-v","error","-select_streams","v",
        "-show_entries","stream=width,height,nb_frames,r_frame_rate","-of","json",str(src)]))
    meta=probe['streams'][0]
    require((meta['width'],meta['height'],meta['r_frame_rate'])==(1280,720,"24/1"), key)
    frames=int(meta['nb_frames'])
    with (folder/(key+".events.tsv")).open(encoding="utf8") as f:
        events=list(csv.DictReader(f,delimiter="\t"))
    kill,burst,fade,end=(cue(events,n) for n in ("kill","burst","fade","end"))
    require(0<kill<burst<fade<end==frames-1, "Incomplete ending "+key)
    require(sum(e["type"]=="fx" for e in events)>=4, "Missing sound cues "+key)
    require(all(int(e['boss_hp'])==0 and float(e['hp'])>0 for e in events if e['type'] in ('kill','fade','end')),key)
    require(any(e['type']=="hit" and int(e["frame"])==kill for e in events),"No actual hit "+key)
    if key=="B014":
        require(len({e['name'] for e in events if e['type']=='plate'})==6, "Incomplete segmentation")
    else:
        require(any(e["type"]=="hunt" and e["name"].startswith("impact/") and len(e["name"])>7 for e in events),
                "No recorded pursuit impact "+key)
    return {"id":key,"name":ATLAS[key]['name'],"frames":frames,"kill":kill,"burst":burst,"fade":fade,"events":events}


def plate(folder, out, row):
    key=row['id']
    stage,attack,finale,accent,_=SCENES[KEYS.index(key)]
    tint="0x"+accent
    boundary=row["kill"]
    title=label(134,23,row['name'],30,WHITE).replace("Regular.ttc","Bold.ttc")
    tags=[f"pad=1280:800:0:80:{BG}",label(32,31,key,21,tint),title,
          label(375,29,stage,22,FOG), label(570,29,attack,22,tint)+f":enable='lt(n,{boundary})'",
          label(570,29,finale,22,tint)+f":enable='gte(n,{boundary})'",
          label("w-tw-33",30,"演出预览   ·   首领耐久已缩短",19,FOG)]
    for i,k in enumerate(KEYS):
        tags.append(f"drawbox={i*80}:77:78:3:{tint if k==key else '0x254156'}:t=fill")
    subprocess.run(FF+["-i",str(folder/(key+".mp4")),"-vf",",".join(tags),*ENC,str(out/(key+".mp4"))],check=True)


def score(rows,work):
    # Mix original sounds to their physics events, including the four
    # release cues from each creature's own choreography.
    base=ROOT/"game/audio"
    stride=RATE//FPS
    size=sum(r["frames"] for r in rows)*stride
    music=decode(base/"music/boss.ogg")
    music=music*(.060/max(.001,np.sqrt((music**2).mean())))
    mix=np.tile(music,((size+len(music)-1)//len(music),1))[:size].copy()
    fx={}
    bed=np.ones(size,dtype=np.float32)
    def place(name,offset,gain,pan=0.,speed=1.):
        key=(name,speed)
        if key not in fx:
            clip=decode(base/"fx"/(name+".wav"))
            if speed!=1.:
                x=np.arange(0,len(clip)-1,speed)
                clip=np.stack([np.interp(x,np.arange(len(clip)),side) for side in clip.T],axis=1).astype('f4')
            fx[key]=clip/max(.027,np.sqrt(np.mean(clip**2)))
        start=max(0,int(offset))
        n=min(size-start,len(fx[key]))
        if n>0:mix[start:start+n]+=fx[key][:n]*np.array([1-pan,1+pan],"f")*gain
    begin=0
    for row in rows:
        giant=row['id'] in GIANTS
        origin=next(float(e['x']) for e in row['events'] if e['type']=="shot")
        peak=begin+row["burst"]*stride
        left=max(0,peak-int(.56*RATE))
        right=min(size,peak+int(1.05*RATE))
        bed[left:right]=np.interp(np.arange(left,right),[left,peak-.06*RATE,peak+.13*RATE,right],[1.,.47,.5,1.])
        if giant:
            # A quiet sub-octave on the four massive impacts only.
            place("landing",peak,.09,speed=.62)
            place("blast",peak+.065*RATE,.075,speed=.66)
            place("break2",peak+.27*RATE,.045,.20,.81)
        for i,e in enumerate(row["events"]):
            pos=begin+int(e["frame"])*stride
            kind=e['type']
            pan=float(np.clip((float(e["x"])-origin)/440,-.32,.32))
            if kind=="shot":place("shoot2" if i%3==0 else "shoot",pos,.018,pan)
            elif kind=="hit":place("hit3" if i%2 else "hit2",pos,.014,pan)
            elif kind=="charge":place("charge",pos,.039,pan)
            elif kind=="strike":place("blast",pos,.062,pan)
            elif kind=="plate":place("break2",pos,.067,pan)
            elif kind=="parry":place("riposte",pos,.040,pan)
            elif kind=="hurt":place("hurt2",pos,.03)
            elif kind=="kill":place("win",pos,.033,pan)
            elif kind=="fx":place(e["name"],pos,.087 if abs(pos-peak)<2*stride else .054,pan)
        begin+=row["frames"]*stride
    mix+=(bed[:,None]-1.)*np.tile(music,((size+len(music)-1)//len(music),1))[:size]
    mix[:RATE//6]*=np.linspace(0,1,RATE//6)[:,None]
    mix[-RATE:]*=np.linspace(1,0,RATE)[:,None]
    np.tanh(mix*1.28).astype("<f4").tofile(work/"master.raw")


def assemble(rows,work,dest):
    index=[';FFMETADATA1','title=深渊厨房 · 古门十六景']
    start=0
    for row in rows:
        row["start"]=start
        end=start+row["frames"]
        index.extend(["[CHAPTER]",f"TIMEBASE=1/{FPS}",f"START={start}",f"END={end}",
                      "title="+row["id"]+" "+row["name"]])
        start=end
    (work/"chapters").write_text("\n".join(index)+"\n",encoding="utf-8")
    (work/"list").write_text("".join(f"file '{row['id']}.mp4'\n" for row in rows))
    score(rows,work)
    movie=dest/"古门十六景.mp4"
    subprocess.run(FF+["-f","concat","-safe","0","-i",str(work/"list"),
                       "-f","f32le","-ar",str(RATE),"-ac","2","-i",str(work/"master.raw"),
                       "-f","ffmetadata","-i",str(work/"chapters"),"-map","0:v","-map","1:a",
                       "-map_metadata","2","-map_chapters","2","-c:v","copy","-c:a","aac",
                       "-b:a","160k","-movflags","+faststart",str(movie)],check=True)
    subprocess.run(FF+["-i",str(movie),"-vf","scale=896:560:flags=lanczos","-threads","2",
                       "-c:v","libx264","-preset","veryfast","-crf","24","-pix_fmt","yuv420p",
                       "-c:a","aac","-b:a","112k","-movflags","+faststart",str(dest/"gates.mp4")],check=True)
    (dest/"events.json").write_text(json.dumps(rows,ensure_ascii=False),encoding="utf-8")


def snapshot(path):
    raw=subprocess.check_output(FF+['-i',str(path),'-frames:v','1','-vf','scale=1088:612:flags=lanczos',
                    '-c:v','libwebp','-compression_level','3','-quality','85','-f','webp','-'])
    return "data:image/webp;base64,"+base64.b64encode(raw).decode("ascii")


def stills(folder, reference, key):
    cards={}
    if reference:
        cards['旧版']=snapshot(reference/(key+'.png'))
    for title,tag in [('追击',''),('终击','-finale'),('爆发','-burst')]:
        cards[title]=snapshot(folder/(key+tag+".png"))
    return cards


def gallery(dest,rows,stills_by_key):
    items=[]
    for row in rows:
        key=row["id"]
        stage,attack,ending,accent,tip=SCENES[KEYS.index(key)]
        items.append(dict(id=key,name=row["name"],stage=stage,attack=attack,ending=ending,
                          accent=accent,tip=tip,pics=stills_by_key[key],start=row['start']/FPS,
                          duration=(row['fade']-row['kill'])/FPS))
    template=Path(__file__).with_name("gate_showcase.html").read_text(encoding='utf8')
    page=template.replace("@DATA@",json.dumps(items,ensure_ascii=False).replace('</','<\\/'))
    (dest/"古门十六景.html").write_text(page,encoding='utf8')


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("clips",type=Path)
    p.add_argument("dest",type=Path)
    p.add_argument("--previous",type=Path,help="Directory with M13 B001.png to B016.png")
    args=p.parse_args()
    args.dest.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory() as tmp:
        work=Path(tmp)
        rows=[]
        stills_by_key={}
        for key in KEYS:
            item=inspect(args.clips,key)
            plate(args.clips,work,item)
            stills_by_key[key]=stills(args.clips,args.previous,key)
            rows.append(item)
        assemble(rows,work,args.dest)
        gallery(args.dest,rows,stills_by_key)


if __name__=="__main__":
    main()
