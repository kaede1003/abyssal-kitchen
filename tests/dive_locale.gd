extends Node
## Validate real assembled HUD strings, including the multi-line hints the
## player actually sees. The source values stay Chinese on every replay.
const Dive=preload("res://game/world/expedition.gd")
const Regions=preload("res://game/world/habitats.gd")
const UI=preload("res://game/ui/ui.gd")
var checks:=0
var failures:=0

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var saved:=L10n.current
	Game.new_scenario("story",43)
	Game.go("base")
	Game.start_dive()
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	var chinese:=RegEx.create_from_string("[一-龥]")
	var samples:=[]
	for weapon in Dive.Arsenal.WEAPONS:
		Dive.Arsenal.fit(Game.s,weapon,["ward","focus"],3)
		d.hud._tooltips()
		samples.append(d.hud._regions.weapon.tooltip_text)
		if weapon in Dive.Arsenal.MODES:
			d.projectiles.toggle(d)
			d.hud._tooltips()
			samples.append(d.hud._regions.weapon.tooltip_text)
	for key in ["health","air_stat","chef","rope","medals","pack","med","air","bomb","map","return","drill"]:
		samples.append(d.hud._regions[key].tooltip_text)
	for key in ["背包空空","正在补氧","毒水  −5 / 秒","机械臂锁止  1.2 s","重生","返航","换装","镜钳岩蟹","焚脉傀儡","古门情报","主厨机体"]:
		samples.append(key)
	var original:=Game.s.duplicate(true)
	for code in L10n.CODES:
		L10n._activate(code)
		var before:=failures
		for src in samples:
			var text:=L10n.t(src)
			check(not text.is_empty() and not text.contains("{0}"),code+" template "+text)
			if code=="zh_CN":check(text==src,"Original script unchanged")
			elif code not in ["zh_TW","ja"]:
				check(not chinese.search(text),code+" untranslated "+text)
		for name_text in Regions.NAMES.slice(1)+["地表井口"]:
			var label:=L10n.t(name_text)
			var px:=L10n.fit(UI.FONT,label,120,22,10)
			var width:=UI.FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			check(width<=122,code+" map heading "+label+" width "+str(width))
		check(Game.s==original,"Locale leaves simulation untouched")
		print("DIVE LANG ",code," · ",failures-before," mismatches")
	L10n._activate(saved)
	d.free()
	await Sound.shutdown()
	print("DIVE LOCALE · ",checks," checks | ",failures," failures")
	get_tree().quit(int(failures>0))
