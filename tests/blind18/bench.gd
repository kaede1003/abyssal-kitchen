extends Node
## Paired trials: virgin district on first descent in a recorded M17 story.
const Dive:=preload("res://game/world/expedition.gd")
const Runner:=preload("res://tests/blind18/runner.gd")
const Meter:=preload("res://tests/blind18/meter.gd")
const FIRST:={208:365,181:373,206:244,207:252}
var folder:=""
var out:FileAccess
var variant:=""
var debug:=false


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var seeds:=[107,923,3793,7617]
	var jobs:=[208,181,206,207]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--joined="):folder=arg.trim_prefix("--joined=")
		if arg.begins_with("--out="):out=FileAccess.open(arg.trim_prefix("--out="),FileAccess.WRITE)
		if arg.begins_with("--variant="):variant=arg.trim_prefix("--variant=")
		if arg=="--trace":debug=true
		if arg.begins_with("--goals="):jobs=_numbers(arg.trim_prefix("--goals="))
		if arg.begins_with("--seeds="):seeds=_numbers(arg.trim_prefix("--seeds="))
	var failures:=0
	if not out or not DirAccess.dir_exists_absolute(folder) or seeds.is_empty() or jobs.is_empty() or variant not in ["base","gulf","direct"]:
		push_error("Pass --joined=<M17 recording directory> --out=<new jsonl file> --variant=base|gulf|direct")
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
				print("APPROACH ",variant," ",goal," ",geology," ",trial.status," ",trial.frames," ",trial.straight," ",trial.contact," ",trial.broken," ",trial.new," ",trial.returned," ",trial.valid)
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
	var record:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not record is Dictionary or not record.get("state") is Dictionary:return {}
	if not record.get("extra") is Dictionary or record.extra.get("goal")!=goal:return {}
	var snap:Dictionary=Game.storage._as_ints(record.state)
	if snap.phase!="dive" or not snap.dive.is_empty() or not snap.bag.is_empty() or snap.world.size()!=5 or not snap.world.has_all(["continent","district","theme","journey","atlas"]):return {}
	if not Game.storage._valid(snap) or not snap.world.atlas.get("crosscut",false) or snap.world.atlas.has("gulf"):return {}
	snap.world.continent.relief=geology
	if variant!="base":snap.world.atlas.gulf=true
	Game.s=snap
	Game.playing=true
	Game._prepare_biomes()
	if not Game.storage._valid(Game.s):return {}
	var stock:Dictionary=Game.s.stock.duplicate()
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_process(false)
	d.set_physics_process(false)
	if d.seen.size()!=d.cave.width*(d.cave.depth+1) or (goal>=206 and not d.saga.parts.has(goal-201)) or (variant!="base" and not d.get("current")):
		d.free()
		return {}
	if Game.s.weapon!="pulse":Runner.Controls.key(d,KEY_Q)
	var meter:=Meter.new()
	meter.begin(d)
	var target:=Runner.Observe.target_depth(goal)
	var status:=Runner.run(d,goal,target,variant=="direct",meter,debug)
	var trial:=meter.results(d)
	if status.is_empty() or not trial.has("frames") or trial.frames<=0:
		d.free()
		return {}
	trial.merge({"file":FIRST[goal],"variant":variant,"goal":goal,"target":target,"relief":geology,"day":Game.s.day,
		"arrived":status=="arrived","status":status,"source":FileAccess.get_sha256(path)})
	if d.hp>0 and d.card.is_empty() and not d.recovering:
		Runner.Controls.key(d,KEY_R)
		Runner.Controls.key(d,KEY_ENTER)
		for i in 90:
			d._physics_process(1./60.)
			if Game.s.phase=="base":break
	trial.returned=Game.s.phase=="base" and Game.s.evening and Game.s.debrief.get("haul",{})==trial.bag
	trial.net={}
	for key in Game.s.stock.merged(stock):
		var delta:int=Game.s.stock.get(key,0)-stock.get(key,0)
		if delta:trial.net[key]=delta
	trial.valid=Game.storage._valid(Game.s)
	d.free()
	return trial
