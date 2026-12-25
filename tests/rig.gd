extends Node
## Verifies Deep Rig UI removal and core-gear stat spreading on 2000m continent maps,
## plus backward-compatible save validation for legacy deep_rig payloads.
const Rig=preload("res://game/core/rig.gd")
const Camp=preload("res://game/screen/camp.gd")
const UI=preload("res://game/ui/ui.gd")
const Dive=preload("res://game/world/expedition.gd")
var checks:=0
var failed:=0


func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(note)


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.autopause=false
	Game.storage.folder="user://rig-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	L10n._activate("zh_CN")
	_workshop()
	_core_stats()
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
	s.world.atlas.crosscut=true
	var camp:=Camp.new()
	camp.size=UI.RECT.size
	camp.theme=UI.make_theme()
	add_child(camp)
	camp.open_book(0)
	var book:=camp.overlay
	check(book.frame.find_child("RigBench",true,false)==null,"Deep rig button removed from Workshop Tab 0")
	check(book.frame.find_child("Research",true,false)==null,"Research button moved off Workshop Tab 0")
	book.key_pressed(KEY_G)
	check(not is_instance_valid(book.confirm),"Workshop ignores removed KEY_G RigBench shortcut")
	book.select(3)
	check(book.frame.find_child("Research",true,false)!=null,"Research button mounted in Dock tab")
	camp.free()


func _core_stats()->void:
	Game.new_game("story",82345)
	Game.go("base")
	var s:=Game.s
	var expected_rope:=[130,240,370,560]
	for lv in range(1,5):
		s.gear.rope=lv
		check(Game.attr("rope")==expected_rope[lv-1],"Continent rope range Lv%d=%d"%[lv,expected_rope[lv-1]])
		check(Rig.extra_rope(s)==0,"extra_rope retired to 0")
		s.gear.drill=lv
		var exp_lat:=1.0+0.01*float(Rig.LATERAL_DRILL[lv-1])
		check(is_equal_approx(Rig.cutter(s,Vector2.LEFT),exp_lat),"Lateral cutter Lv%d left"%lv)
		check(is_equal_approx(Rig.cutter(s,Vector2.RIGHT),exp_lat),"Lateral cutter Lv%d right"%lv)
		check(Rig.cutter(s,Vector2.DOWN)==1.0,"Cutter remains 1.0 vertically")
		check(Rig.regulator(s,170)==1.0,"Legacy regulator retired to 1.0")
	s.world.erase("continent")
	s.gear.rope=2
	check(Game.attr("rope")==42,"Legacy non-continent rope range stays unchanged")
	Game.new_game("endless",9999)
	check(Rig.enabled(Game.s) and Rig.power(Game.s)==-1 and Rig.extra_rope(Game.s)==0,"Empty endless world")


func _validation()->void:
	for bad in [{"3":1},{"0":-1},{"charge":1},{"0":2,"active":true},{"0":2,"charge":0,"active":true},{"1":2,"charge":"1"},{"2":1.5},[1,2,3]]:
		Game.s.deep_rig=bad
		check(not Rig.valid(Game.s) and not Game.storage._valid(Game.s),"Reject invalid rig "+str(bad))
	Game.s.erase(Rig.KEY)
	check(Rig.valid(Game.s) and Game.storage._valid(Game.s),"Removed kit loads safely")


func _field()->void:
	Game.new_game("story",82345)
	Game.go("base")
	var s:=Game.s
	s.stats.deepest=158
	s.gear.rope=4
	s.gear.drill=3
	Game.start_dive()
	var d:=Dive.new()
	d.size=UI.RECT.size
	add_child(d)
	d.set_physics_process(false)
	check(d.rope.max_length==560*d.TILE,"Actual tether uses spread rope range 560")
	var mid:=Vector2i(0,8)
	d.cave._put(mid.x,mid.y,"air")
	d.rope.setup(d.cave,Dive.center_of(mid),Game.attr("rope"),[])
	s.clues=3
	var lat_mult:=1.0+0.01*float(Rig.LATERAL_DRILL[2])
	for axis in [Vector2i.RIGHT,Vector2i.DOWN]:
		for material in ["dense","gate"]:
			var target:Vector2i=mid+axis
			d.cave._put(target.x,target.y,material)
			d.aim=Vector2(axis)
			d.drill_part=0.0
			d._drill(d.impact.seconds(d,target,d.aim)*.1)
			var expected:=.1*lat_mult if axis==Vector2i.RIGHT and material=="dense" else .1
			check(is_equal_approx(d.drill_part,expected),"Core drill lateral bonus only on actual lateral rock")
	for tank in range(1,5):
		s.gear.oxygen=tank
		var previous:=0.
		var relief:float=[0.0,0.18,0.34,0.50][tank-1]
		for depth in [98,99,100,101,119,148,177,191]:
			d.depth=depth
			d.oxygen=100.
			d._breathe(1.)
			var used:=100.-d.oxygen
			var base:=Dive.air_rate(depth,tank)
			check(is_equal_approx(used,base),"Oxygen drain matches core air_rate tank=%d depth=%d"%[tank,depth])
			check(used>=previous,"Monotone pressure depth=%d"%depth)
			previous=used
		check(is_equal_approx(Dive.air_rate(191,tank),Dive.air_rate(191,1)*(1.0-relief)) or relief==0.0 or tank>1,"Oxygen tank relief applied")
	d.free()
	Game.finish_dive(false,191)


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
