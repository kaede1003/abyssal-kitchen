extends Node
## Standalone dives from recorded pre-entry saves. After contact, read only
## the existing puzzle repeater. Validate the receipt after a living recall.
const Bench=preload("res://tests/blind18/bench.gd")
const Pilot=Bench.Runner
const Tape=preload("res://game/replay/capture.gd")
const Track=preload("res://game/replay/dive_track.gd")
const Controls=Pilot.Controls
var recorder:=Tape.new()
var folder:=""
var dest:=""
var expected:=[]
var goals:=[206,207,208,181]
var relief:=107


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.settings.motion=true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--joined="):folder=arg.trim_prefix("--joined=")
		if arg.begins_with("--out="):dest=arg.trim_prefix("--out=")
		if arg.begins_with("--relief="):relief=int(arg.trim_prefix("--relief="))
		if arg.begins_with("--goal="):goals=[int(arg.trim_prefix("--goal="))]
	var ok:=true
	for goal in goals:
		if not _record(goal):ok=false
	if ok:ok=recorder.export_to(dest,"M18 · 顺流探井与深层机关")
	if ok:ok=_verify()
	if not ok:push_error("Voyage verification failed "+recorder.failed)
	recorder.cancel()
	await Sound.shutdown()
	print("CROSSING VOYAGE ",ok)
	get_tree().quit(int(not ok))


func _mount():
	Game.playing=true
	Game._prepare_biomes()
	var d:=Bench.Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_process(false)
	d.set_physics_process(false)
	return d


func _receipt(goal:int)->bool:
	if Game.s.phase!="base" or not Game.s.evening or not Game.storage._valid(Game.s):return false
	if goal==181:return Game.s.crew.has("captain")
	return Game.s.world.atlas.get("chapters",{}).has(str(goal-201))


func _record(goal:int)->bool:
	var path:=folder.path_join("%04d-dive.json"%Bench.FIRST[goal])
	var original:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	Game.s=Game.storage._as_ints(original.state)
	Game.s.world.atlas.gulf=true
	Game.s.world.continent.relief=relief
	if not Game.storage._valid(Game.s) or not recorder.begin("dive"):return false
	recorder.part.title={206:"双月星盘",207:"余烬列车",208:"昨日的餐桌",181:"最后的领航员"}[goal]
	var d=_mount()
	Game.replay_sink=recorder
	if Game.s.weapon!="pulse":Controls.key(d,KEY_Q)
	var target:=Pilot.Observe.target_depth(goal)
	var meter:=Bench.Meter.new()
	meter.begin(d)
	var result:=Pilot.run(d,goal,target,false,meter)
	print("CONTACT ",goal," ",result," ",snappedf(d.elapsed,.01)," prepared ",d.current.prepared)
	var done:=result=="arrived" and _operate(d,goal,target)
	if done:
		Controls.key(d,KEY_R)
		Controls.key(d,KEY_ENTER)
		for i in 90:
			if Game.s.phase=="base":break
			d._physics_process(1./60.)
	Game.replay_sink=null
	print("HOME ",goal," ",done," receipt ",_receipt(goal)," time ",snappedf(d.elapsed,.01))
	expected.append([d.actor,d.hp,d.oxygen,Game.s.stock.duplicate()])
	d.free()
	return recorder.seal() and done and _receipt(goal)


func _operate(d,goal:int,target:int)->bool:
	var panel=d.lifeboat if goal==181 else d.saga.parts[goal-201]
	var controller=preload("res://tests/routes_pilot.gd").new() if goal in [206,207] else preload("res://tests/terminal_pilot.gd").new()
	for i in Controls.LIMIT:
		if d.hp<=0. or d.recovering or not d.card.is_empty():return false
		if d.hp<d.hp_max*.5 and d.repair_wait<=0. and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<24. and Game.s.consumables.air>0:d.use_supply("air")
		var signs:Dictionary=panel.signal_view(d)
		if signs.get("done",false):return true
		if signs.is_empty():return false
		var o:=Pilot.Observe.screen(d,goal,0,target,signs)
		var a:Dictionary=controller.step(o)
		# A side tunnel may feed the old cable into the machine from the
		# wrong direction. Use W+J at the mast to clear an unopened roof.
		if a.get("reel",false) and signs.compass.y<0 and not signs.compass.x and not a.has("shot"):
			a.mine=Vector2.UP
		if i%600==0 or i<160 and i%20==0:print("PANEL ",goal," ",i," ",d.actor," ",o.sign," ",a)
		Controls.apply(d,a)
	return false


func _verify()->bool:
	var tape:=Tape.Tape.new()
	if not tape.open(dest):return false
	Game.replay_playing=true
	var ok:=true
	for i in goals.size():
		var clip:=tape.get_part(i)
		Game.s=clip.state
		var d=_mount()
		var idx:=0
		var op:=""
		var held:=[]
		for frame in clip.ticks:
			while idx<clip.events.size() and clip.events[idx][0]==frame:
				var row:Array=clip.events[idx]
				if not Track.valid(row[1],row[2]):return false
				if row[1]=="dive":Track.command(d,row[2])
				else:
					op=row[1]
					held=row[2]
				idx+=1
			if op=="d":Track.step(d,held)
			elif op=="recall":Track.recall(d)
		var same:bool=[d.actor,d.hp,d.oxygen,Game.s.stock]==expected[i] and _receipt(goals[i])
		print("REPLAY ",goals[i]," ",clip.ticks," ticks ",same)
		ok=ok and same
		d.free()
	Game.replay_playing=false
	tape.close()
	return ok
