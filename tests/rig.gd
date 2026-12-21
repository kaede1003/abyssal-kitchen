extends Node
## Real workshop key route, atomic storage bills, persistence at three
## charge phases, and legacy compatibility. Fixtures are never pilot inputs.
const Rig=preload("res://game/core/rig.gd")
const Camp=preload("res://game/screen/camp.gd")
const UI=preload("res://game/ui/ui.gd")
const Dive=preload("res://game/world/expedition.gd")
const Track=preload("res://game/replay/story_track.gd")
var checks:=0
var failed:=0
var shots:=""


func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(note)


func _shot(id:String)->void:
	if shots.is_empty() or DisplayServer.get_name()=="headless":return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(shots.path_join(id+".png"))==OK,"Screenshot "+id)


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.autopause=false
	Game.storage.folder="user://rig-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):shots=arg.trim_prefix("out=")
	if not shots.is_empty():DirAccess.make_dir_recursive_absolute(shots)
	L10n._activate("zh_CN")
	await _workshop()
	_roundtrip()
	_validation()
	_field()
	await _languages()
	await Sound.shutdown()
	print("RIG · %d checks · %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))


func _workshop()->void:
	Game.new_game("story",82345)
	Game.go("base")
	var s:=Game.s
	s.stock.chip=32
	s.stock.relic=16
	s.stock.crystal=3
	s.gear.rope=4
	s.credits=12500
	s.stats.deepest=99
	check(Rig.enabled(s),"New story maps")
	check(Game.attr("rope")==220,"Vanilla range before installation")
	check(not Rig.boost(Game,0) and not Rig.build(Game,0),"No fitting on a shallow save")
	s.stats.deepest=100
	s.world.atlas.erase("gulf")
	s.world.atlas.erase("crosscut")
	var camp:=Camp.new()
	camp.size=UI.RECT.size
	camp.theme=UI.make_theme()
	add_child(camp)
	camp.open_book(0)
	var book:=camp.overlay
	book.key_pressed(KEY_G)
	check(not is_instance_valid(book.confirm) and not Rig.build(Game,0),"Original workshop ignores G")
	s.world.atlas.crosscut=true
	book.select(0)
	check(book.frame.find_child("RigBench",true,false)!=null,"Visible upgrade entry")
	await _shot("workshop")
	book.key_pressed(KEY_G)
	check(book.confirm is Camp.Workshop.RigBench and not book.frame.visible,"Open fitting bay")
	s.stock.relic=1
	book.key_pressed(KEY_ENTER)
	check(s.stock.chip==32 and s.credits==12500 and not s.has(Rig.KEY),"No partial billing")
	s.stock.relic=16
	for slot in 3:
		book.key_pressed(KEY_1+slot)
		book.key_pressed(KEY_ENTER)
		check(Rig.rank(s,slot)==1 and not Rig.ready(s,slot),"Tier two locked below 140 m")
	check(s.stock.chip==21 and s.stock.relic==10 and s.stock.crystal==3,"First-tier bill")
	check(Game.attr("rope")==232 and is_equal_approx(Rig.cutter(s,Vector2.LEFT),1.27),"First-tier performance")
	s.stats.deepest=158
	book.key_pressed(KEY_1)
	await _shot("rig")
	for slot in 3:
		book.key_pressed(KEY_1+slot)
		book.key_pressed(KEY_ENTER)
		check(Rig.rank(s,slot)==2 and Rig.cost(s,slot).is_empty(),"Two-tier limit")
		check(not Rig.build(Game,slot),"No repeat purchase")
	check(s.stock.chip==2 and s.stock.relic==1 and s.stock.crystal==3 and s.credits==9680,"Complete kit 30/15/0 and 2,820 credits")
	check(Game.attr("rope")==244,"Permanent winch")
	check(is_equal_approx(Rig.cutter(s,Vector2.RIGHT),1.50) and Rig.cutter(s,Vector2.DOWN)==1.,"Horizontal only")
	check(is_equal_approx(Rig.regulator(s,170),.73) and Rig.regulator(s,100)==1.,"Deep pressure only")
	book.key_pressed(KEY_2)
	book.key_pressed(KEY_X)
	check(Rig.power(s)==1 and Game.attr("rope")==262,"Selected extra rope")
	check(s.stock.chip==0 and s.stock.relic==0 and s.stock.crystal==0,"Charge 2/1/3 once")
	for item in Rig.BOOST:Game.give(item,Rig.BOOST[item])
	book.key_pressed(KEY_1)
	book.key_pressed(KEY_X)
	check(Rig.power(s)==1 and Game.has(Rig.BOOST),"One type per dive")
	book.key_pressed(KEY_2)
	await _shot("charged")
	book.key_pressed(KEY_G)
	check(not is_instance_valid(book.confirm) and book.frame.visible,"Return to equipment")
	camp.free()


func _save_load()->bool:
	return Game.storage.write(1,Game.s,true) and Game.read_slot(1)


func _roundtrip()->void:
	check(_save_load() and Rig.power(Game.s)==1,"Pending boost survives disk")
	Game.s.evening=true
	check(not Game.start_dive() and Rig.power(Game.s)==1,"No boost wasted on refused launch")
	Game.s.evening=false
	check(Game.start_dive() and Game.s.deep_rig.get("active",false),"Charge becomes active on launch")
	check(not Rig.boost(Game,0) and not Rig.build(Game,1),"No underwater purchases")
	check(_save_load() and Game.attr("rope")==262,"Active winch survives a dive save")
	Game.finish_dive(false,170)
	check(_save_load() and Rig.power(Game.s)==-1 and Game.attr("rope")==244,"Winch resets, permanent kit stays")
	check(Rig.boost(Game,0),"Switch boost for next dive")
	Game.s.evening=false
	Game.start_dive()
	check(is_equal_approx(Rig.cutter(Game.s,Vector2.LEFT),1.85),"Paid cutter")
	Game.finish_dive(true,166)
	check(Rig.power(Game.s)==-1 and is_equal_approx(Rig.cutter(Game.s,Vector2.LEFT),1.5),"Death spends a charge")
	Game.s.world.atlas.erase("gulf")
	Game.s.world.atlas.erase("crosscut")
	check(Game.attr("rope")==220 and Rig.cutter(Game.s,Vector2.RIGHT)==1. and Rig.regulator(Game.s,140)==1.,"Inactive world has no bonuses")
	Game.new_game("endless",9999)
	check(Rig.enabled(Game.s) and Rig.power(Game.s)==-1 and Rig.extra_rope(Game.s)==0,"Empty endless world")


func _validation()->void:
	for bad in [{"3":1},{"0":-1},{"charge":1},{"0":2,"active":true},{"0":2,"charge":0,"active":true},{"1":2,"charge":"1"},{"2":1.5},[1,2,3]]:
		Game.s.deep_rig=bad
		check(not Rig.valid(Game.s) and not Game.storage._valid(Game.s),"Reject invalid rig "+str(bad))
	Game.s.erase(Rig.KEY)
	check(Rig.valid(Game.s) and Game.storage._valid(Game.s),"Removed kit loads safely")


func _field()->void:
	var s:=Game.s
	s.stock.chip=32
	s.stock.relic=16
	s.stock.crystal=3
	s.credits=5000
	s.stats.deepest=158
	s.gear.rope=4
	var camp:=Camp.new()
	camp.size=UI.RECT.size
	add_child(camp)
	check(not Track.command(camp,"base",["rig_fit",0,false]),"Closed bench rejects a purchase")
	for slot in 3:
		check(Track.command(camp,"base",["rig_open",slot]),"Select hardware in replay")
		for step in 2:check(Track.command(camp,"base",["rig_fit",slot,false]),"Fit through replay")
	check(Track.command(camp,"base",["rig_fit",2,true]),"Replay can select the pressure valve")
	check(not Track.command(camp,"base",["rig_fit",2,true]),"Replaying twice cannot stack the charge")
	camp.free()
	Game.start_dive()
	var d:=Dive.new()
	d.size=UI.RECT.size
	add_child(d)
	d.set_physics_process(false)
	check(d.rope.max_length==244*d.TILE,"Actual tether consumes rig range")
	var mid:=Vector2i(0,8)
	d.cave._put(mid.x,mid.y,"air")
	d.rope.setup(d.cave,Dive.center_of(mid),Game.attr("rope"),[])
	s.clues=3
	for axis in [Vector2i.RIGHT,Vector2i.DOWN]:
		for material in ["dense","gate"]:
			var target:Vector2i=mid+axis
			d.cave._put(target.x,target.y,material)
			d.aim=Vector2(axis)
			d._drill(d.impact.seconds(d,target,d.aim)*.1)
			var expected:=.15 if axis==Vector2i.RIGHT and material=="dense" else .1
			check(is_equal_approx(d.drill_part,expected),"Motor bonus only on actual lateral rock")
	for tank in range(1,5):
		s.gear.oxygen=tank
		var previous:=0.
		for depth in [98,99,100,101,119,148,177,191]:
			d.depth=depth
			d.oxygen=100.
			d._breathe(1.)
			var used:=100.-d.oxygen
			var base:=Dive.air_rate(depth,tank)
			var surcharge:=maxf(0.,base-Dive.air_rate(100,tank))
			check(used>previous and is_equal_approx(used,base-.42*surcharge),"Monotone pressure, only the surcharge is reduced")
			previous=used
	d.free()
	Game.finish_dive(false,191)
	check(Rig.power(s)==-1 and Rig.rank(s,2)==2,"Pressure regulator charge ended")


func _languages()->void:
	var table:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://game/i18n/rig.json"))
	for code in L10n.CODES:
		L10n._activate(code)
		for key:String in table:
			var src:=key.replace("%d","140")
			var label:=L10n.t(src)
			check(not label.is_empty() and not label.contains("%d") and (code in ["zh_CN","zh_TW"] or label!=src),code+" "+label)
	L10n._activate("zh_CN")
	await get_tree().process_frame
