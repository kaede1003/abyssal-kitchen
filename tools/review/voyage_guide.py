"""Build the M17 offline chapter finder and the pack's UTF-8 projection guide.

Input: JSON written by tests/voyage_index.tscn after validating the .akrep.
"""
from pathlib import Path
import argparse
import csv
import json
from html import escape


def clock(ticks):
    s = ticks // 60
    return f'{s//3600}:{s//60%60:02d}:{s%60:02d}' if s >= 3600 else f'{s//60:02d}:{s%60:02d}'


def build(path, dest, replays):
    run = json.loads(path.read_text(encoding='utf-8'))
    rows = run['chapters']
    assert run['frames'] == sum(r[6] for r in rows) and run['story']['parts'] == 3
    assert len(rows) == rows[-1][0] and rows[-1][3] == 'endless'
    dest.mkdir(parents=True, exist_ok=True)
    replays.mkdir(parents=True, exist_ok=True)
    sections = dict(intro='漫画', base='地表', dive='下潜', dinner='晚市',
                    credits='片尾', ending='启航', space='星图', landing='着陆')
    data = []
    for n, _, title, mode, day, phase, ticks, seed, geology, port, tab, start in rows:
        assert 0 <= tab < ticks or tab == -1
        data.append([n, (n-1)//7+1, clock(start), title, sections[phase], clock(ticks),
                     clock(tab) if tab >= 0 else '', seed, geology, port])
    header = ['章号', '菜单页', '起点', '标题', '场景', '时长', '本章内打开地图', '星球种子', '地质种子', '矿区编号']
    with (dest/'Chapters.csv').open('w', encoding='utf-8-sig', newline='') as f:
        csv.writer(f).writerows([header, *data])
    highlights = []
    for term in ['风琴焙坊', '冰卵', '星镜', '双月星盘', '侧切钻冠', '复绕绞盘', '均压气阀', '昨日的餐桌', '最后的领航员', '蛛丝里的灯', '精调 · 石肺', '解冻花弦', '回声凿壁', '逆转螺旋', '炉前取鳞', '精调 · 鸣晶刃',
                 '余烬列车', '唤潮螺', '负城巨螯', '焰心果', '断层吞掘者', '制作名单', '新星球着陆']:
        row = next((r for r in data if term in r[3]), None)
        if row:
            highlights.append(row)
    runtime = clock(run['frames'])
    lines = [
        '深渊厨房 · 地心美食    |    横穿深渊    |    '+run['version'],
        '',
        '01  横穿深渊 · 从坠机到星海    '+runtime+'    '+str(len(rows))+' 章',
        '从新档录制的自动操作路线，按正常战斗、交易、下潜和经营规则运行。部分菜单由程序快速选择。',
        '在同版本游戏中按 F8、选片、回车。也可按 I 或将单独下载的 .akrep 拖入录像舱。',
        '空格暂停，+ / - 切换 0.25 至 8 倍速。点播放栏的片名选章，滚轮翻页，左右键换章。',
        '时间条跳到章节起点。R 从头开始，Esc 返回片库。请使用 M17 同版本游戏。',
        '剧情中主厨推绞盘或乘车去井口。飞船留在着陆坡，完成修复和剧情后才升空。',
        '无尽模式在片尾后开始，包含星图、着陆、飞船换井、首次下潜、晚市和次日清晨。',
        '',
        '02  八颗行星    每章在原地录制当地完整昼夜，建议用 8 倍速查看，再以正常速度欣赏天气与生物。',
        '03  五舰晚市    五份预置人员、食材和船型的独立营业演示，与主线存档分开。',
        '04  基地与远行    两份独立新档的短演示，先看剧情基地，再看自由飞行。',
        '',
        'Press F8 to open Replays. I imports an extracted .akrep. Space pauses, +/- adjusts speed.',
        'Click the title to choose a chapter. Scroll to turn pages. Esc returns to the library.',
        '',
        '重点章节',
        *[f'{r[0]:03d}    {r[2]:>8}    {r[3]}' for r in highlights],
        '',
        '01 放映目录    章号    时间    片名'
    ]
    for r in data:
        if r[0] % 7 == 1:
            lines.append(f'\n第 {r[1]} 页')
        lines.append(f"{r[0]:03d}    {r[2]:>8}    {r[3]}" + ('    Tab +'+r[6] if r[6] else ''))
    guide = ('\r\n'.join(lines)+'\r\n').encode('utf-8-sig')
    (replays/'放映指南.txt').write_bytes(guide)
    (dest/'Guide.txt').write_bytes(guide)
    title = f'{len(rows)} 章　·　{runtime}　·　{run["dive"]} 次下潜'
    template = Path(__file__).with_name('voyage_guide.html').read_text(encoding='utf-8')
    def short(row):
        text = row[3]
        if not text.startswith('第'):
            return text
        pieces = text.split(' · ')
        return pieces[2] if pieces[1] in ('精调', '遗迹', '古门', '千门沉城') else pieces[1]

    buttons = ''.join(f'<button data-chapter="{r[0]}"><b>{r[0]:03d}</b>{escape(short(r))}</button>' for r in highlights)
    view = template.replace('@@TITLE@@', escape(title)).replace('@@TAGS@@', buttons)
    view = view.replace('@@ROWS@@', json.dumps(data, ensure_ascii=False).replace('<',r'\u003c'))
    (dest/'Chapters.html').write_text(view, encoding='utf-8')
    print(title)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('index', type=Path)
    p.add_argument('dest', type=Path)
    p.add_argument('replays', type=Path)
    a = p.parse_args()
    build(a.index, a.dest, a.replays)
