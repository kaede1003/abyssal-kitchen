"""Reduce accepted Godot runs into the input to model.js. Use --help for the file layout."""
from pathlib import Path
import argparse
import csv
import json
import re


def read(path):
    text = path.read_text(encoding='utf-8-sig')
    if re.search(r'ERROR:|SCRIPT ERROR|Assertion failed|Parse Error', text):
        raise ValueError(f'Engine error in {path}')
    if not re.search(r'(?<!\d)0 failed', text):
        raise ValueError(f'No success marker in {path}')
    return text


def records(path, prefix):
    return [json.loads(line[len(prefix):]) for line in read(path).splitlines() if line.startswith(prefix)]


def campaign(path):
    log = read(path)
    if not re.search(r'STORY CAMPAIGN . \d+ checks \| 0 failed', log):
        joins = list(re.finditer(r'^RESUME (\d+) · day (\d+) · (\w+)$', log, re.M))
        end = 10 if "Field time " in log else 6
        def linked(m):
            start = log[:m.start()]
            return (f"CHECKPOINT {m[1]} · {m[3]}" in start
                    and f"MORNING {m[1]} · day {m[2]} ·" in start)
        if not (joins and all(linked(m) for m in joins)
                and f"MORNING {end} · day 2 ·" in log and f"CHECKPOINT {end} · " in log
                and "ENDLESS " in log and "STORY PREVIEW" in log):
            raise ValueError(f'Incomplete playthrough in {path}')
    story = log.split('STORY days ')[0]
    results = records(path, 'CREDIT_CLOCK ')
    if results:
        info = results[0]
        assert len(results) == 1
        assert abs(info['total'] - sum(info[k] for k in ['dive','service','recall','bill','fades','cinema'])) < .001
    else:
        a = re.search(r'STORY days (\d+) dives (\d+) nights (\d+) earned (\d+) spent (\d+).*dinner s ([\d.]+) dive s ([\d.]+)', log)
        b = re.search(r'Commissions (\d+) plain supply dives (\d+)', log)
        assert a and b and a[2]==a[3] and 'ENDLESS ' in log
        n = int(a[2])
        info = dict(days=n, seed=42, dive=float(a[7]), shift=float(a[6]), service=float(a[6]),
                    awards=int(b[1]), supply=int(b[2]), sales=int(a[4]), paid=int(a[5]), speed=1)
    visits = {}
    for n,goal,depth,hp,elapsed in re.findall(r'^Dive (\d+) · goal (\d+) · depth (\d+) · HP (\d+) t ([\d.]+)',story,re.M):
        visits[int(n)] = dict(goal=int(goal), depth=int(depth), hp=int(hp), dive=float(elapsed))
    for n,served,earned,cash,yeast,seconds,port in re.findall(r'^D(\d+) · .* served (\d+) earned (\d+) cash (\d+) clues \d+ yeast (\d+) · service s ([\d.]+) · .* district (\d+)',story,re.M):
        visits[int(n)].update(guests=int(served),earned=int(earned),cash=int(cash),yeast=int(yeast),shift=float(seconds),port=int(port))
    rows = [visits[i+1] for i in range(info['days'])]
    assert len(visits)==info['days'] and sum(r['earned'] for r in rows)==info['sales']
    assert abs(sum(r['dive'] for r in rows)-info['dive'])<.051*len(rows)+.06
    assert abs(sum(r['shift'] for r in rows)-info['shift'])<.006*len(rows)+.06
    return dict(info=info,rows=rows)


def table(path):
    with path.open(encoding='utf-8-sig',newline='') as f:
        return list(csv.reader(f))[1:]


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('output',type=Path)
    cli.add_argument('--sizes',type=Path,required=True,help='planet_clock --sizes log')
    cli.add_argument('--plans',type=Path,required=True,help='planet_clock --sizes --manifest log')
    cli.add_argument('--shifts',type=Path,required=True,help='shift_pace CSV')
    cli.add_argument('--treks',type=Path,required=True,help='hidden_cache district timings CSV')
    cli.add_argument('--route',nargs=2,action='append',required=True,metavar=('ID','LOG'))
    args=cli.parse_args()
    data={'routes':{name:campaign(Path(path)) for name,path in args.route}}
    stages=['初期','中期','后期','后期加厨师']
    shifts={}
    for r in table(args.shifts):
        shifts[f'{stages.index(r[0])}/{r[2]}/{r[3]}']=[float(r[5]),int(r[12]),int(r[16]),int(r[18]),int(r[9]),int(r[17])]
    assert len(shifts)==60
    data['shifts']=shifts
    data['treks']=[dict(seed=r[0],port=int(r[1]),depth=int(r[4]),span=int(r[5]),dive=float(r[6]),cross=float(r[7])) for r in table(args.treks)]
    maps=records(args.sizes,'PLANET_CLOCK ')
    plans={r['seed']:r['chapters'] for r in records(args.plans,'MAP_PLAN ')}
    assert len(maps)==35 and len({(m['width'],m['height']) for m in maps})==35
    for m in maps:
        assert m['finish']
        m['chapters']=plans[m['seed']]
        m['takeoff']=round(m['dive']+m['service']+m['bill']+.65*m['days']+.4*(4*m['days']+3),3)
    data['maps']=sorted(maps,key=lambda row:row['takeoff'])
    args.output.write_text(json.dumps(data,ensure_ascii=False,indent=1)+'\n',encoding='utf-8')


if __name__=='__main__':
    main()
