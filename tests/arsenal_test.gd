extends Control
## Run res://tests/arsenal_test.tscn headless for rules, or with
## -- out=/path for captures of the real instrument and live expeditions.
const A=preload("res://game/world/arsenal.gd")
const UI=preload("res://game/ui/ui.gd")
const Crew=preload("res://game/field/equipment.gd")
const Dive=preload("res://game/world/expedition.gd")
const Strike=preload("res://game/world/weapon_fire.gd")
var folder:=""
var done:=0
var errors:=0
var d
var bench


func check(ok:bool, reason:String) -> void:
	done+=1
	if not ok:
		errors+=1
		push_error(reason)


func _ready() -> void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.autopause=false
	Sound.set_levels(0,0,0)
	theme=UI.make_theme()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):folder=arg.trim_prefix("out=")
	if not folder.is_empty():DirAccess.make_dir_recursive_absolute(folder)
	_rules()
	await _bench()
	await _fight()
	await _live()
	await Sound.shutdown()
	print("ARSENAL · %d checks | %d failed" % [done,errors])
	get_tree().quit(1 if errors else 0)


func _rules() -> void:
	Game.new_scenario("story",42)
	Game.go("base")
	var state:=Game.s
	var db:=Game.Storage.new()
	db.folder="user://arsenal-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(db.folder)
	var old:=state.duplicate(true)
	old.erase("modules")
	old.erase("sidearm")
	old.weapon="pulse"
	check(db.write(1,old,true),"Original pulse save still loads")
	var legacy:=db.load_slot(1)
	check(legacy.weapon=="pulse" and legacy.sidearm=="blade" and legacy.modules==[],"Old save gains empty sockets")
	check(not A.equip(state,"arc") and not A.toggle(state,"ward"),"Cannot equip a blueprint")
	check(not Game.upgrade("lance"),"An empty warehouse cannot unlock a gun")
	for id in Game.Catalog.ITEMS:Game.give(id,100)
	Game.give("credits",10000)
	for id in A.WEAPONS+A.PARTS:
		while A.level(state,id)<4:
			var fee:=Game.upgrade_cost(id)
			var before:=Game.count("credits")
			var rank:=A.level(state,id)
			var ok:=Game.upgrade(id)
			check(ok and A.level(state,id)==rank+1,"Build or improve "+id)
			if not ok:break
			check(before-Game.count("credits")==fee.credits,"Charged once "+id)
		check(not Game.upgrade(id),"Rank cap "+id)
	for weapon in A.WEAPONS:
		for i in A.PARTS.size():
			for j in range(i+1,A.PARTS.size()):
				var mods:=[A.PARTS[i],A.PARTS[j]]
				check(A.fit(state,weapon,mods,3),"Fixture loadout")
				check(A.valid(state),"Valid pair")
				var p:=A.profile(state)
				check(p.id==weapon and p.power==A.POWER[weapon][2],"Profile rank")
				check((p.cooldown<A.BASE[weapon].cooldown)==("overdrive" in mods),"Speed gear")
				check((p.reach>A.BASE[weapon].reach)==("focus" in mods),"Range gear")
				check((p.heal>0)==("siphon" in mods),"Pump gear")
				check((p.guard>0)==("ward" in mods),"Armor gear")
	check(A.equip(state,"lance",true) and db.write(1,state),"Custom pair saved")
	var copy:=db.load_slot(1)
	check(copy.weapon==state.weapon and copy.sidearm=="lance" and copy.modules==state.modules,"Persist two guns and both modules")
	for wrong in [["ward","ward"],["alien"],["ward","siphon","focus"],["blade"]]:
		copy.modules=wrong
		check(not db._valid(copy),"Reject malformed sockets")
	copy.modules=[]
	copy.gear.arc=9
	check(not db._valid(copy),"Reject impossible gear rank")
	copy.gear.arc=0
	copy.weapon="arc"
	check(not db._valid(copy),"Reject locked weapon")
	for suffix in ["",".tmp",".bak"]:db._remove(db._path(1)+suffix)
	DirAccess.remove_absolute(db.folder)


func _click(b:Button) -> void:
	var box:=b.get_global_rect()
	check(UI.RECT.encloses(box) and b.is_visible_in_tree(),"Visible target "+str(b.name))
	var pos:=box.get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=pos
	motion.global_position=pos
	get_viewport().push_input(motion,true)
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		click.position=pos
		click.global_position=pos
		get_viewport().push_input(click,true)


func _shot(id:String) -> void:
	if folder.is_empty() or DisplayServer.get_name()=="headless":return
	var motion:=InputEventMouseMotion.new()
	motion.position=Vector2(30,510)
	motion.global_position=motion.position
	get_viewport().push_input(motion,true)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(folder.path_join(id+".png"))==OK,"Captured "+id)
	print(id," ",image.get_size())


func _bench() -> void:
	Game.new_scenario("story",42)
	Game.go("base")
	var crew:=Crew.new()
	crew.setup(false)
	UI.place(self,crew,UI.RECT)
	await get_tree().process_frame
	_click(crew.buttons.mode_arms)
	_click(crew.buttons.arm_scatter)
	check(crew.selected_arm=="scatter" and A.level(Game.s,"scatter")==0,"Select locked gun")
	await _shot("01-blueprint")
	_click(crew.buttons.upgrade)
	check(Game.s.credits==7 and Game.s.gear.scatter==1 and Game.s.stock.stone==0,"First morning gun")
	_click(crew.buttons.equip_main)
	check(Game.s.weapon=="scatter" and Game.s.sidearm=="pulse","Assign primary")
	for id in Game.Catalog.ITEMS:Game.give(id,4)
	Game.give("credits",360)
	for id in ["arc","siphon","focus","ward"]:
		_click(crew.buttons["arm_"+id])
		crew._process(.5)
		_click(crew.buttons.upgrade)
		_click(crew.buttons.equip_spare if id=="arc" else crew.buttons.equip_main)
	check(Game.s.sidearm=="arc" and Game.s.weapon=="scatter","Assign secondary")
	check(Game.s.modules==["siphon","focus"],"Third part does not overwrite a pair")
	_click(crew.buttons.arm_focus)
	await _shot("02-modules")
	_click(crew.buttons.equip_main)
	_click(crew.buttons.arm_ward)
	_click(crew.buttons.equip_main)
	check(Game.s.modules==["siphon","ward"],"Remove and replace a module")
	_click(crew.buttons.arm_arc)
	await _shot("03-button")
	_click(crew.buttons.mode_gear)
	check(crew.mode==0,"Return to gear tab")
	await _shot("04-crew")
	crew.free()
	Game.start_dive()
	var amount:int=Game.s.credits
	check(not Game.upgrade("scatter") and Game.s.credits==amount,"No fabrication in the field")


func _enemy(where:Vector2) -> Dictionary:
	var m:Dictionary=d.fauna.add("crab",Vector2i.ZERO)
	m.p=d.actor+where
	m.home=m.p
	m.hp=1000
	m.total=1000
	return m


func _fixture() -> void:
	d=Dive.new()
	d.size=UI.RECT.size
	add_child(d)
	d.set_physics_process(false)
	d.rope.center=Vector2(10,131)
	for x in range(-10,14):
		for y in range(4,8):d.cave._put(x,y,"rock" if y==7 else "air")
	d.view.cam=Vector2(-164,7)
	d.seen.fill(1)
	d.sight.visible.fill(1)
	d.fauna.mobs.clear()
	d.fauna.guardian={}
	d.fauna.boss_active=false
	d.grounded=true


func _shot_at(id:String,dir:=Vector2.RIGHT) -> void:
	A.fit(Game.s,id,[],1)
	d.fauna.attack(dir,id!="blade",false)


func _fight() -> void:
	_fixture()
	var m:=_enemy(Vector2(49,9))
	_shot_at("pulse")
	check(m.hp==1000,"A near miss cannot hit")
	m.p=d.actor+Vector2(49,0)
	d.cave._put(1,6,"rock")
	_shot_at("lance")
	check(m.hp==1000,"A piercing shot cannot shoot through stone")
	d.cave._put(1,6,"air")
	m.p=d.actor+Vector2(205.1,0)
	_shot_at("pulse")
	check(m.hp==1000,"Beyond a finite ray")
	m.p=d.actor+Vector2(204.9,0)
	_shot_at("pulse")
	check(m.hp==991,"Rim contact at the maximum range")
	m.p=d.actor+Vector2(-26,4)
	_shot_at("blade")
	check(m.hp==991,"A swing cannot hit behind the robot")
	m.p=d.actor+Vector2(22,0)
	_shot_at("scatter")
	check(m.hp==966,"Five pellets hit at close range")
	m.hp=1000
	var others:=[_enemy(Vector2(50,0)),_enemy(Vector2(86,0)),_enemy(Vector2(120,0))]
	_shot_at("lance")
	check(m.hp==973 and others[0].hp==973 and others[1].hp==973 and others[2].hp==1000,"Rail pierces exactly two more enemies")
	others[0].p=d.actor+Vector2(57,-19)
	_shot_at("arc")
	check(m.hp==962 and others[0].hp==965 and others[1].hp==968 and others[2].hp==1000,"Three distinct chain contacts with falloff")
	A.fit(Game.s,"scatter",["siphon","ward"],2)
	d.hp=50.0
	d.invincible=0
	d.hurt(10,d.actor,"test")
	check(is_equal_approx(d.hp,42),"Buffer armor absorbs 20 percent")
	d.fauna.attack(Vector2.RIGHT,true,false)
	check(is_equal_approx(d.hp,44),"Heal once on a volley")
	d.fauna.attack(Vector2.RIGHT,true,false)
	check(is_equal_approx(d.hp,44),"Healing has a cooldown")
	d.combat_tuning={"power":66,"cooldown":.5,"reach":100.0,"count":1}
	var previous:=int(m.hp)
	d.fauna.attack(Vector2.RIGHT,true,false)
	check(m.hp==previous-66,"Absolute tuning after attachments")
	d.strike_cooldown=.24
	d.sync_save()
	check(not Game.s.dive.has("combat_tuning") and Game.s.dive.reload==.24 and Game.s.dive.siphon>0,"Persist only gameplay cooldowns")
	d.combat_tuning={}
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		for id in A.WEAPONS:
			d.fauna.mobs.clear()
			d.view._effects.clear()
			d.view._pieces.clear()
			d.hud._notes.clear()
			d.hud.visible=false
			d.view.get_node("SurveyFilter").visible=false
			d.view.get_node("UndergroundFrame").visible=false
			_enemy(Vector2(32 if id=="blade" else 74,-1))
			_enemy(Vector2(109,-32 if id=="arc" else 1))
			_enemy(Vector2(152,-7 if id=="arc" else 1))
			d.firing_side=1
			d.firing_pitch=0.0
			d.firing_weapon=id
			d.firing_duration=.20 if id in ["blade","pulse"] else .32
			d.firing=d.firing_duration-.058
			_shot_at(id)
			for e in d.view._effects:e.age=.058
			d.view.queue_redraw()
			await _shot("combat-"+id)
	d.free()



func _key(code:Key) -> void:
	var command:=InputEventKey.new()
	command.keycode=code
	command.pressed=true
	get_viewport().push_input(command,true)


func _live() -> void:
	# Real story run, no grants. Fabricate from day-one stock in the unified Equipment console,
	# carry the selected pair into the generated mine, then open the same console there.
	Game.new_game("story",42)
	Game.go("base")
	var camp=load("res://game/screen/camp.gd").new()
	UI.place(self,camp,UI.RECT)
	camp.open_book(0)
	var workshop=camp.overlay
	await get_tree().process_frame
	await _shot("05-upgrades")
	var open:Button=workshop.find_child("Profile",true,false)
	check(is_instance_valid(open),"Workshop exposes the unified Equipment console")
	if not open:
		camp.free()
		return
	_click(open)
	await get_tree().process_frame
	var crew=camp.overlay.panel if is_instance_valid(camp.overlay) else null
	check(is_instance_valid(crew),"Camp connection")
	if not is_instance_valid(crew):
		camp.free()
		return
	_click(crew.buttons.mode_arms)
	_click(crew.buttons.arm_scatter)
	_key(KEY_F)
	_key(KEY_ENTER)
	check(Game.s.weapon=="scatter" and Game.s.sidearm=="pulse","Build and attach without grants")
	_key(KEY_ESCAPE)
	await get_tree().process_frame
	check(camp.modal_id=="workshop" and is_instance_valid(camp.overlay),"Return to workshop")
	camp.free()
	check(Game.start_dive(),"Begin actual expedition")
	d=Dive.new()
	UI.place(self,d,UI.RECT)
	d.set_physics_process(false)
	for i in 155:
		d.advance(1.0/60.0,0,true,false,Vector2.DOWN)
		if d.grounded and d.depth>=6:break
	d.advance(1.0/60.0,0,false,false,Vector2.ZERO,Vector2.LEFT)
	check(d.firing_weapon=="scatter" and d.firing>0.0,"Active weapon fires from a real input")
	check(is_equal_approx(d.strike_cooldown,A.BASE.scatter.cooldown),"Reload clock")
	var delay:float=d.strike_cooldown
	d.swap_weapon()
	check(Game.s.weapon=="pulse" and A.spare(Game.s)=="scatter","Field Q swaps selected pair")
	check(d.strike_cooldown==delay and d.firing_weapon=="scatter","Cannot skip recovery by switching")
	d.show_card("chef")
	var field_crew=d.hud._dialogs.get_child(0).panel
	_click(field_crew.buttons.mode_arms)
	check(field_crew.underground and not field_crew.buttons.upgrade.visible,"Only owned gear in the cave")
	_click(field_crew.buttons.arm_scatter)
	_click(field_crew.buttons.equip_main)
	check(Game.s.weapon=="scatter" and Game.s.sidearm=="pulse","Field choice is real")
	_key(KEY_ESCAPE)
	check(d.card=="","Escape closes equipment console underground")
	for i in 38:d.advance(1.0/60.0)
	d.advance(1.0/60.0,0,false,false,Vector2.ZERO,Vector2.LEFT)
	d.sync_save()
	await _shot("06-live")
	var memory:Dictionary=Game.s.dive.duplicate(true)
	d.free()
	d=Dive.new()
	UI.place(self,d,UI.RECT)
	d.set_physics_process(false)
	check(is_equal_approx(d.strike_cooldown,float(memory.reload)),"Reload progress from a saved dive")
	check(Game.s.weapon=="scatter" and Game.s.credits==7,"No duplicate purchase on re-entry")
	d.free()
