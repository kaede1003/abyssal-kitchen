"""M13 reel. Label fixtures separately from field replays. Mix local game audio."""
import argparse
from pathlib import Path
import subprocess
import tempfile
import numpy as np
from tidefilm import BG, FF, ENC, header

GAME=Path(__file__).resolve().parents[2]/'game/audio'
RATE=48000
# Source, first frame, count, label, scene, subtitle, recording method.
CUTS=[
    ('remains.mp4',0,249,'01','余烬','岩蟹倒地，晶翼蝠落水，熔岩加速风化','战斗实验室  ·  实速'),
    ('gates.mp4',0,288,'02','古门苏醒','断层吞掘者　／　垂冠果王　／　蚀月双生','演出测试  ·  实速'),
    ('01-locked.png',0,66,'03','回热涡轮','探索遗迹，命中时回收热量与弹药','战备预览  ·  截图'),
    ('03-feast.png',0,66,'03','星酵餐盒','端出私房菜，低耐久或缺氧时自动开餐','战备预览  ·  截图'),
    ('03-armor.png',0,66,'03','猎潮甲','狩猎获得图纸，成功闪避后蓄起护盾','战备预览  ·  截图'),
    ('reef-king.mp4',0,116,'04','负城巨螯','塔楼随甲壳浮起，起螯封住横道','出场演出  ·  实速'),
    ('strike.mp4',0,240,'05','沉城攻势','双铡　／　飞弩　／　裂堤　／　沉城锤','四段实战回放  ·  实速'),
    ('reef-king.mp4',116,140,'06','蜕壳放生','由分歧点钻开青锁，让沉城落回礁盘','结局演出  ·  实速'),
    ('reef-king.mp4',256,140,'06','破核取材','由同一分歧点射击红核，甲壳崩塌','结局演出  ·  实速')]


def audio(path):
    buf=subprocess.check_output(FF+['-i',str(path),'-vn','-ar',str(RATE),'-ac','2','-f','f32le','-'])
    return np.frombuffer(buf,'<f4').reshape(-1,2)


def mix(src,work):
    total=sum(c[2] for c in CUTS)*2000
    signal=np.zeros((total,2))
    score=audio(GAME/'music/battle.ogg')[:total]
    score=score*.053/max(1e-6,np.mean(score**2)**.5)
    stage=audio(src/'reef-king.mp4')
    out=0
    for idx,(file,start,count,*_) in enumerate(CUTS):
        end=out+count*2000
        if file=='reef-king.mp4':
            signal[out:end]=stage[start*2000:(start+count)*2000]
        else:
            signal[out:end]=score[out:end]
        if idx in [0,5,6,7,8]:signal[out:out+4800]*=np.linspace(0,1,4800)[:,None]
        if idx in [4,5,6,7,8]:signal[end-8400:end]*=np.linspace(1,0,8400)[:,None]
        out=end
    # These are editorial accents from the same sound bank. The camera and
    # animation track are untouched. The three story beats already have audio.
    effects=[(.2,'hit'),(.34,'break'),(2.7,'shoot'),(3.25,'splash'),(5.24,'blast'),
             (6.51,'charge'),(7.32,'hit'),(7.46,'break'),(8.1,'landing'),
             (10.5,'roar'),(12.91,'blast'),(15.05,'charge'),(16.66,'break'),
             (18.75,'roar'),(20.39,'blast'),(22.46,'servo'),(25.2,'bell'),(27.94,'seal')]
    for j,sound in enumerate(['blast','lash_crack','splash','landing']):
        effects.extend([(35.46+2.5*j,'shoot'),(36.34+2.5*j,sound)])
    for time,sound in effects:
        effect=audio(GAME/'fx'/(sound+'.wav'))
        i=round(time*RATE)
        signal[i:i+len(effect)]+=effect*min(.089/max(1e-5,np.mean(effect**2)**.5),2.3)
    np.tanh(signal).astype('<f4').tofile(work/'score.raw')


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('source',type=Path)
    cli.add_argument('target',type=Path)
    args=cli.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        work=Path(tmp)
        parts=[]
        for idx,(name,start,count,*title) in enumerate(CUTS):
            image=name.endswith('.png')
            opts=['-loop','1','-framerate','24'] if image else []
            filters=[f'trim=start_frame={start}:end_frame={start+count}','setpts=PTS-STARTPTS',
                     'scale=1280:720:flags=lanczos','setsar=1',f'pad=1280:800:0:80:{BG}',*header(*title)]
            out=work/f'{idx}.mp4'
            subprocess.run(FF+opts+['-i',str(args.source/name),'-vf',','.join(filters),*ENC,str(out)],check=True)
            parts.append(f"file '{out}'\n")
        mix(args.source,work)
        (work/'clips').write_text(''.join(parts))
        subprocess.run(FF+['-f','concat','-safe','0','-i',str(work/'clips'),'-f','f32le','-ar',str(RATE),
                           '-ac','2','-i',str(work/'score.raw'),'-c:v','copy','-c:a','aac','-b:a','160k',
                           '-movflags','+faststart',str(args.target)],check=True)


if __name__=='__main__':
    main()
