extends "res://tests/story_campaign.gd"
## Play an epilogue from its opening phase. Additional pilots accept
## -- seed,work_winch pairs. Completed letters, clues, equipment, groceries,
## weather protection and staff are fixtures. The pilot never edits caves,
## epilogue objectives, monsters or player health.
const Tales=preload("res://game/core/planet_stories.gd")
const Native=preload("res://game/world/depth_events.gd")


func _visit(port:int,shaft:int)->bool:
	if Game.s.world.district!=port and not _check(Game.move_district(port),"Move to "+str(port)):return false
	Game.s.site_x=shaft
	if not _check(Game.start_dive(),"Lower cable"):return false
	dive=Dive.new()
	dive.size=Vector2(1440,810)
	add_child(dive)
	dive.set_physics_process(false)
	return _check(dive.cave.stops.has(shaft),"Legal winch")


func _surface(goal:String)->bool:
	var d=dive
	var hp:float=d.hp
	var depth:int=d.deepest
	var elapsed:float=d.elapsed
	depth_time+=elapsed
	print("DIVE · ",Game.s.seed_id,"/",Game.s.world.district," @",Game.s.site_x," ",goal," ",depth,"m ",snappedf(elapsed,.01),"s HP ",snappedf(hp,.1)," O2 ",snappedf(d.oxygen,.1)," · ",Game.s.bag)
	if not _check(hp>0 and d.card.is_empty(),"Safe return "+goal+" "+d.death_cause):
		d.free()
		return false
	d._finish(false)
	d.free()
	if not _check(Game.s.phase=="base" and not Game.s.debrief.dead,"Unload"):return false
	if not _check(Game.start_dinner(),"Restaurant"):return false
	var shift:=Shift.new()
	shift.select(shift.best_dish())
	if not shift.companion().is_empty():shift.toggle_policy()
	if not _check(shift.begin(),"Begin shift"):return false
	for j in 1000:
		shift.choose()
		shift.advance(.18)
		if shift.d.stage=="report":break
	var r:Dictionary=shift.d.report
	shift_time+=shift.d.clock
	if not _check(shift.d.stage=="report","Last customer served"):return false
	Game.finish_dinner(r)
	print("BILL · ",Game.s.seed_id," ",r.get("served",0)," served ",r.get("aliens",0)," aliens ",r.get("local_dishes",{})," · ",snappedf(shift.d.clock,.01),"s · ",Tales._marks(Game.s))
	return _check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Keep local progress")


func _flight(star:int,shaft:int)->void:
	Game.new_game("endless",star)
	Game.go("base")
	var ids:=Tales._chapters(star)
	var id:int=ids[2]
	var ports:Array=Tales._route(Game.s)[2]
	var steps:Array=Tales.STEPS[id]
	Game.s.world.atlas.local_tales={str(ids[0]):Tales._full(ids[0]),str(ids[1]):Tales._full(ids[1])}
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3}
	Game.s.consumables={"bomb":4,"air":5,"med":6}
	for g in Game.s.gear:Game.s.gear[g]=4
	for g in Game.s.shop:Game.s.shop[g]=2
	Game.s.clues=3
	Game.s.protected_sky=true
	for food in ["cap","meat","spice","eel"]:Game.give(food,55)
	Game.s.kit="heavy" if id==7 else "light" if id==6 else "standard"
	Game.Arsenal.fit(Game.s,"pulse",["overdrive","ward"],4)
	print("EPILOGUE · ",star," ",Tales.TITLES[id]," ",ports)
	var clue:Dictionary=Tales.entries(Game.s)[2]
	if not _visit(clue.port,clue.x):return
	if steps[0][0]=="event":
		var item:Dictionary=Native.entries(Game.s).filter(func(e):return e.id==steps[0][1])[0]
		if not await _field_event(dive,item):
			dive.free()
			return
	else:
		var enemy:Dictionary=dive.fauna.mobs.filter(func(m):return m.elite==58)[0]
		for i in 4500:
			if dive.hp<=0 or Game.s.world.elites.has("58"):break
			if dive.hp<dive.hp_max*.48:dive.use_supply("med")
			if dive.depth<55:_shaft_step(dive)
			else:_elite_step(dive,enemy)
	if not _surface("witness"):return
	if not _check(Tales._marks(Game.s).get(str(id),0)&1!=0,"Local witness"):return
	if id==9:
		Game.give("credits",100)
		Game.give("ore",3)
		Game.give("crystal",2)
		if not _check(Tales.Relics.make(Game,"drum"),"Craft after real tuning"):return
	if not _visit(ports[0],shaft):return
	var target_depth:int=[88,90,112,82][id-6]
	for i in 3900:
		if dive.hp<=0:break
		if dive.hp<dive.hp_max*.45:dive.use_supply("med")
		if i%7==0 and dive.life:dive.life.use(dive,dive.NONE)
		if id==9 and dive.field_build.cells==3 and not dive.field_build._crowd(dive).is_empty():_press(dive,KEY_Z)
		if dive.deepest>=target_depth:
			if id==8 or (id==9 and dive.field_build.cells<3):break
			if id==6 and Game.s.bag.get("cap",0)>0 and Tales._wild(Game.s)>0:break
			if id==7 and Game.count("ore",true)*2.5+Game.count("stone",true)*2>=18:break
			if dive.deepest>target_depth+26:break
		if id==7 and i%120==0 and dive.deepest>20:dive.use_supply("bomb")
		_shaft_step(dive)
	if not _surface("work"):return
	if not _check(Tales._marks(Game.s).get(str(id),0)&2!=0,"Crucible"):return
	clue=Tales.entries(Game.s)[2]
	if not _visit(clue.port,clue.x):return
	for i in Pilot.Gate.LIMIT:
		if dive.hp<=0 or Game.s.boss_dead:break
		if dive.hp<dive.hp_max*.48:dive.use_supply("med")
		if dive.oxygen<20:dive.use_supply("air")
		if dive.fauna.boss_active:Pilot.run(dive,DT)
		else:_shaft_step(dive)
	if not _surface("guardian"):return
	_check(Game.s.boss_dead and Tales.entries(Game.s)[2].done,"Guardian and final supper")
	print("ENDING · ",star," ",Game.s.warden," rank ",Tales.entries(Game.s)[2].step," · cumulative ",snappedf(depth_time,.01),"s + ",snappedf(shift_time,.01),"s")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://story-orbits-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var args:=OS.get_cmdline_user_args()
	var samples:={1008:0}
	if not args.is_empty():
		samples.clear()
		for pair in args:samples[int(pair.get_slice(",",0))]=int(pair.get_slice(",",1))
	for star in samples:await _flight(star,samples[star])
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("NATIVE EPILOGUE · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))
