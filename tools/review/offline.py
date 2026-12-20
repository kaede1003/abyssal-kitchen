"""Embed a campaign MP4 and its chapter index into a self-contained review page."""
import argparse
import base64
import json
from pathlib import Path

PAGE = """<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>深渊厨房 · 黑匣子里的晚餐</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#0b101b;color:#f9ead3;font:16px/1.65 "Microsoft YaHei",system-ui,sans-serif}
main{max-width:1440px;margin:0 auto;padding:clamp(14px,3vw,60px)}
header,.foot,nav button{display:flex;gap:14px;align-items:center}header{margin:12px 0 30px}
h1{font:700 clamp(1.3rem,3vw,2.15rem)/1.3 serif;letter-spacing:.06em;margin:3px 0}
header span{color:#ffbc77;font-size:13px;letter-spacing:.18em}header img{width:60px;image-rendering:pixelated}
a{margin-left:auto;text-decoration:none;color:#121930;background:#ffd199;padding:8px 16px;border-radius:6px;font-weight:bold}
section{display:grid;grid-template-columns:minmax(0,1fr) 292px;gap:24px}video{display:block;width:100%;aspect-ratio:16/9;background:#03060e;box-shadow:0 13px 36px #0005}
h2{margin:0 0 12px;letter-spacing:.12em;font-size:15px;color:#a0ccb9}
aside{position:relative}nav{position:absolute;inset:34px 0 0;overflow:auto;scrollbar-color:#426172 transparent}
button{font:inherit;color:inherit;cursor:pointer;text-align:left;font-size:15px;border:none;background:none}
nav button{width:100%;padding:9px 10px;border-bottom:1px solid #1c2b3f}
button:hover,button[aria-current=true]{background:#1a3042;color:#ffdc96}
nav button[aria-current=true]{box-shadow:inset 3px 0 #f5bc6a}
time{color:#83bcb4;font:14px monospace}p{font-size:14px;color:#a7b4c7;margin:10px 0}
.foot{margin-top:22px;flex-wrap:wrap}.foot strong{margin-right:auto}.foot button{border:1px solid #314054;border-radius:5px;padding:4px 9px}
@media(max-width:870px){section{display:block}aside{margin-top:22px}nav{position:static;max-height:280px}header img{width:40px}a{padding:6px;font-size:14px}header span{letter-spacing:.03em}header{gap:8px}.foot{gap:6px}}
</style>
<main><header><img src="data:image/svg+xml;base64,@LOGO@" alt=""><div><span>深渊厨房　·　M6</span><h1>黑匣子里的晚餐</h1></div><a id="save" download="AbyssalKitchen-M6.mp4">保存 MP4</a></header>
<section><div><video controls playsinline preload="metadata" id="screen" src="data:video/mp4;base64,@MEDIA@"></video>
<div class="foot"><strong id="now">迫降与主厨设定</strong><button data-rate=".5">0.5×</button><button data-rate=".75">0.75×</button><button data-rate="1" aria-current="true">1×</button><button data-rate="1.5">1.5×</button></div>
<p>新档实机快放　·　@DIVES@ 次故事下潜　·　无尽新店</p>
<p>脚本操作同一存档，省略部分重复操作，音轨按游戏事件后期混合。可减速或从章节跳转。</p>
</div><aside><h2>航程记录</h2><nav aria-label="视频章节"></nav></aside></section></main>
<script>
const cuts=@CUTS@,video=document.querySelector("video"),list=document.querySelector("nav")
document.querySelector("#save").href=video.src
function two(x){return String(x).padStart(2,"0")}
const buttons=cuts.map(([s,title])=>{
 const b=document.createElement("button"),t=document.createElement("time")
 t.textContent=two(Math.floor(s/60))+":"+two(Math.floor(s%60))
 b.append(t,title)
 b.onclick=()=>{video.currentTime=s;video.play().catch(()=>{})}
 list.append(b)
 return b
})
let active=-1
function show(){
 let i=0
 while(i+1<cuts.length&&cuts[i+1][0]<=video.currentTime+.01)i++
 if(i===active)return
 if(active>=0)buttons[active].removeAttribute("aria-current")
 active=i
 const current=buttons[i]
 current.setAttribute("aria-current","true")
 if(!list.matches(":hover")&&!list.contains(document.activeElement))list.scrollTop=Math.max(0,current.offsetTop-buttons[0].offsetTop-list.clientHeight*.33)
 document.querySelector("#now").textContent=cuts[i][1]
}
video.addEventListener("timeupdate",show)
show()
const rates=document.querySelectorAll("button[data-rate]")
rates.forEach(b=>b.onclick=()=>{video.playbackRate=Number(b.dataset.rate)})
video.onratechange=()=>rates.forEach(b=>b.setAttribute("aria-current",String(Number(b.dataset.rate)===video.playbackRate)))
</script></html>"""


def build(video, out):
    meta = json.loads(video.with_suffix(".json").read_text(encoding="utf-8"))
    cuts = sorted((int(k) / meta["fps"], v) for k, v in meta["chapters"].items())
    if not cuts or cuts[0][0] != 0:
        raise ValueError("Missing first chapter")
    logo = Path(__file__).resolve().parents[2] / "game/assets/mark.svg"
    body = PAGE.replace("@LOGO@", base64.b64encode(logo.read_bytes()).decode())
    story = meta["events"][0]["planet"]
    dives = sum(e["planet"] == story and e["scene"].startswith("dive ") for e in meta["events"])
    body = body.replace("@DIVES@", str(dives))
    body = body.replace("@CUTS@", json.dumps(cuts).replace("<", r"\u003c"))
    head, tail = body.split("@MEDIA@")
    with out.open("wb") as page, video.open("rb") as src:
        page.write(head.encode())
        while chunk := src.read(3 * 1024 * 1024):
            page.write(base64.b64encode(chunk))
        page.write(tail.encode())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build(args.video, args.output)
