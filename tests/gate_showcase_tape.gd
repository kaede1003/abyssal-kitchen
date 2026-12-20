extends "res://tests/gate_showcase.gd"
## Build independent controller replays from the full-HP arrival slots.
## Only the isolated entry copies use the advertised preview health pool.
## The file stores the starting save and the actual controls, never the
## proof trajectory. Re-open the finished tape and compare every tick.
## --entries=/path/trials --series=/path/04.akrep
const Tape=preload("res://game/replay/tape.gd")
const Controls=preload("res://game/replay/dive_track.gd")
const Chain=preload("res://game/art/wyrm_chain.gd")
const TITLE:="古门十六战 · 短耐久演示"
var folder:=""
var series:=""
var snapshot:Dictionary={}
var records:Array=[]
var source:=Inputs.new()


class Inputs extends RefCounted:
	var ui_origin:=false
	var ticks:=0
	var events:Array=[]
	var previous:Array=[]

	func event(op:String,data:Array)->void:
		if op!="d" or previous!=data:
			events.append([ticks,op,data.duplicate()])
		previous=data if op=="d" else []
		if op in ["d","recall"]:ticks+=1


func _load()->bool:
	if is_instance_valid(d):d.free()
	var original:=folder.path_join(expected).path_join("entry.sav")
	var slot:=ProjectSettings.globalize_path(Game.storage._path(2))
	if not check(DirAccess.copy_absolute(original,slot)==OK,"Copy "+expected):return false
	if not check(Game.read_slot(2) and not Game.storage.recovered,"Genuine gate arrival"):return false
	var state:Dictionary=Game.s.duplicate(true)
	if not check(state.warden==expected and state.phase=="dive" and not state.boss_dead,"Active "+expected):return false
	var m:Dictionary={}
	for foe in state.dive.foes:
		if foe.kind=="boss":
			if not check(m.is_empty(),"Exactly one resident"):return false
			m=foe
	if not check(not m.is_empty() and m.hp==m.total and m.gate_pool==m.total and m.total>=126000,"Full original guardian"):return false
	var original_hp:int=m.hp
	if expected=="B014":
		m.plate_hp=segment_hp
		m.plates.fill(m.plate_hp)
		m.skull_hp=46
		m.hp=m.plates.size()*m.plate_hp+m.skull_hp
		m.total=m.hp
		state.world.guardian_body=Chain.world_state(m)
	else:
		m.hp=1170
		m.total=m.hp*2
		m.ward=2
	m.gate_pool=m.total
	state.world.guardian_pool=m.total
	state.world.guardian_hp=m.hp
	state.world.guardian_ward=m.ward
	if not check(Game.storage.write(3,state,true),"Valid preview starting state"):return false
	snapshot=Game.storage.load_slot(3)
	if not check(not snapshot.is_empty() and not Game.storage.recovered,"Read back preview"):return false
	Game.s=snapshot.duplicate(true)
	mount()
	var resident:Dictionary=d.fauna.guardian
	if not check(d.fauna.boss_active and resident.hp==m.hp and resident.gate_pool==m.total and resident.total==m.total,"Configured live pool"):return false
	if not check(Game.count("core",true)==0 and resident.ward==m.ward,"No reward at start"):return false
	print("TAPE LOAD ",expected," original ",original_hp," preview ",resident.hp,"/",resident.total)
	last_center=resident.p
	body_at=resident.p
	source=Inputs.new()
	d.set_meta("showcase_pilot",Driver.Gate.Showcase.new())
	Game.replay_sink=source
	return true


func _make_part(writer)->bool:
	track.clear()
	changes.clear()
	impact=-1
	peak=0.
	duration=0.
	var ok:=_simulate()
	Game.replay_sink=null
	if is_instance_valid(d) and d.has_meta("showcase_pilot"):
		var pilot = d.get_meta("showcase_pilot")
		print("FOOTWORK ",expected," ticks ",pilot.steps," on floor ",pilot.on_floor," span ",roundi(pilot.farthest-pilot.closest),
			" jumps ",pilot.jumping," jet ",pilot.jets," turns ",pilot.turns," wet ",pilot.swimmers," hatch ",pilot.escorts," hp ",d.hp)
	if not ok:return false
	if not check(source.ticks==track.size()-1,"One pilot input per 60 Hz tick"):return false
	var row:={"title":"%s · %s · 短耐久"%[expected,d.fauna.boss_name()],
		"phase":"dive","state":snapshot,"ticks":source.ticks,"events":source.events}
	if not check(writer.append(row),"Encode "+expected+" "+writer.error):return false
	records.append({"key":expected,"impact":impact,"track":track.duplicate(),"ticks":source.ticks})
	print("TAPE PART ",expected," ticks ",source.ticks," actions ",source.events.size()," impact ",impact)
	d.free()
	return true


func _write_tape(path:String)->bool:
	var writer=Tape.new()
	if not check(writer.create(path,TITLE,42),"Create series "+writer.error):return false
	for code in range(1,17):
		expected="B%03d"%code
		if not _make_part(writer):
			writer.close()
			return false
	return check(writer.finish(),"Finalize series "+writer.error)


func _verify_part(part:Dictionary,proof:Dictionary)->bool:
	if not check(Game.storage._valid(part.state) and part.state.warden==proof.key and part.ticks==proof.ticks,"Decoded gate state"):return false
	Game.s=part.state.duplicate(true)
	Game._prepare_biomes()
	mount()
	var m:Dictionary=d.fauna.guardian
	if not check(d.fauna.boss_active and m.hp==Game.s.world.guardian_hp and m.total==Game.s.world.guardian_pool,"Replay starts on live terrain"):return false
	last_center=m.p
	body_at=m.p
	if not check(_state()==proof.track[0],"Replay frame zero "+proof.key):return false
	var cursor:=0
	var held:Array=[]
	for tick in part.ticks:
		var recall:=false
		while cursor<part.events.size() and part.events[cursor][0]==tick:
			var event:Array=part.events[cursor]
			var action:String=event[1]
			var args:Array=event[2]
			cursor+=1
			if not check(Controls.valid(action,args),"Valid controls "+action):return false
			match action:
				"d":held=args
				"recall":recall=true
				"dive":
					if not Controls.command(d,args):return check(false,"Command rejected "+str(args))
				_:return check(false,"Unexpected control "+action)
		if recall:Controls.recall(d)
		elif not held.is_empty():Controls.step(d,held)
		else:return check(false,"Missing first motion")
		var now:=_state()
		if now!=proof.track[tick+1]:
			print("TAPE DRIFT ",proof.key," tick ",tick," expected ",proof.track[tick+1]," replay ",now)
			return check(false,"Replay trajectory diverged")
		if tick+1==proof.impact:
			if not check(_cleared() and not _remains().is_empty(),"Actual lethal hit "+proof.key):return false
	if not check(cursor==part.events.size() and _cleared() and _remains().is_empty(),"One core, surviving pilot, complete finale"):return false
	print("TAPE VERIFIED ",proof.key," ",part.ticks," ticks · HP ",d.hp," · core ",Game.count("core",true))
	d.free()
	return true


func _decode(path:String)->bool:
	var reader=Tape.new()
	if not check(reader.open(path),"Read tape "+reader.error):return false
	if not check(reader.info.parts.size()==16 and records.size()==16,"Exactly sixteen independent chapters"):return false
	Game.replay_playing=true
	for i in records.size():
		var part:Dictionary=reader.get_part(i)
		if not check(not part.is_empty(),"Decode part "+str(i)+" "+reader.error):return false
		if not _verify_part(part,records[i]):return false
	print("TAPE TOTAL ",reader.info.total," ticks · ",reader.info.total/60.," seconds")
	reader.close()
	return true


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Game.storage.folder="user://gate-series-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--entries="):folder=arg.trim_prefix("--entries=")
		if arg.begins_with("--series="):series=arg.trim_prefix("--series=")
	if check(folder.is_absolute_path() and series.is_absolute_path() and series.get_extension()=="akrep","Provide --entries and --series"):
		var staging:=series.get_basename()+".verify-%d.akrep"%OS.get_process_id()
		if _write_tape(staging) and _decode(staging):
			check(DirAccess.rename_absolute(staging,series)==OK,"Publish verified series")
	Game.replay_sink=null
	Game.replay_playing=false
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("GATE SERIES · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
