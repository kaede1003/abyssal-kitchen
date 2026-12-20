"""Copy just the shipped game to an isolated review project and add earned checkpoints."""
from pathlib import Path
import sys
import shutil
import hashlib
import json
import re

root = Path(__file__).resolve().parents[2]
samples, project = (Path(path).resolve() for path in sys.argv[1:3])
if project.exists():
    raise SystemExit('Choose a new review project directory')
project.mkdir(parents=True)
for directory in ('game','extensions'):
    shutil.copytree(root/directory,project/directory)
for file in ['project.godot','export_presets.cfg']:
    shutil.copy2(root/file,project/file)
review=project/'review'
review.mkdir()
for i,stage in enumerate(['space','dinner','dive'],1):
    path=samples/f'voyage-{i}.sav'
    digest,body=path.read_bytes().split(b'\n',1)
    assert hashlib.sha256(body).hexdigest()==digest.decode('ascii')
    data=json.loads(body)
    assert data['phase']==stage and data['seed_id']==44
    assert (data['stock']['yeast']>=1 and data['shop']['hangar']>=1)
    if i==1:
        assert data['prepaid']==3 and data['fuel']>=2 and data['story_complete']
    elif i==3:
        assert data['dive']['deepest']==44 and data['clues']==3 and not data['boss_dead']
    shutil.copy2(path,review/path.name)
well=samples.parent/'well'/'voyage-1.sav'
digest,body=well.read_bytes().split(b'\n',1)
assert hashlib.sha256(body).hexdigest()==digest.decode('ascii')
data=json.loads(body)
assert data['phase']=='dive' and data['seed_id']==42 and data['day']==1 and data['world']['geology']==2
assert 6<=data['dive']['deepest']<=8 and data['dive']['hp']>0 and not data['boss_dead']
(review/'well').mkdir()
shutil.copy2(well,review/'well'/well.name)
shutil.copy2(Path(__file__).with_name('shortcuts.gd'),review/'shortcuts.gd')
def replace(file,old,new,count=1):
    f=project/file
    s=f.read_text(encoding='utf-8')
    assert s.count(old)==count,(file,old)
    f.write_text(s.replace(old,new),encoding='utf-8')
replace('game/main.gd','res://game/screen/title.gd','res://review/shortcuts.gd')
replace('project.godot','custom_user_dir_name="AbyssalKitchenTides"','custom_user_dir_name="AbyssalKitchenTidesReview"')
replace('project.godot','深渊厨房：地心美食','深渊厨房：地心美食 · 体验档',2)
title=re.search(r'"(Abyssal Kitchen M\d+)"',(project/'project.godot').read_text(encoding='utf-8'))
assert title, 'Missing English milestone title'
replace('project.godot',title.group(1),title.group(1)+' Review')
replace('export_presets.cfg','game.abyssalkitchen.tides','game.abyssalkitchen.tides.review')
replace('export_presets.cfg','extensions/*.kitchen.json','review/*.sav,review/well/*.sav,extensions/*.kitchen.json',3)
print(project)
