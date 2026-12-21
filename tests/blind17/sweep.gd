extends Node
## Offline experiment. Only virgin regions in the captured M16 campaign
## are eligible. Each paired trial reloads its own immutable pre-dive state.
const Dive=preload("res://game/world/expedition.gd")
const Runner=preload("res://tests/blind17/runner.gd")
const Meter=preload("res://tests/blind17/meter.gd")
const FIRST:={126:241,206:255,207:262,208:381,181:388}
var folder:=""
var out:FileAccess
var modern:=false
var debug:=false


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var seeds:=[107,923,3793,7617]
	var jobs:=[208,181,206,207,126]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--joined="):folder=arg.trim_prefix("--joined=")
		if arg.begins_with("--out="):out=FileAccess.open(arg.trim_prefix("--out="),FileAccess.WRITE)
		if arg=="--m17":modern=true
		if arg=="--trace":debug=true
		if arg.begins_with("--goals="):jobs=_numbers(arg.trim_prefix("--goals="))
		if arg.begins_with("--seeds="):seeds=_numbers(arg.trim_prefix("--seeds="))
	var failures:=0
	if not out or not DirAccess.dir_exists_absolute(folder) or seeds.is_empty() or jobs.is_empty():
		push_error("Pass --joined=<M16 recording directory> --out=<new jsonl file>")
		failures+=1
	else:
		for goal in jobs:
			for geology in seeds:
				var trial:=_dive(goal,geology)
				if trial.is_empty():
					failures+=1
					push_error("Invalid fixture for mission "+str(goal))
					break
				out.store_line(JSON.stringify(trial))
				out.flush()
				print("SURVEY ",goal," ",geology," ",trial.status," ",trial.activation," ",trial.frames," ",trial.receipt," ",trial.valid)
				if not trial.valid:failures+=1
		out.close()
	await Sound.shutdown()
	get_tree().quit(int(failures>0))


func _numbers(raw:String)->Array:
	var ids:=[]
	for s in raw.split(","):ids.append(int(s))
	return ids


func _dive(goal:int,geology:int)->Dictionary:
	if goal not in FIRST:return {}
	var path:=folder.path_join("%04d-dive.json"%FIRST[goal])
	if not FileAccess.file_exists(path):return {}
	var record:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	if record.extra.goal!=goal:return {}
	var snap:Dictionary=Game.storage._as_ints(record.state)
	if snap.phase!="dive" or not snap.dive.is_empty() or snap.world.size()!=5 or not snap.world.has_all(["continent","district","theme","journey","atlas"]):return {}
	if not Game.storage._valid(snap):return {}
	snap.world.continent.relief=geology
	if modern:snap.world.atlas.crosscut=true
	Game.s=snap
	Game.playing=true
	Game._prepare_biomes()
	if not Game.storage._valid(Game.s):return {}
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_process(false)
	d.set_physics_process(false)
	if Game.s.weapon!="pulse":Runner.key(d,KEY_Q)
	var run:=Runner.new()
	run.trace=debug
	var meter:=Meter.new()
	meter.begin(d)
	run.log_frame=meter.sample
	var done:=run.run(d,goal)
	var trial:=meter.results(d)
	trial.merge({"file":FIRST[goal],"version":17 if modern else 16,"goal":goal,"relief":geology,"day":Game.s.day,
		"activation":run.activation,"status":run.result,"source":FileAccess.get_sha256(path)})
	if d.hp>0 and d.card.is_empty() and not d.recovering:
		Runner.key(d,KEY_R)
		Runner.key(d,KEY_ENTER)
		for i in 90:
			d._physics_process(1./60.)
			if Game.s.phase=="base":break
	trial.returned=Game.s.phase=="base" and Game.s.evening and Game.s.debrief.get("haul",{})==trial.bag
	trial.receipt=done and trial.returned and _receipt(goal)
	trial.valid=Game.storage._valid(Game.s)
	d.free()
	return trial


func _receipt(goal:int)->bool:
	if goal in [126,181]:return Game.s.crew.has("captain" if goal==181 else "lookout")
	return Game.s.world.atlas.get("chapters",{}).get(str(goal-201),{}).get("choice",-1)==0
