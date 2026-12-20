extends Node
## Exercise a real launch and a saved gate. No state correction on playback.
## --door=/absolute/path/to/entry.sav adds a campaign encounter.
const Dive=preload("res://game/world/expedition.gd")
const Track=preload("res://game/replay/dive_track.gd")
const Codec=preload("res://game/replay/tape_values.gd")
const Pilot=preload("res://tests/hunt_inputs.gd")
const DT:=1./60.
var errors:=0
var ticks:=0


class Sink:
	var ui_origin:=false
	var events:=[]
	func event(op:String,data:Array)->void:events.append([op,data])


func check(ok:bool,why:String)->bool:
	if not ok:
		errors+=1
		push_error(why)
	return ok


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://track-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var source:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--door="):source=arg.trim_prefix("--door=")
	check(not Track.valid("d",[0,false,false,0,0,INF,0,true,false]),"Invalid direction")
	check(not Track.valid("dive",["key",KEY_F5]),"Reject global keys")
	check(not Track.valid("dive",["card","death"]),"Death may not be requested by command")
	check(not Track.valid("dive",["drop"]),"Malformed inventory action")
	Game.new_game("story",42)
	Game.go("base")
	if check(Game.start_dive(),"Enter real continuous story cave"):_run(false)
	if not source.is_empty():
		var path:=ProjectSettings.globalize_path(Game.storage._path(2))
		if check(DirAccess.copy_absolute(source,path)==OK and Game.read_slot(2) and not Game.storage.recovered,"Load original gate"):_run(true)
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("DIVE TRACK · ",ticks," paired steps · ",errors," failures")
	get_tree().quit(int(errors>0))


func _mount()->Control:
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	d.pad=Dive.Pad.new()
	add_child(d)
	d.set_physics_process(false)
	return d


func _key(d,k:int)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=k
	d._unhandled_input(e)


func _surface(d,i:int,sink:Sink)->void:
	match i:
		0:_key(d,KEY_Q)
		25:_key(d,KEY_V)
		47:d.use_supply("air")
		90:_key(d,KEY_3)
		130:d.reload_weapon()
		150:
			d.show_card("pack")
			if not Game.s.bag.is_empty():d.drop_one(Game.s.bag.keys()[0],false)
			d.handle_back()
			d.collect_cache()
		180:
			var before:=sink.events.size()
			sink.ui_origin=true
			d.toggle_card("map")
			d.handle_back()
			sink.ui_origin=false
			check(before==sink.events.size(),"UI does not echo nested gameplay commands")
		204:d.jet_tap()
		220:_key(d,KEY_SPACE)
		243:_key(d,KEY_E)
		264:d.swap_weapon()
		360:
			var e:=InputEventMouseButton.new()
			e.position=Vector2(745,413)
			e.button_index=MOUSE_BUTTON_LEFT
			e.pressed=true
			d._input(e)
			d._unhandled_input(e)
			e.pressed=false
			d._input(e)
		384:
			var e:=InputEventMouseMotion.new()
			e.position=Vector2(740,338)
			d._input(e)
			d._unhandled_input(e)
		764:_key(d,KEY_TAB)
		780:d.interact_life()
	if not d.card.is_empty():d.handle_back()
	d.jet_held=i in range(470,485)
	if i>=500 and i<572:
		d.pad.jet=i<514
		d.pad.aim=Vector2(1,-.4)
		d.pad.shoot=true
		d._physics_process(DT)
		return
	d.pad.clear()
	var down:=i<195 or (i>=580 and i<945)
	var aim:=Vector2.DOWN if down else Vector2.ZERO
	var shot:=Vector2.from_angle(i*.04) if i>248 and i<361 else Vector2.ZERO
	d.advance(DT,1 if i>=420 and i<432 else 0,down,i>=945,aim,shot,false)


func _mark(d)->Array:
	var m:Dictionary=d.fauna.guardian
	return [d.actor,d.vel,d.depth,d.facing,d.aim,d.jet_fuel,d.grounded,d.climbing,d.suspended,d.firing,
		d.drill_cell,d.drill_part,d.hp,d.oxygen,d.elapsed,d.strike_cooldown,d.rope.length,d.card,d.finished,
		Game.s.weapon,Game.s.bag.hash(),Game.s.consumables.hash(),Game.s.magazines.hash(),d.projectiles.modes.hash(),
		d.fauna.mobs.size(),m.get("p"),m.get("state"),m.get("hp"),m.get("timer"),m.get("fired"),m.get("hunt_move")]


func _run(gate:bool)->void:
	var start:Dictionary=Game.s.duplicate(true)
	var sink:=Sink.new()
	var d=_mount()
	Game.replay_sink=sink
	var marks:=[]
	var initial:int=d.fauna.guardian.hp
	var count:=720 if gate else 1200
	for i in count:
		if gate:Pilot.run(d,DT)
		else:_surface(d,i,sink)
		marks.append(_mark(d))
		if not check(d.hp>0 and d.card.is_empty(),"Pilot survives frame "+str(i)):break
	if gate:check(d.fauna.boss_active and d.fauna.guardian.hp<initial,"Real guardian hits")
	if not gate:
		d.show_card("return")
		d.start_recall()
		for i in 80:
			if d.finished:break
			d._physics_process(DT)
			marks.append(_mark(d))
		check(d.finished,"Reel the last metres and return")
	Game.replay_sink=null
	d.pad.free()
	d.free()
	var payload:=Codec.new().encode({"start":start,"events":sink.events})
	var replay:=Codec.new().decode(payload)
	if not check(not replay.is_empty(),"Portable tape round trip"):return
	Game.s=replay.start
	Game.replay_playing=true
	d=_mount()
	d.process_mode=Node.PROCESS_MODE_DISABLED
	var frame:=0
	var actions:=0
	for rec in replay.events:
		var params:Array=rec[1]
		if not check(Track.valid(rec[0],params),"Legal event "+str(rec)):break
		d.pad.jet=true
		d.pad.move=Vector2.LEFT
		d.pad.shoot=true
		match rec[0]:
			"d":Track.step(d,params)
			"recall":Track.recall(d)
			"dive":
				actions+=1
				check(Track.command(d,params),"Discrete operation")
				continue
		var actual:=_mark(d)
		if not check(frame<marks.size() and actual==marks[frame],"Playback drift at %d "%frame+str(actual)):
			if frame<marks.size():print("EXPECTED ",marks[frame])
			break
		frame+=1
		ticks+=1
	check(frame==marks.size(),"All recording ticks replayed")
	print("PAIRED ","gate" if gate else "launch"," ",frame," steps / ",actions," actions · ",payload.size()," bytes")
	d.pad.free()
	d.free()
	Game.replay_playing=false
