extends "res://tests/depth_events.gd"
## From the very first drill cut through defeat, cloning, dinner and
## a second dive for the same cargo. All waiting runs on the game clock.
const Shift=preload("res://game/food/shift.gd")
var deck:=preload("res://game/replay/capture.gd").new()
var output:=""


func _part(label:String)->bool:
	Game.replay_sink=null
	if not deck.part.is_empty() and not check(deck.seal(),deck.failed):return false
	if not check(deck.begin(Game.s.phase),"Part "+label):return false
	deck.part.title=label
	if Game.s.phase=="dive":Game.replay_sink=deck
	return true


func _down()->void:
	d.advance(DT,0,true,false,Vector2.DOWN)


func _voyage()->void:
	Game.new_game("story",42)
	Game.go("base")
	if not check(Game.start_dive(),"Normal equipment"):return
	if not _part("开井与采集"):return
	mount()
	for i in 300:
		_down()
		if d.depth>=7 and not Game.s.bag.is_empty():break
	print("SALVAGE ",d.actor," cargo ",Game.s.bag," O2 ",d.oxygen)
	if not check(d.depth>0 and not Game.s.bag.is_empty(),"Harvest before danger"):return
	key(KEY_TAB)
	for t in 82:deck.event("hold",[])
	key(KEY_TAB)
	var items:Dictionary=Game.s.bag.duplicate()
	for i in 13500:
		if d.hp<=0.:break
		d.advance(DT)
	if not check(d.card=="death" and not Game.s.world.lost.is_empty(),"Death and real cargo loss"):return
	print("LOST ",d.death_cause," ",Game.s.world.lost)
	for i in 160:deck.event("hold",[])
	key(KEY_ENTER)
	d.free()
	if not check(Game.s.phase=="base" and Game.s.debrief.dead,"Clone returns home"):return
	if not _part("克隆舱 · 遗失货物"):return
	deck.part.ticks=180
	deck.event("key",[KEY_ENTER])
	if not check(Game.start_dinner(),"Start service") or not _part("晚市 · 应急餐"):return
	deck.part.extra["driver"]="story"
	var shift:=Shift.new()
	var id:String=shift.best_dish()
	shift.select(id)
	deck.part.ticks=30
	deck.event("key",[KEY_1+Shift.DISHES.find(id)])
	deck.part.ticks=90
	deck.event("key",[KEY_ENTER])
	deck.part.ticks+=1
	shift.begin()
	for i in 900:
		if shift.d.stage=="report":break
		deck.event("story",["serve"])
		shift.choose()
		shift.advance(.2)
		deck.part.ticks+=12
	if not check(shift.d.stage=="report","A complete dinner"):return
	deck.part.ticks+=92
	deck.event("key",[KEY_ENTER])
	Game.finish_dinner(shift.d.report)
	if not _part("次日 · 重返原井"):return
	deck.part.ticks=100
	deck.event("key",[KEY_ENTER])
	if not check(Game.start_dive(),"Second dive") or not _part("寻回背包与收绳"):return
	mount()
	for i in 400:
		if d.near_cache>=0:break
		_down()
	if not check(d.near_cache>=0,"Lost sack in reach"):return
	d.collect_cache()
	if not check(Game.s.achievements.has("recover"),"Lost cargo recovered"):return
	for id_key in items:
		if not check(Game.count(id_key,true)>=items[id_key],"Restored "+id_key):return
	key(KEY_B)
	for t in 130:deck.event("hold",[])
	key(KEY_B)
	key(KEY_R)
	for t in 46:deck.event("hold",[])
	key(KEY_ENTER)
	for i in 120:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	if not check(Game.s.phase=="base" and not Game.s.debrief.dead,"Banked haul"):return
	if not _part("仓库 · 货物入库"):return
	deck.part.ticks=180
	var ok:=deck.export_to(output,"克隆与寻回 · 两次下潜")
	check(ok,deck.failed)
	print("RECORD ",deck.writer.info.total," ",deck.writer.info.parts.size()," parts")


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	if check(output.is_absolute_path(),"Need --output"): _voyage()
	Game.replay_sink=null
	if is_instance_valid(d):d.free()
	await Sound.shutdown()
	print("SALVAGE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
