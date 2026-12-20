"""Build an offline M13 evidence page from archived results or new Godot logs."""
import argparse
import base64
import csv
import json
import re
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
DATA = HERE.parents[1] / 'docs/balance/m13.json'


def read(logs, name):
    text = (logs / (name+'.log')).read_text(encoding='utf-8')
    assert not re.search(r'(ERROR:|SCRIPT ERROR|Assertion failed|Parse Error)', text), name
    assert re.search(r'(?<!\d)0 failed', text), name
    return text.splitlines()


def extract(lines, marker):
    matches = [json.loads(s.removeprefix(marker)) for s in lines if s.startswith(marker)]
    assert matches, marker
    return matches


def collect(logs):
    data = {}
    for name in ['king','stationary','boost','boost_idle']:
        data[name], = extract(read(logs,name),'TRIAL ')
    for name in ['worm','worm_idle','prior']:
        rows = read(logs,name)
        data[name], = extract(rows,'GATE RESULT ')
        if name == 'worm':
            # The pilot logs changes in state as well as periodic checkpoints.
            samples = []
            count = 0
            for line in rows:
                hit = re.search(r'^GATE \d+ · t ([\d.]+) .*? boss (\d+) .*? plate (\[.*?\]) fire ([\d.]+)',line)
                if not hit:
                    continue
                elapsed,hp,plates,fire = hit.groups()
                broken = json.loads(plates).count(0)
                if not samples or float(elapsed)-samples[-1][0] >= 30 or broken != count:
                    samples.append([float(elapsed),int(hp),float(fire),broken])
                    count = broken
            assert len(samples)>10
            data[name]['trace']=samples+[[data[name]['elapsed'],0,data[name]['effective'],6]]
    data['queen_idle'],data['queen']=extract(read(logs,'queen'),'WARD RESULT ')
    data['stress']=[extract(read(logs,'equip'+str(i)),'TRIAL ')[0] for i in range(3)]
    data['routes']=extract(read(logs,'supply'),'SUPPLY ROUTE ')
    read(logs,'support')
    data['resources']=json.loads((logs/'support.json').read_text(encoding='utf-8'))
    data['duels']=extract(read(logs,'elite'),'DUEL ')
    return data


def verify(data):
    k,s,b,a = (data[x] for x in ['king','stationary','boost','boost_idle'])
    for actor in [k,b]:
        assert actor['won'] and actor['restored'] and actor['claw']==actor['wall']==0
        assert actor['hits']<=actor['fired'] and actor['combat']>=actor['output']>=600
    assert not k['isolated'] and not s['isolated'] and k['planet']==s['planet']==42
    assert (k['health'],k['air'],k['rank'])==(s['health'],s['air'],s['rank'])
    assert s['died'] and a['died'] and not s['won'] and not a['won']
    assert len(k['patterns'])==12
    assert all(x['won'] and x['restored'] and x['output']>=600 and not x['isolated']
               and x['stress']['kit']==i and x['stress']['missed']==6 for i,x in enumerate(data['stress']))
    assert len(data['routes'])==4 and {x['slot'] for x in data['routes']}=={0,1,2}
    assert all(x['credits']>=0 and x['levels'][x['slot']]==2 for x in data['routes'])
    lab=data['resources']
    assert len(lab['trials'])==40 and len(lab['magazines'])==12
    assert lab['assumptions']['hit_bins']==[r[6] for r in k['trace'] if r[0]>0]+[k['hits']]
    worm = data['worm']
    assert worm['victory'] and worm['core']==1 and worm['damage']==worm['initial']
    assert worm['elapsed']>=worm['effective']>=600 and worm['shots']>=worm['hits']
    assert data['worm_idle']['fixed'] and data['worm_idle']['core']==0 and data['worm_idle']['hp']==0
    assert data['queen']['won'] and data['queen']['effective']>=600 and data['queen']['remaining']==0
    assert data['queen_idle']['stationary'] and data['queen_idle']['hp']==0 and not data['queen_idle']['won']
    assert len({(r['set'],r['depth'],r['move']) for r in data['duels']})==18
    assert all(r['move']==r['win'] for r in data['duels'])


def build(args):
    data = collect(args.logs) if args.logs else json.loads(args.record.read_text(encoding='utf-8'))
    verify(data)
    payload = json.dumps(data,ensure_ascii=False)
    result = json.loads(subprocess.check_output(['node', HERE/'siege.js'],input=payload,text=True))
    if args.logs:
        args.record.write_text(json.dumps(data,ensure_ascii=False,indent=1)+'\n',encoding='utf-8')
    out = args.out
    out.mkdir(parents=True,exist_ok=True)
    with (out/'时长模拟.csv').open('w',encoding='utf-8-sig',newline='') as f:
        writer=csv.writer(f)
        writer.writerow(['路线','版本','P05 分','中位分','P95 分','未完成','模拟数'])
        for row in result:
            for key in ('m12','m13'):
                writer.writerow([row['label'],key.upper(),*[round(row[key][r],3) for r in ('p05','p50','p95')],row[key]['stops'],10000])
            print(row['label'],round(row['m12']['p50'],2),round(row['m13']['p50'],2))
    template=(HERE/'siege.html').read_text(encoding='utf-8')
    movie='data:video/mp4;base64,'+base64.b64encode(args.clip.read_bytes()).decode() if args.clip else ''
    html=template.replace('@RESULTS@',payload).replace('@SIM@',json.dumps(result,ensure_ascii=False))
    images={}
    if args.photos:
        for img in args.photos.glob('*.jpg'):
            images[img.stem]='data:image/jpeg;base64,'+base64.b64encode(img.read_bytes()).decode()
    html=html.replace('@ART@',json.dumps(images)).replace('@MOVIE@',movie)
    (out/'深渊交锋.html').write_text(html,encoding='utf-8')
    (out/'战斗记录.json').write_text(payload,encoding='utf-8')


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('out',type=Path)
    cli.add_argument('--logs',type=Path,help='New Godot logs, see docs/QA.md')
    cli.add_argument('--record',type=Path,default=DATA)
    cli.add_argument('--clip',type=Path)
    cli.add_argument('--photos',type=Path)
    build(cli.parse_args())
