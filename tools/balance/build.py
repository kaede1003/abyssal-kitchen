"""Build offline playtime model and CSVs from the checked-in measurement set."""
import argparse
import base64
import csv
import json
import mimetypes
from pathlib import Path
import subprocess

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]


def uri(file):
    return 'data:'+mimetypes.guess_type(file)[0]+';base64,'+base64.b64encode(file.read_bytes()).decode()


def export(out,table,rows):
    with (out/(table+'.csv')).open('w',encoding='utf-8-sig',newline='') as f:
        csv.writer(f).writerows(rows)


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('dest',type=Path)
    cli.add_argument('--cover',type=Path,default=ROOT/'game/assets/mark.svg')
    cli.add_argument('--sample',type=Path,default=ROOT/'docs/balance/m7.json')
    args=cli.parse_args()
    out=args.dest
    out.mkdir(exist_ok=True,parents=True)
    raw=args.sample.read_text(encoding='utf-8')
    data=json.loads(raw)
    html=(HERE/'report.html').read_text(encoding='utf-8')
    html=html.replace('@MARK@',uri(ROOT/'game/assets/mark.svg')).replace('@IMAGE@',uri(args.cover))
    html=html.replace('@DATA@',json.dumps(data,ensure_ascii=False,separators=(',',':')).replace('<',r'\u003c'))
    html=html.replace('@MODEL@',(HERE/'model.js').read_text(encoding='utf-8'))
    (out/'时长推演.html').write_text(html,encoding='utf-8')
    result=json.loads(subprocess.check_output(['node',str(HERE/'sweep.js'),str(args.sample)]))
    (out/'模拟结果.json').write_text(json.dumps(result,ensure_ascii=False,indent=1)+'\n',encoding='utf-8')
    stats=[['情境','样本','完成','截断','P5分钟','P50分钟','P90分钟','P95分钟','P99分钟','压力情境分钟','平均死亡','平均撤退','平均额外补给夜','完成者10小时占比']]
    for name,r in result['cases'].items():
        stats.append([name,r['n'],r['count'],r['censored']]+[round(r[k]/60,2) if r[k] else '未完成' for k in ('p05','p50','p90','p95','p99','stress')]+[round(r[k],3) for k in ('deaths','retreats','extraDays','hours10')])
    export(out,'模拟分位数',stats)
    cash=[['策略','星种','性质','下潜','普通补给','晚市倍率','井下秒','营业操作秒','召回秒','小票秒','转场秒','演出秒','计时合计秒','星币余额','采购及升级操作数','装备','防护']]
    for k,v in data['routes'].items():
        a=v['info']
        if 'total' not in a:continue
        cash.append([result['names'][k],a['seed'],'正式故事' if a['seed']==42 else '变更地图种子试验']+
                    [round(a[j],3) for j in ('days','supply','speed','dive','service','recall','bill','fades','cinema','total','bank','upgrades_and_trades')]+
                    [json.dumps(a[j],ensure_ascii=False) for j in ('equipment','protection')])
    export(out,'完整路线计时',cash)
    export(out,'无尽首飞35图',[['星种','宽','深','气候编号','地质','下潜','井下秒','营业操作秒','含召回小票转场秒','本地章节']]+
           [[m['seed'],m['width'],m['height'],m['climate'],m['rules'],m['days'],round(m['dive'],3),m['service'],m['takeoff'],'、'.join(ch['title'] for ch in m['chapters'])] for m in data['maps']])
    for row in stats:print(*row)


if __name__=='__main__':
    main()
