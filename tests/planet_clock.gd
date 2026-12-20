extends "res://tests/story_campaign.gd"
## Fresh, independent endless starts. The finish line is the first paid
## takeoff. It does not imply completion of either of the local stories.
## Use -- --sizes for one seed per size, or -- --planets=17,19,23.
const Dinner=preload("res://game/food/dinner.gd")
const Laws=preload("res://game/world/planet_laws.gd")
var scan:=false
var prep_ticks:=0
var service_ticks:=0
var moves:=0
var market_fuel:=0


func _enter(_requested:int)->bool:
	var shaft:int=WELLS[Game.s.day-1]
	if shaft!=Game.s.site_x:moves+=1
	return await super._enter(shaft)


func _night()->bool:
	if not Game.start_dinner():return false
	var ui:=Dinner.new()
	add_child(ui)
	ui.set_process(false)
	_press(ui,KEY_ENTER)
	# At 3x a Space press every 0.2 s gives one choice per 0.6 shift seconds.
	for i in 600:
		if ui.stage!="service":break
		if i in [1,2]:_press(ui,KEY_X)
		if i%2==0:_press(ui,KEY_SPACE)
		ui._process(.1)
		service_ticks+=1
	if ui.stage!="report":
		ui.free()
		return false
	shift_time+=ui.shift.d.clock
	ui._process(.25)
	prep_ticks+=1
	_press(ui,KEY_ENTER)
	ui.free()
	return Game.s.phase=="base" and not Game.s.evening


func _start(seed_id:int)->bool:
	days_mined=0
	service_ticks=0
	prep_ticks=0
	depth_time=0.
	shift_time=0.
	moves=0
	market_fuel=0
	saves=0
	Game.new_game("endless",seed_id)
	if not _check(Game.s.fuel==0 and Game.s.credits==35 and not Game.can_leave(),"Stock start"):return false
	var size:=Dive.Caverns.dimensions(seed_id,false)
	var weather:int=Game.s.climate
	for n in WELLS.size():
		if not await _sortie(0) or not _check(await _night(),"Finish dinner"):return false
		while Game.s.fuel<Game.minimum_fuel() and Game.count("yeast")>0:
			if not Game.make_fuel():return false
		while Game.s.fuel<Game.minimum_fuel() and Game.s.market and Game.s.market_left>0 and Game.s.credits>=45:
			if not Game.make_fuel("market"):return false
			market_fuel+=1
		if Game.can_leave():break
		if not Game.s.protected_sky and Game.s.credits>=Game.Records.db().skies[weather].cost:
			if not Game.install_guard():return false
	var ok:=Game.launch()
	if ok:_cinematic()
	print("PLANET_CLOCK ",JSON.stringify({"seed":seed_id,"width":size.x,"height":size.y,"climate":weather,
		"rules":Laws.profile(seed_id).name,"days":days_mined,"dive":depth_time,"service":service_ticks*.1,
		"shift":shift_time,"bill":prep_ticks*.25,"moves":moves,"market":market_fuel,
		"fuel":Game.s.fuel,"finish":ok and Game.s.phase=="space"}))
	return _check(ok and Game.s.phase=="space","Leave "+str(seed_id))


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://map-clock-"+str(OS.get_process_id())
	Game.storage.previous=""
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var seeds:=[51,46,56]
	for arg in OS.get_cmdline_user_args():
		if arg=="--sizes":
			var picks:={}
			for id in range(101,1101):
				var size:=Dive.Caverns.dimensions(id,false)
				picks.get_or_add(size,id)
				if picks.size()==35:break
			seeds=picks.values()
			_check(seeds.size()==35,"All sizes")
		elif arg.begins_with("--planets="):
			seeds=[]
			for part in arg.trim_prefix("--planets=").split(","):seeds.append(int(part))
	scan="--manifest" in OS.get_cmdline_user_args()
	var finished:=0
	for key:int in seeds:
		if scan:
			var nodes:=[]
			for chapter:int in Game.PlanetStories._chapters(key):
				var tasks:=[]
				for step:Array in Game.PlanetStories.STEPS[chapter]:
					tasks.append([step[0],step[1],step[2]])
				nodes.append({"title":Game.PlanetStories.TITLES[chapter],"tasks":tasks})
			print("MAP_PLAN ",JSON.stringify({"seed":key,"chapters":nodes}))
			finished+=1
		elif await _start(key):finished+=1
		else:
			print("BLOCKED SEED ",key)
			if is_instance_valid(dive):dive.free()
	_check(finished==seeds.size(),"Every planet reaches orbit")
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("PLANET PACE · ",finished," maps | ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))
