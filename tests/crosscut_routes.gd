extends Node
## Run from fresh campaigns or --fixtures=<M16 joined> for the original
## crew and equipment. Only mission cards and lit instruments drive inputs.
const Runner=preload("res://tests/blind17/runner.gd")
const Paths=preload("res://game/world/crosscut_paths.gd")
const Chapters=preload("res://game/world/chapters.gd")
const Dive=preload("res://game/world/expedition.gd")
const RECORD:={107:355,118:355,206:255,207:262}
var failures:=0
var checks:=0
var trace:=false
var fixtures:=""
var sampled:=false
var low:float
var high:float


func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		push_error(label)
		failures+=1
	return ok


func _sample(d,_a:Dictionary,active:bool)->void:
	if not active:return
	low=minf(low,d.actor.x)
	high=maxf(high,d.actor.x)
	if sampled or high-low<160.:return
	sampled=true
	d.sync_save()
	if not check(Game.storage.write(1,Game.s,true),"Checkpoint while away from the winch"):return
	var backup:Dictionary=Game.storage.load_slot(1)
	if not check(not backup.is_empty(),"Read the checkpoint"):return
	if backup.dive.has("depth_events"):
		var state:Dictionary=backup.dive.depth_events
		var events=preload("res://game/world/depth_events.gd").new()
		events.setup(d,state)
		check(events.task.get("reach")==d.depth_events.task.reach,"Same field branch after reload")
		state.reach=Paths.MAX_RUN+1
		events.setup(d,state)
		check(events.task.is_empty(),"Reject malformed field span")
	else:
		var renewed:=Chapters.new()
		renewed.setup(d,backup.dive.chapters)
		# Save JSON restores exact integral values as ints, even for
		# the carriage's fractional travel and charge fields.
		var original:Dictionary=d.saga.packed()
		var resumed:Dictionary=renewed.packed()
		check(original.keys()==resumed.keys(),"Same chapters after reload")
		for chapter in original:
			var old:Dictionary=original[chapter]
			var restored:Dictionary=resumed.get(chapter,{})
			check(old.size()==restored.size(),"Same track state")
			for key in old:
				if old[key] is float:
					check(is_equal_approx(old[key],restored.get(key,-1.)),"Resumed motion "+key)
				else:check(restored.get(key)==old[key],"Resumed dial or track "+key)
		var record:Dictionary=backup.dive.chapters.values()[0]
		record.arms[0]=Paths.MAX_RUN+1
		check(not Chapters.valid(backup),"Reject malformed wing length")


func _start(goal:int)->bool:
	if fixtures.is_empty():
		Game.new_game("story",42)
		Game.go("base")
		Game.s.repaired=2
		Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3,"jet":3}
		for id in Game.s.gear:Game.s.gear[id]=4
		Dive.Arsenal.fit(Game.s,"pulse",[],3)
		if goal>=206:
			var chapter:Dictionary=Chapters.manifest(Game.s)[goal-201]
			if not check(Game.move_district(chapter.port),"Move to public field"):return false
			Game.s.site_x=chapter.x
		else:Game.s.site_x=-100 if goal==107 else 120
		return check(Game.start_dive(),"Deploy")
	var path:=fixtures.path_join("%04d-dive.json"%RECORD[goal])
	if not check(FileAccess.file_exists(path),"Expected test fixture "+path):return false
	Game.s=Game.storage._as_ints(JSON.parse_string(FileAccess.get_file_as_string(path)).state)
	if not check(Game.storage._valid(Game.s),"Valid legacy source"):return false
	Game.s.world.atlas.crosscut=true
	if goal==118:Game.s.site_x=120
	Game.playing=true
	Game._prepare_biomes()
	return true


func _run(goal:int)->void:
	if not _start(goal):return
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_process(false)
	d.set_physics_process(false)
	var board:Variant=d.depth_events if goal<206 else d.saga.parts[goal-201]
	var initial:Dictionary=board.signal_view(d,goal) if goal<206 else board.signal_view(d)
	check(initial.is_empty(),"No route sign before attachment")
	if Game.s.weapon!="pulse":Runner.key(d,KEY_Q)
	var pilot:=Runner.new()
	pilot.log_frame=_sample
	pilot.trace=trace
	sampled=false
	low=INF
	high=-INF
	var ok:=pilot.run(d,goal)
	if check(ok,"Mission %d: %s"%[goal,pilot.result]):
		check(sampled and high-low>=300.,"Cross an actual span of at least fifteen metres")
		d.sync_save()
		check(Game.storage._valid(Game.s),"Valid completed dive")
		Runner.key(d,KEY_R)
		Runner.key(d,KEY_ENTER)
		for tick in 90:
			d._physics_process(1./60.)
			if Game.s.phase=="base":break
		check(Game.s.phase=="base" and Game.s.evening,"Live return")
		if goal>=206:
			check(Game.s.world.atlas.get("chapters",{}).get(str(goal-201),{}).get("choice",-1)==0,"Original chapter receipt")
		else:
			check(Game.s.world.get("expeditions",{}).has("cargo" if goal==107 else "lens"),"Original field receipt")
		check(Game.storage._valid(Game.s),"Valid settlement")
	print("ROUTE ",goal," ",pilot.result," active span ",snappedf((high-low)/20.,.01),"m")
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0.,0.,0.)
	Game.storage.folder="user://crosscut-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var goals:="107,118,206,207"
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg.begins_with("--goals="):goals=arg.trim_prefix("--goals=")
		if arg.begins_with("--fixtures="):fixtures=arg.trim_prefix("--fixtures=")
	for goal in goals.split(","):_run(int(goal))
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("CROSSCUT · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
