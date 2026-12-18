extends Control
## Real crew controls, disk saves and a controlled field comparison.
const UI = preload("res://game/ui/ui.gd")
const Field = preload("res://game/field/overlay.gd")
const Dive = preload("res://game/world/expedition.gd")
const Workshop = preload("res://game/screen/workshop.gd")
const Kit = preload("res://game/core/descent_kit.gd")
const PROFILES := {
	"standard":{"kg":32.0,"stone":16,"slots":24,"oxygen":150,"speed":103.0,"drill":1.0},
	"light":{"kg":25.6,"stone":12,"slots":19,"oxygen":150,"speed":118.45,"drill":1.0},
	"heavy":{"kg":40.0,"stone":20,"slots":30,"oxygen":128,"speed":92.7,"drill":1.2}
}
var checks:=0
var errors:=0
var shots:=""
var panel


func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(label)


func _key(code:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	get_viewport().push_input(e,true)


func _click(id:String)->void:
	var point:Vector2=panel.buttons[id].get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	get_viewport().push_input(motion,true)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=point
		event.global_position=point
		event.pressed=pressed
		get_viewport().push_input(event,true)


func _capture(id:String)->void:
	if shots.is_empty():return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots.path_join(id+".png"))


func _mount(below:bool)->Field:
	var card:=Field.new()
	card.setup(self if below else null,"chef")
	UI.place(self,card,UI.RECT,Control.MOUSE_FILTER_STOP)
	panel=card.panel
	return card


func _check_profile(id:String)->void:
	var profile:Dictionary=PROFILES[id]
	check(Game.s.kit==id,"Selected "+id)
	check(panel.buttons.kit.tooltip_text.contains(Kit.TOOL[id]),"Tool inspection "+id)
	check(is_equal_approx(panel._value(0).trim_prefix("×").to_float(),profile.drill),"Drill display "+id)
	check(is_equal_approx(panel._value(4).to_float(),profile.oxygen),"Oxygen display "+id)
	check(is_equal_approx(panel._value(5).to_float(),profile.kg),"Pack display "+id)
	var workshop:=Workshop.new()
	check(workshop._attribute_text("oxygen",1)=="%d 秒"%profile.oxygen,"Workshop oxygen "+id)
	check(workshop._attribute_text("pack",1).ends_with("%d 格"%profile.slots),"Workshop slots "+id)
	check(is_equal_approx(workshop._attribute_text("drill",1).trim_prefix("×").to_float(),profile.drill),"Workshop motor "+id)
	workshop.free()


func _controls()->void:
	Game.new_game("story")
	Game.go("base")
	var gear:Dictionary=Game.s.gear.duplicate(true)
	var credits:int=Game.s.credits
	var card:=_mount(false)
	await get_tree().process_frame
	_check_profile("standard")
	await _capture("standard")
	_key(KEY_RIGHT)
	_check_profile("light")
	await _capture("light")
	_click("kit_right")
	_check_profile("heavy")
	await _capture("heavy")
	_click("kit_left")
	check(Game.s.kit=="light","Reverse click")
	_key(KEY_LEFT)
	_key(KEY_LEFT)
	check(Game.s.kit=="heavy","Wrap")
	check(Game.s.gear==gear and Game.s.credits==credits,"Harness does not buy, sell, or upgrade")
	check(not Game.choose_kit("heavy") and not Game.choose_kit("bad"),"Duplicate and invalid selections refused")
	card.free()
	Game.s.evening=true
	card=_mount(false)
	check(not panel.buttons.has("kit_left") and panel.buttons.has("kit"),"Status only at night")
	_click("kit")
	_key(KEY_LEFT)
	check(not Game.choose_kit("standard") and Game.s.kit=="heavy","No rebinding while selling the catch")
	card.free()
	Game.s.evening=false
	check(Game.start_dive(),"Start heavy")
	card=_mount(true)
	check(not panel.buttons.has("kit_right") and panel.buttons.has("kit"),"Status only underground")
	_key(KEY_RIGHT)
	check(not Game.choose_kit("light") and Game.s.kit=="heavy","No rebinding mid-dive")
	card.free()


func _roundtrip()->void:
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Load disk save")


func _migration()->void:
	Game.new_game("endless",73)
	Game.go("base")
	for old in [null,"removed",23]:
		if old==null:Game.s.erase("kit")
		else:Game.s.kit=old
		_roundtrip()
		check(Game.s.kit=="standard","Safe default on old or unknown selection")
		check(Game.choose_kit("light"),"Free on direct endless")
		_roundtrip()
		check(Game.s.kit=="light","Endless saved")
	Game.new_scenario("story",42)
	Game.go("base")
	Game.s.kit="light"
	_roundtrip()
	check(Game.s.kit=="standard" and not Game.choose_kit("light"),"Legacy basin stays unchanged")
	var card:=_mount(false)
	check(not panel.buttons.has("kit"),"Legacy controls unchanged")
	card.free()


func _stacking()->void:
	Game.new_game("story")
	Game.go("base")
	Game.s.repaired=2
	for hull in 5:
		Game.s.hull=hull
		for level in range(1,5):
			for key in ["drill","pack","oxygen"]:Game.s.gear[key]=level
			Game.choose_kit("standard")
			var oxygen:=Game.attr("oxygen")
			var rate:=Game.attr("drill")
			var weight:=Game.attr("weight")
			var rope:=Game.attr("rope")
			Game.choose_kit("heavy")
			check(Game.attr("oxygen")==roundf(oxygen*.85),"Restored oxygen before heavy penalty")
			check(is_equal_approx(Game.attr("drill"),snappedf(rate*1.2,.01)),"Motor stacks with repairs and hull")
			check(is_equal_approx(Game.attr("weight"),snappedf(weight*1.25,.01)),"Heavy cargo multiplier")
			Game.choose_kit("light")
			check(Game.attr("oxygen")==oxygen and Game.attr("drill")==rate,"No retained heavy effects")
			check(is_equal_approx(Game.attr("weight"),snappedf(weight*.8,.01)),"Light cargo multiplier")
			check(rope==Game.attr("rope"),"No depth bypass")


func _enter()->Dive:
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	return d


func _catch(d:Dive,id:String)->void:
	var specimen:Dictionary={}
	for actor in d.life.actors:
		if actor.kind!=0:
			specimen=actor
			break
	check(not specimen.is_empty(),"Local fauna")
	if specimen.is_empty():return
	d.life.actors.clear()
	d.life.actors.append(specimen)
	specimen.awake=true
	specimen.p=d.actor+Vector2(55,0)
	d.sight.visible.resize(d.cave.width*(d.cave.depth+1))
	d.sight.visible.fill(0)
	check(not d.life.use(d,d.NONE),"Claw cannot collect beyond visibility")
	d.sight.visible.fill(1)
	d.cave._put(1,4,"bedrock")
	check(not d.life.use(d,d.NONE),"Claw cannot pierce a wall")
	d.cave._put(1,4,"air")
	specimen.p=d.actor+Vector2(62,0)
	check(not d.life.use(d,d.NONE),"Hard range limit")
	specimen.p=d.actor+Vector2(55,0)
	var caught:bool=d.life.use(d,d.tile_at(specimen.p))
	check(caught==(id=="light"),"Only light can reach an exposed distant target")
	if not caught:
		specimen.p=d.actor+Vector2(35,0)
		check(d.life.use(d,d.NONE),"Ordinary pickup")
	check(Game.count(specimen.raw,true)==1 and d.life.actors.is_empty(),"Actual specimen in bag")
	check((d.life.last_pick>=0)==(id=="light"),"Retracting arm only on light harvest")


func _field(id:String)->void:
	Game.new_game("story")
	Game.go("base")
	if id!="standard":check(Game.choose_kit(id),"Select "+id)
	check(Game.start_dive(),"Launch "+id)
	var d:=_enter()
	var profile:Dictionary=PROFILES[id]
	check(d.air_max==profile.oxygen and d.oxygen==profile.oxygen,"Loaded tank "+id)
	check(Game.carry("stone",99)==profile.stone,"Weight limit "+id)
	Game.s.bag.clear()
	check(Game.carry("spice",99)==profile.slots,"Volume limit "+id)
	d.oxygen-=17.5
	d.sync_save()
	d.free()
	_roundtrip()
	d=_enter()
	check(Game.s.kit==id and d.oxygen==profile.oxygen-17.5 and d.air_max==profile.oxygen,"Tank persisted "+id)
	check(Game.volume()==profile.slots and Game.carry("spice")==0,"Full kit persisted "+id)
	Game.s.bag.clear()
	d.fauna.mobs.clear()
	var c=d.cave
	c._put(0,0,"dense")
	var seconds:float=d.impact.seconds(d,Vector2i.ZERO)
	check(is_equal_approx(seconds*profile.drill,c.hardness(0,0)),"Measured cut "+id)
	d.aim=Vector2.DOWN
	d._drill(seconds*.8)
	check(c.tile(0,0)=="dense" and d.drill_part>0,"Partial cut")
	d._drill(seconds*.21)
	check(c.tile(0,0)=="air","Break threshold")
	c._put(0,0,"bedrock")
	d._drill(7.0)
	check(d.impact._blocked and c.tile(0,0)=="bedrock","No breaking bedrock")
	for x in range(-1,7):
		for y in range(3,5):c._put(x,y,"air")
		c._put(x,5,"rock")
	d.rope.setup(c,Vector2(10,91),24,[])
	d._braked=false
	d.grounded=true
	d.vel=Vector2.ZERO
	d._update_position()
	_catch(d,id)
	for i in 14:
		d._step_body(1.0/60,1,false,false)
		d._update_position()
	check(is_equal_approx(d.vel.x,profile.speed),"Horizontal traversal "+id+" "+str(d.vel.x))
	d.free()


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.autopause=false
	Game.settings.hints=true
	Game.storage.folder="user://descent-kits-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	theme=UI.make_theme()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):shots=arg.trim_prefix("--shots=")
	await _controls()
	_migration()
	_stacking()
	for id:String in Kit.IDS:_field(id)
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("DESCENT KITS · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
