"""Rebuild the desktop UI type subset from a system Noto Sans CJK collection."""
from pathlib import Path
import sys
from fontTools import subset
from fontTools.ttLib import TTFont

root = Path(__file__).resolve().parents[1]
src = Path(sys.argv[1] if len(sys.argv)>1 else '/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc')
font = TTFont(src,fontNumber=2)
points = set(range(32,256)) | set(range(0x2000,0x206f)) | set(range(0x2190,0x2200))
points |= set(range(0x2500,0x2700)) | set(range(0xff01,0xffef)) | set(range(0x3000,0x3040))
for lead in range(0xa1,0xf8):
    for tail in range(0xa1,0xff):
        points.update(map(ord,bytes([lead,tail]).decode("gb2312","ignore")))
extra = set()
for ext in ('gd','json','tscn','godot'):
    for file in root.rglob('*.'+ext):
        if '.godot' in file.parts: continue
        extra.update(map(ord,file.read_text(encoding='utf8')))
print('Missing', ''.join(chr(x) for x in sorted(extra-set(font.getBestCmap())) if x>31))
points |= extra
o = subset.Options()
o.notdef_glyph = True
o.notdef_outline = True
o.name_IDs = ['*']
o.layout_features = ['kern']
sub = subset.Subsetter(options=o)
sub.populate(unicodes=points)
sub.subset(font)
font.save(root/'game/assets/fonts/NotoSC-Bold.otf')
