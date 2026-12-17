extends "res://tests/reel.gd"
## Drive the real scenes, including their ordinary HUD, visibility and audio.
## In a fresh campaign, controls run at 60 Hz and two ticks make a movie frame.
## Later chapters use the unmodified checkpoints earned in voyage_test.
const HuntPilot = preload("res://tests/hunt_inputs.gd")
const DT:=1.0/60.0
var dive
var ticks:=0
var failures:=0
var samples:=""


func _ready()->void:
	Game.test_mode=true
	Game.settings.autopause=false
	Game.settings.motion=true
	Game.settings.hints=true
	Game.settings.master=.9
	Game.settings.music=.78
	Game.settings.fx=1.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("samples="):
			samples=arg.trim_prefix("samples=")
		else:
			kind=arg
	if kind=="well":
		Game.new_scenario("story",42)
		Game.go("base")
		_check(Game.start_dive(),"Deploy from the first well")
	else:
		var slot:=int({"night":2,"gate":3,"stars":1,"dock":1}.get(kind,0))
		if slot<1 or samples.is_empty():
			push_error("Expected well, night, gate or stars, and samples=/absolute/path")
			get_tree().quit(1)
			return
		Game.storage.folder=samples.path_join("dock") if kind=="dock" else samples
		if not Game.read_slot(slot):
			push_error("Missing voyage_test slot")
			get_tree().quit(1)
			return
	app=Main.instantiate()
	add_child(app)
	app._mount(Game.s.phase)
	mouse=Pointer.new()
	mouse.z_index=120
	mouse.visible=false
	add_child(mouse)
	move(Vector2(-220,-220))
	match kind:
		"well":await _well()
		"night":await _service()
		"gate":await _guardian()
		"stars":await _flight()
		"dock":await _launch()
	print("FILM · ",kind,"  ",Engine.get_process_frames()," frames  ",failures," failed")
	await Sound.shutdown()
	get_tree().quit(1 if failures else 0)


func _check(ok:bool,action:String)->void:
	print("Frame ",Engine.get_process_frames()," ",action," ",ok)
	if not ok:
		failures+=1
		push_error(action)


func _step(dir:=0,drill:=Vector2.ZERO,fire:=false,reel:=false)->void:
	var shot:Vector2=dive.fauna.assist(Vector2(dive.facing,0)) if fire else Vector2.ZERO
	dive.advance(DT,dir,drill==Vector2.DOWN,reel,drill,shot,fire)
	ticks+=1
	if ticks%2==0:await get_tree().process_frame


func _rest(n:int)->void:
	for t in n:await _step()


func _walk(x:int)->void:
	var dest:=x*20+10
	for t in 190:
		if absf(dest-dive.actor.x)<4.2:break
		var dir:=signi(dest-roundi(dive.actor.x))
		await _step(dir)
	await _rest(24)
	print(Engine.get_process_frames()," Walking to ",x," at ",dive.actor," tile ",dive.tile_at(dive.actor))


func _drill_cell(p:Vector2i)->void:
	for t in 72:
		if not dive.cave.solid(p.x,p.y):break
		var aim:Vector2=(dive.center_of(p)-dive.actor).normalized()
		if dive.find_tile(aim)!=p:break
		await _step(0,aim)
	_check(not dive.cave.solid(p.x,p.y),"Drill "+str(p))


func _well()->void:
	dive=app.screen
	dive.set_physics_process(false)
	await _rest(64)
	for i in 180:
		await _step(0,Vector2.DOWN)
		if dive.depth>=6 and dive.grounded:break
	_check(dive.depth>=6 and Game.count("ore",true)>0,"Drill through copper")
	for t in 132:
		if t<44 or dive.fauna.combat:await _step(0,Vector2.ZERO,true)
		else:await _step()
	_check(Game.count("meat",true)>0,"Crab defeated")
	var room:Dictionary=dive.cave.sites.rooms[0]
	await _walk(-3)
	await _rest(28)
	await _drill_cell(room.entry)
	await _rest(18)
	key(KEY_E)
	_check(room.state.open,"Pull the lever")
	await _rest(47)
	await _walk(-5)
	key(KEY_E)
	_check(room.state.looted and Game.count("relic",true)>0,"Take the relic")
	await _rest(54)
	await _walk(2)
	await _drill_cell(Vector2i(3,6))
	await _rest(144)
	_check(dive.cave.tile(6,9)=="dense","Break the support and release the pool")
	key(KEY_TAB)
	await frames(48)
	_check(dive.card=="map","Open the survey")
	key(KEY_TAB)
	await _rest(30)
	key(KEY_B)
	await frames(54)
	_check(dive.card=="pack","View the cargo")
	key(KEY_ESCAPE)
	await _rest(26)
	key(KEY_R)
	await frames(29)
	key(KEY_ENTER)
	dive.set_physics_process(true)
	await frames(85)
	_check(Game.s.phase=="base" and Game.count("relic")>0,"Bring the haul home")


func _service()->void:
	var scene=app.screen
	await frames(24)
	key(KEY_1)
	await frames(17)
	key(KEY_2)
	await frames(20)
	_check(scene.stage=="prep" and scene.shift.d.special=="grill","Select grilled crab as the special")
	mouse.visible=true
	move(Vector2(868,563))
	await glide(Vector2(1255,710),.47)
	click(Vector2(1255,710))
	await frames(5)
	mouse.visible=false
	move(Vector2(-220,-220))
	_check(scene.stage=="service","Open the diner")
	var poured:=false
	for i in 1100:
		if scene.stage=="report":break
		if i==78:key(KEY_X)
		if i%10==5:
			if not poured and i>113:
				for guest in scene.shift.d.slots:
					if guest.get("state","")=="wait":
						key(KEY_T)
						poured=true
						break
			key(KEY_SPACE)
		await get_tree().process_frame
	var r:Dictionary=scene.shift.d.report
	_check(scene.stage=="report" and r.served==r.total and r.aliens>0,"Alien guests served, third clue")
	print("Night ",r)
	await frames(78)
	key(KEY_ENTER)
	await frames(53)
	_check(app.phase=="base" and Game.s.clues==3,"Next morning")
	key(KEY_G)
	await frames(55)
	_check(app.screen.modal_id=="book","Read the field journal")
	key(KEY_PAGEDOWN)
	await frames(46)
	key(KEY_G)
	await frames(18)
	key(KEY_C)
	await frames(52)
	key(KEY_ESCAPE)
	await frames(20)

func _guardian()->void:
	dive=app.screen
	dive.set_physics_process(false)
	_check(dive.depth>=43 and Game.s.clues==3,"Ready to break the ancient gate")
	var seen:=false
	for i in 1620:
		if Game.s.boss_dead or dive.hp<=0:break
		if dive.hp<=48 and Game.s.consumables.med>0:key(KEY_1)
		var fire:bool=dive.fauna.boss_active or (dive.fauna.combat and dive.exposure!="lava")
		if dive.fauna.boss_active and not seen:
			seen=true
			print("Frame ",Engine.get_process_frames()," guardian")
		if dive.fauna.boss_active:
			HuntPilot.run(dive,DT)
			ticks+=1
			if ticks%2==0:await get_tree().process_frame
		else:
			await _step(0,Vector2.ZERO if fire else Vector2.DOWN,fire)
	_check(seen and Game.s.boss_dead and dive.hp>0 and Game.count("core",true)==1,"Guardian defeated, one core")
	print("Hero HP ",dive.hp)
	await _rest(112)
	key(KEY_R)
	await frames(25)
	key(KEY_ENTER)
	dive.set_physics_process(true)
	await frames(76)
	_check(Game.s.phase=="base" and Game.count("core")>0,"Bank the core")


func _tap(label:String,sec:float)->void:
	var button=app.screen.find_child(label,true,false)
	if not button:
		_check(false,"Missing control "+label)
		return
	var p:Vector2=button.get_global_rect().get_center()
	await glide(p,sec)
	click(p)
	await frames(9)


func _launch()->void:
	await frames(39)
	key(KEY_4)
	await frames(27)
	mouse.visible=true
	move(Vector2(708,432))
	await _tap("Repair",.55)
	_check(Game.s.repaired==3,"Install the recovered core")
	await frames(16)
	await _tap("Refine_yeast",.56)
	await _tap("Refine_yeast",.19)
	await _tap("Refine_yeast",.21)
	_check(Game.s.fuel==6,"Refine three units of yeast")
	await _tap("Leave",.46)
	await frames(29)
	await _tap("Launch",.54)
	mouse.visible=false
	move(Vector2(-220,-220))
	_check(Game.s.phase=="ending","Fold the hull and depart")
	for i in 265:
		if app.phase=="credits":break
		await get_tree().process_frame
	_check(app.phase=="credits","Credits reached")
	await frames(89)
	key(KEY_ENTER)
	await frames(19)
	_check(app.phase=="space" and Game.s.mode=="endless","Enter endless travel")

func _flight()->void:
	var chart=app.screen
	await frames(38)
	mouse.visible=true
	move(Vector2(872,518))
	var target:=4
	await glide(chart.sector.planet(target,.86),.86)
	await frames(12)
	click(chart.sector.planet(target))
	_check(Game.s.flight.target==target,"Click the moving planet")
	await frames(9)
	move(Vector2(-220,-220))
	mouse.visible=false
	for i in 193:
		if not Game.Nav.busy(Game.s):break
		await get_tree().process_frame
	_check(Game.s.phase=="space" and Game.s.flight.at==target,"Arrive in orbit")
	await frames(27)
	mouse.visible=true
	move(chart.selected_ship.position+Vector2(16,33))
	await glide(chart.action.get_global_rect().get_center(),.84)
	await frames(9)
	click(chart.action.get_global_rect().get_center())
	await frames(5)
	mouse.visible=false
	move(Vector2(-220,-220))
	_check(Game.s.phase=="landing","Separate landing command")
	await frames(212)
	key(KEY_ENTER)
	await frames(59)
	_check(Game.s.phase=="base" and Game.s.visited==2,"Land, unfold and settle on a new planet")
