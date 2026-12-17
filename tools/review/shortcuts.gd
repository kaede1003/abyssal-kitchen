extends "res://game/screen/title.gd"
## Alternative title for the isolated review build only. A chosen route is a
## normal, resumable game. Immutable copies of the four starting saves are
## never used directly for play and never touch a player's main profile.
const LABELS := ["星际试飞","第三夜开店","古门下潜","荧苔浅井"]
const HINTS := ["通关后的星图","有机库的晚市","地下 44 米，三级牵引绳","第一天 · 石龛、铜矿床与蓄水池"]
const WELL := "user://well"

func _ready() -> void:
	Game.storage.folder="user://"
	super._ready()

func _slot(which:int)->int:
	return 1 if which==4 else which

func _folder(which:int)->void:
	Game.storage.folder=WELL if which==4 else "user://"
	if which==4:DirAccess.make_dir_recursive_absolute(WELL)

func _menu() -> void:
	UI.clear(layer)
	buttons=[]
	var sequence:=[4,2,3,1]
	var actions: Array=[_pick.bind(4),_pick.bind(2),_pick.bind(3),_pick.bind(1),_settings,_quit]
	var names:=[LABELS[3],LABELS[1],LABELS[2],LABELS[0],"游戏设置","退出游戏"]
	for i in range(actions.size()):
		var b:=UI.button(layer,names[i],Rect2(183,337+i*60,308,52),actions[i],"bare",36)
		b.add_theme_font_override("font",Instruments.TYPE)
		b.add_theme_constant_override("outline_size",9)
		if i<sequence.size(): UI.tip(b,HINTS[sequence[i]-1])
		b.mouse_entered.connect(_select.bind(i))
		buttons.append(b)
	cursor=UI.icon(layer,"arrow",Vector2(-60,0),3.5)
	Instruments.label(layer,"独立体验档",Rect2(84,703,510,52),24,UI.SKY,UI.CENTER,6)
	_select(0,false)

func _pick(which:int) -> void:
	_folder(which)
	if not Game.storage.exists(_slot(which)):
		_fresh(which)
		return
	modal=UI.layer(self,UI.RECT,true)
	UI.swatch(modal,UI.RECT,Color("050d1ec0"))
	var p:=UI.panel(modal,Rect2(365,236,710,338))
	var live:Dictionary=Game.storage.load_slot(_slot(which))
	UI.label(p,LABELS[which-1],Rect2(48,34,480,60),32)
	UI.button(p,"返回",Rect2(546,37,117,46),handle_back,"quiet",19)
	var text:="存档无法读取" if live.is_empty() else "%s   ·   第 %d 天   /   %s" % [live.planet,live.day,Game.PHASE_NAMES[live.phase]]
	UI.label(p,text,Rect2(48,116,618,53),23,UI.SKY)
	var b:=UI.button(p,"继续",Rect2(48,215,298,68),_load_checkpoint.bind(which),"primary")
	b.disabled=live.is_empty()
	UI.button(p,"重玩片段",Rect2(364,215,298,68),_replace.bind(which))

func _replace(which:int) -> void:
	UI.clear(modal)
	UI.swatch(modal,UI.RECT,Color("050d1ec0"))
	var p:=UI.panel(modal,Rect2(374,252,692,306))
	UI.label(p,"重玩「%s」？" % LABELS[which-1],Rect2(46,37,596,56),30)
	UI.label(p,"将替换这个片段的体验进度。",Rect2(46,105,596,54),22,UI.DIM)
	UI.button(p,"取消",Rect2(46,203,285,62),handle_back)
	UI.button(p,"重新开始",Rect2(359,203,285,62),_fresh.bind(which),"danger")

func _load_checkpoint(which:int) -> void:
	_folder(which)
	if not Game.read_slot(_slot(which)):
		Game.notice("没有找到这个片段")

func _fresh(which:int) -> void:
	var master:=Game.Storage.new()
	_folder(which)
	master.folder="res://review/well" if which==4 else "res://review"
	var data:=master.load_slot(_slot(which))
	if data.is_empty() or not Game.storage.write(_slot(which),data,true):
		Game.notice("无法建立体验存档")
		return
	_load_checkpoint(which)
