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
	Game.new_game("story",42)
	Game.go("base")
	Game.start_dive()
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	var chinese:=RegEx.create_from_string("[一-龥]")
	var samples:=["潮印 2","热餐 4 份","蓄热 1.5 秒","缓冲就绪","深入或击中守卫开战","破绽","击落金弩断追击","挥刃反击"]
	samples.append_array(preload("res://game/world/gate_awakening.gd").SENSE.slice(1))
	samples.append_array(preload("res://game/world/gate_counter.gd").TELL.slice(1))
	samples.append_array(["唤潮螺 +1","获得唤潮螺  ·  5 选守卫，4 召唤","下潜至 12 米可获得唤潮螺",
		"进入地下后可吹响唤潮螺","先完成当前遭遇，再吹响唤潮螺","附近没有空地，去开阔处吹螺","吞掘炽光",
		"守卫正在追击，连按两次 4 可脱战","再按 4 脱战，不消耗唤潮螺","已甩开守卫","岩壁隔断了追击"])
	for n in range(1,17):
		var label:String=Dive.Fauna.Wardens.Records.row("B%03d"%n).name
		samples.append("唤潮螺  ·  "+label)
		samples.append("地下遭遇  ·  "+label)
		samples.append("击退守卫  ·  "+label)
		samples.append(label+"\n"+(Dive.Fauna.Wardens.ADVICE[n] if n!=14 else "打断发光节甲后击头。横冲前上喷或收绳。"))
	for weapon in Dive.Arsenal.WEAPONS:
		Dive.Arsenal.fit(Game.s,weapon,["ward","focus"],3)
		d.hud._tooltips()
		samples.append(d.hud._regions.weapon.tooltip_text)
		if weapon in Dive.Arsenal.MODES:
			d.projectiles.toggle(d)
			d.hud._tooltips()
			samples.append(d.hud._regions.weapon.tooltip_text)
	for key in ["health","air_stat","chef","rope","medals","pack","med","air","bomb","map","return","drill","conch","conch_target"]:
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
		for n in range(1,17):
			var src:String=Dive.Fauna.Wardens.Records.row("B%03d"%n).name
			var lines:=preload("res://game/world/shell_dock.gd").title_lines(src)
			check(" ".join(lines)==L10n.t(src),code+" complete shell target "+src)
			for line in lines:
				var px:=L10n.fit(UI.FONT,line,117,17 if lines.size()==1 else 13,10)
				var width:=UI.FONT.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
				check(width<=120,code+" shell target "+line+" width "+str(width))
		check(Game.s==original,"Locale leaves simulation untouched")
		print("DIVE LANG ",code," · ",failures-before," mismatches")
	L10n._activate(saved)
	d.free()
	await Sound.shutdown()
	print("DIVE LOCALE · ",checks," checks | ",failures," failures")
	get_tree().quit(int(failures>0))
