extends "res://tests/depth_events.gd"
## Terminal regression. A fixture supplies equipment, never instructions.
## Run on fresh worlds, or use --fixtures=<dir> for the late campaign.
const Runner=preload("res://tests/blind17/runner.gd")
const Pilot17=preload("res://tests/terminal_pilot.gd")
var left:float
var right:float
var ticks:=0
var active_ticks:=0
var used:=0
var fixtures:=""


func _observe(dive,a:Dictionary,active:bool)->void:
	ticks+=1
	if not active:return
	if a.get("use",false):used+=1
	if not active_ticks:
		left=dive.actor.x
		right=dive.actor.x
	active_ticks+=1
	if dive.depth>160:
		left=minf(left,dive.actor.x)
		right=maxf(right,dive.actor.x)
	if trace and active_ticks%30==0:
		print("TERMINAL ",active_ticks," actor ",dive.actor," ",dive.vel," ",dive.exposure," ",a)


func _run(goal:int,meal:int,relief:int)->void:
	var name:="larder" if goal==208 else "captain"
	if fixtures.is_empty():
		Game.new_game("story",42)
		Game.go("base")
		Game.s.repaired=3
		Game.s.protection={"bit":8,"lamp":3,"rod":3,"mask":3,"shell":3}
		for k in Game.s.gear:Game.s.gear[k]=4
		Game.s.crew={"doctor":1,"engineer":1,"lookout":1}
		Expedition.Arsenal.fit(Game.s,"pulse",[],3)
		if not check(Game.move_district(18 if goal==208 else 23),"Berth at requested port"):return
		Game.s.site_x=60 if goal==208 else -60
		if not check(Game.start_dive(),"Launch"):return
	else:
		var suffix:="0381-dive.json" if goal==208 else "0388-dive.json"
		Game.s=Game.storage._as_ints(JSON.parse_string(FileAccess.get_file_as_string(fixtures.path_join(suffix))).state)
	Game.s.world.atlas.crosscut=true
	Game.s.world.continent.relief=relief
	Game.playing=true
	Game._prepare_biomes()
	mount()
	var rig=d.saga.parts[7] if goal==208 else d.lifeboat
	check(rig.signal_view(d).is_empty(),"No telemetry before the player connects")
	if not check(rig.loom!=null,"Find a pair of reachable rails"):
		d.free()
		return
	var start:Array=rig.loom.layout.duplicate()
	check(start[2]+start[5]>=34,"Distinct wings")
	ticks=0
	active_ticks=0
	used=0
	var test:=Runner.new()
	test.trace=trace
	test.log_frame=_observe
	var ok:=test.run(d,goal,meal)
	print("TERMINAL ",name," ",relief," dinner=",meal," success=",ok," ",test.result," time=",ticks/60.," active=",active_ticks/60.," uses=",used," span=",(right-left)/20.," hp=",d.hp," O2=",d.oxygen)
	if check(ok,name+" / "+str(relief)+" "+test.result):
		check((right-left)/20.>30.,"Travel across at least thirty columns below 160 m")
		if goal==208:check(rig.task.choice==meal,"Transmit the chosen packet")
		d.sync_save()
		var again=d.saga.packed()["7"] if goal==208 else d.lifeboat.packed()
		check(again.loom==start,"Save the fitted route")
		var invalid:Dictionary=Game.s.duplicate(true)
		if goal==208:
			invalid.dive.chapters["7"].loom[2]=0
			check(not d.saga.valid(invalid),"Reject walls collapsing to zero distance")
		else:
			invalid.dive.lifeboat.loom.clear()
			check(not d.lifeboat.valid(invalid),"Reject erased route")
		d.free()
		if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,
				"Save and restore the active branch from disk"):return
		mount()
		var reloaded=d.saga.parts[7] if goal==208 else d.lifeboat
		check(reloaded.loom.layout==start and reloaded.signal_view(d).done,"Reload actual excavations with same deck")
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://terminal-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var seeds:=PackedStringArray(["107"])
	var goals:=PackedStringArray(["208","181"])
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg.begins_with("--seeds="):seeds=arg.trim_prefix("--seeds=").split(",")
		if arg.begins_with("--goals="):goals=arg.trim_prefix("--goals=").split(",")
		if arg.begins_with("--fixtures="):fixtures=arg.trim_prefix("--fixtures=")
	for lamps in range(16):check(Pilot17.plan(lamps)>=0,"All four-lamp readings soluble")
	for seed_ in seeds:
		for goal in goals:
			_run(208 if goal=="meal" else int(goal),int(goal=="meal"),int(seed_))
	for path in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("TERMINAL · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
