extends "res://tests/milestone_movie.gd"
## Render at 24 fps. The opening, first shift and return share one run.
## Later chapters skip repeated work between hunts via stocked checkpoints.
const RATE := 24
const Robot := preload("res://game/art/robot.gd")
var chapter:=""
var directory:=""
var roll:=0
var sorted_pack:=false

func _ready()->void:
	Game.test_mode=true
	Game.settings.autopause=false
	Game.settings.motion=true
	Game.settings.hints=false
	Game.settings.master=.86
	Game.settings.music=.67
	Game.settings.fx=.92
	directory=OS.get_environment("REEL_SAVES")
	if directory.is_empty():directory="user://review-only"
	DirAccess.make_dir_recursive_absolute(directory)
	Game.storage.folder=directory
	for argument in OS.get_cmdline_user_args():chapter=argument
	if Vector2i(Robot.SHEET.get_size())!=Robot.Atlas.SIZE:
		push_error("Stale actor texture. Run godot --headless --import before capture.")
		get_tree().quit(1)
		return
	if chapter not in ["start","finale"]:
		if not Game.read_slot(1):
			push_error("Missing checkpoint")
			get_tree().quit(1)
			return
	app=Main.instantiate()
	add_child(app)
	if chapter not in ["start","finale"]:app._mount(Game.s.phase)
	mouse=Pointer.new()
	mouse.z_index=120
	mouse.visible=false
	add_child(mouse)
	move(Vector2(-220,-220))
	match chapter:
		"start":await _start()
		"finale":await _finale()
		"east":await _east()
		"night":await _night()
		"hunt":await _hunt(26)
		"descent":
			await _hunt(58)
			if not failures:await _hunt(92)
		"home":await _departure()
		"guard":await _guardian_route()
		"flight":await _flight()
		_:_check(false,"Unknown chapter")
	if not failures and chapter!="finale":
		_check(Game.storage.write(1,Game.s,true),"Chapter saved")
	print("REEL ",chapter," frames ",Engine.get_process_frames()," ",failures," failed")
	await Sound.shutdown()
	get_tree().quit(int(failures>0))

func _mark(label:String)->void:
	print("CUT ",Engine.get_process_frames()," ",label)

func _phase(target:String,seconds:=4)->bool:
	for i in seconds*RATE:
		if app.phase==target and not app.changing:return true
		await frames(1)
	_check(false,"Expected "+target+" got "+app.phase)
	return false

func _start()->void:
	await frames(55)
	app.screen._story()
	_mark("outfit")
	await frames(26)
	key(KEY_RIGHT)
	await frames(21)
	key(KEY_LEFT)
	await frames(12)
	key(KEY_DOWN)
	key(KEY_RIGHT)
	await frames(17)
	key(KEY_LEFT)
	await frames(19)
	key(KEY_ENTER)
	await frames(36)
	_mark("hangar")
	key(KEY_RIGHT)
	await frames(29)
	key(KEY_LEFT)
	await frames(28)
	key(KEY_SPACE)
	await frames(36)
	key(KEY_ENTER)
	if not await _phase("intro"):return
	_mark("prologue")
	if not await _phase("base",30):return
	_mark("crash")
	await frames(54)
	key(KEY_D)
	await frames(49)
	_check(Game.s.site_x==10,"East well reached")

func _render_tick(speed:=1)->void:
	roll+=1
	if floori(float(roll*RATE)/(60*speed))!=floori(float((roll-1)*RATE)/(60*speed)):
		await frames(1)

func _east()->void:
	await frames(17)
	key(KEY_ENTER)
	if not await _phase("dive"):return
	dive=app.screen
	dive.set_physics_process(false)
	var site:Dictionary=dive.shops.sites[0]
	var target:Vector2=dive.center_of(dive.shops.center(site))
	_mark("shaft")
	for i in 400:
		if dive.hp<=0:break
		var offset:Vector2=target-dive.actor
		var sink:bool=dive.depth<site.y
		var mine:Vector2=Vector2.DOWN if sink else offset.normalized()
		dive.jet_held=offset.y< -20 and dive.vel.y> -30
		dive.advance(DT,0 if sink else int(signf(offset.x)),sink,false,mine)
		await _render_tick()
		if dive.shops.near(dive,site):
			_mark("machine")
			key(KEY_E)
			break
	_check(dive.card=="shop","Pilot walked to open vendor")
	if dive.card!="shop":return
	await frames(22)
	key(KEY_DOWN)
	await frames(15)
	key(KEY_ENTER)
	await frames(25)
	_check(Game.s.credits==15 and Game.s.consumables.air==2,"Bought oxygen")
	key(KEY_E)
	await frames(8)
	if not dive.card.is_empty():dive.handle_back()
	for i in 46:
		dive.advance(DT,0,false,false,Vector2.ZERO,dive.fauna.assist(Vector2.RIGHT),true)
		await _render_tick()
	for pair in [[KEY_TAB,"map"],[KEY_B,"pack"],[KEY_C,"chef"]]:
		_mark(pair[1])
		key(pair[0])
		await frames(36)
		_check(dive.card==pair[1],"Open "+pair[1])
		dive.handle_back()
		await frames(6)
	await _return_home()

func _return_home()->void:
	_mark("recall")
	key(KEY_R)
	await frames(17)
	key(KEY_ENTER)
	dive.set_physics_process(true)
	if not await _phase("base"):return
	_mark("haul")
	_check(Game.s.evening and not Game.s.debrief.dead,"Return safely")
	await frames(42)

func _night()->void:
	await frames(10)
	key(KEY_ENTER)
	if not await _phase("dinner"):return
	var scene=app.screen
	_mark("prep")
	await frames(26)
	key(KEY_1)
	await frames(20)
	var menu: Array=scene.shift.DISHES
	var best:int=menu.find(scene.shift.best_dish())
	if best>=0:key(KEY_1+best)
	await frames(22)
	key(KEY_SPACE)
	await frames(5)
	_mark("service")
	_check(scene.stage=="service","Open diner")
	for i in 1400:
		if scene.stage=="report":break
		if i==104:key(KEY_X)
		if i%7==2:key(KEY_SPACE)
		if i==75:key(KEY_T)
		await frames(1)
	if scene.stage!="report":
		_check(false,"Service timed out")
		return
	_mark("settlement")
	print("Night ",scene.shift.d.report)
	await frames(51)
	key(KEY_ENTER)
	if not await _phase("base"):return
	await frames(25)
	_check(Game.s.clues>=1,"A guest shares a clue")
	if chapter!="night":return
	_mark("upgrades")
	for entry in [KEY_G,KEY_H,KEY_5,KEY_2,KEY_3,KEY_U,KEY_1]:
		key(entry)
		await frames(36)
		if entry==KEY_1:
			key(KEY_X)
			await frames(34)
			key(KEY_ESCAPE)
			await frames(7)
		for i in 3:
			if not is_instance_valid(app.screen.overlay):break
			app.screen.handle_back()
			await frames(4)
		await frames(5)


func _film_route(engaged:bool)->void:
	# Leave room for the guardian's core. Empty common materials on the
	# approach before the final seal while the pilot is still safe.
	if chapter=="guard" and dive.depth>=125 and not sorted_pack:
		sorted_pack=true
		_mark("make room")
		dive.show_card("pack")
		await frames(14)
		for id in Game.s.bag.keys():
			while Game.count(id,true)>0 and (Game.volume()>28 or Game.weight()>38):
				dive.drop_one(id,false)
		dive.hud.rebuild_card()
		await frames(12)
		dive.handle_back()
	await _render_tick(1 if engaged else 4)

func _gear(chosen:String,n:int)->void:
	while Game.s.gear[chosen]<n:
		if not Game.upgrade(chosen):
			_check(false,"Missing "+chosen)
			return

func _outfit(id:String,n:int)->void:
	var kit=preload("res://game/core/outfit.gd")
	while kit.level(Game.s,id)<n:
		if not kit.purchase(id):
			_check(false,"Missing "+id)
			return

func _cross(shaft:int)->void:
	var stops:Array=app.screen.stops()
	_check(stops.has(shaft),"Surface shaft available")
	if stops.has(shaft):
		for i in abs(stops.find(shaft)-stops.find(Game.s.site_x)):
			key(KEY_D if shaft>Game.s.site_x else KEY_A)
			await frames(2)
	await frames(17)
	_check(Game.s.site_x==shaft,"Shift dock")
	key(KEY_ENTER)
	if not await _phase("dive"):return
	dive=app.screen
	dive.set_physics_process(false)

func _fight(goal:int)->void:
	_mark("shaft "+str(goal))
	var pilot:=preload("res://tests/continental_encounters.gd").new()
	pilot.d=dive
	await pilot.fight(goal,_film_route)
	_check(pilot.failures==0,"Combat and unique loot "+str(goal))
	pilot.free()
	if failures:return
	for j in 64:
		dive.advance(DT)
		await _render_tick()
	await _return_home()

func _hunt(goal:int)->void:
	# Only routine materials and repeated hunts are fast-forwarded.
	# All three one-time parts must be won against the matching enemy.
	var stage:int=[26,58,92].find(goal)
	var tier:int=[2,3,3][stage]
	var level:=stage+1
	if stage==0:
		for id in ["cap","ore","crystal","stone","relic","chip","meat","spice"]:Game.give(id,14)
		Game.give("credits",3700)
		app.screen.rebuild()
		_mark("delivery")
		if not Game.s.quest.is_empty():
			key(KEY_5)
			await frames(25)
			await _tap("Deliver",.32)
			await frames(15)
			app.screen.close_modal()
		_mark("equipment")
		key(KEY_1)
		await frames(22)
		await _tap("Upgrade",.36)
		await frames(14)
		app.screen.close_modal()
		key(KEY_U)
		await frames(20)
		await _tap("Purchase",.37)
		await frames(16)
		app.screen.close_modal()
		key(KEY_2)
		await frames(18)
		await _tap("Upgrade",.31)
		await frames(14)
		app.screen.close_modal()
		_check(Game.s.shop.hangar==1 and Game.s.gear.rope==2 and Game.s.protection.bit==1,"Licensed for the first hunt")
	else:
		for material in ["ore","stone","crystal","chip"]:Game.give(material,16)
		Game.give("credits",3900)
		Game.give("carapace")
		if goal==92:Game.give("antitoxin")
		_outfit("bit",3 if stage==1 else 5)
	for item in ["rod","lamp","shell"]:_outfit(item,level)
	# This highlights reel skips the pearl and amber expeditions. It
	# cannot use their blueprints. The full campaign exercises all tiers.
	if stage>0:_outfit("mask",1)
	for item in ["rope","armor","oxygen"]:_gear(item,tier)
	for item in ["drill","pulse"]:_gear(item,level)
	Game.s.weapon="pulse"
	Game.s.sidearm="blade"
	Game.s.consumables.med=3
	app.queue.clear()
	mouse.visible=false
	move(Vector2(-160,-160))
	if failures:return
	await _cross([-20,40,-60][stage])
	if failures:return
	await _fight(goal)
	if failures:return
	if goal==26:await _night()
	else:await _short_shift()
	if goal!=92:
		key(KEY_4)
		await frames(20)
		mouse.visible=true
		await _tap("Repair",.39)
		_check(Game.s.repaired==level,"Fit part "+str(level))
		await frames(23)
		app.screen.close_modal()
		mouse.visible=false
		move(Vector2(-50,-50))
	else:
		_check(Game.s.clues==3 and Game.s.repaired==2 and Game.count("igniter")==1,"Last flight computer ready")
	await frames(8)

func _guardian_route()->void:
	Game.give("credits",4200)
	for id in ["crystal","ore","stone","chip"]:Game.give(id,12)
	Game.give("carapace")
	_outfit("bit",7)
	for item in ["rope","armor","oxygen","drill","pack"]:_gear(item,4)
	Game.s.consumables.med=4
	app.queue.clear()
	await _cross(-20)
	if failures:return
	await _fight(144)
	_check(Game.count("core")==1,"Guardian flame in storage")

func _departure()->void:
	if app.screen.modal_id=="haul":app.screen.close_modal()
	_check(Game.count("core")>=1 and Game.count("yeast")>=3 and Game.s.clues==3,"Ship and fuel ingredients")
	if failures:return
	_mark("repair")
	await _launch()


func _short_shift()->void:
	key(KEY_ENTER)
	if not await _phase("dinner"):return
	var scene=app.screen
	scene.set_process(false)
	scene._begin()
	_mark("visitors")
	for i in 1200:
		if scene.stage=="report":break
		if i%9==3:scene._choose()
		scene._process(1.0/RATE)
		if i%5==0:await frames(1)
	_check(scene.stage=="report" and scene.shift.d.report.served>=3,"Serve the guests on the next shift")
	if failures:return
	_mark("summary")
	scene.set_process(true)
	await frames(24)
	key(KEY_ENTER)
	await _phase("base")

# Clean plates used only by the promotional edit. Keep the animated
# wordmark, real ship, guests and twinkling windows from the game.
func _finale()->void:
	var title=app.screen
	title.layer.hide()
	var logo:=Node2D.new()
	title.add_child(logo)
	for child in title.get_children():
		if child is Label and child.text.begins_with("v0."):child.hide()
		elif child is Control and child!=title.layer and not child is TextureRect:
			child.reparent(logo,false)
	_mark("title")
	for i in 192:
		var t:=float(i)/RATE
		var scale_factor:=1.0+.08*(1-smoothstep(.10,.65,t))+.038*smoothstep(.65,8.0,t)
		logo.scale=Vector2.ONE*scale_factor
		logo.position=Vector2(346,216)*(1-scale_factor)+Vector2(0,74+36*(1-smoothstep(.0,.6,t)))
		logo.modulate.a=smoothstep(.03,.34,t)
		await frames(1)
	_restaurant_fixture()
	Game.s.phase="dinner"
	Game.s.climate=0
	Game.s.hull=0
	Game.s.look=0
	app._mount("dinner")
	var scene=app.screen
	scene._select(1)
	scene._begin()
	scene.layer.hide()
	scene.set_process(false)
	_mark("clean supper")
	for i in 336:
		if i%8==4:scene._choose()
		scene._process(1.0/RATE)
		var t:=float(i)/RATE
		var zoom:=1.0+smoothstep(1.8,7.8,t)*.82-.35*smoothstep(10.4,14.0,t)
		var center:=Vector2(720+100*smoothstep(2.0,8.0,t)-295*smoothstep(10.4,14.0,t),405-50*smoothstep(1.8,7.8,t))
		scene.position=Vector2(720,405)-center*zoom
		scene.scale=Vector2.ONE*zoom
		await frames(1)
