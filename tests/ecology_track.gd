extends Node
## Replay reels from ordinary continental descents. Only the starting kit,
## shaft and socket loadout are selected. Every hit, drop, terrain change
## and defence check goes through the live expedition.
const Dive=preload("res://game/world/expedition.gd")
const Track=preload("res://game/replay/dive_track.gd")
const Tape=preload("res://game/replay/tape.gd")
const A=Dive.Arsenal
const DT:=1./60.
const SHAFT:={26:-20,48:-40,58:40,72:80,92:-60,115:-80}
const BEDS:={48:0,72:1,115:2}
const REEL:=[
	[26,"blade",3,"ember","storm",3,"镜钳岩蟹  ·  热能刃近身连雷"],
	[48,"pulse",3,"storm","frost",3,"月白蚌  ·  脉冲与激光球"],
	[58,"scatter",3,"ember","echo",3,"逐金鼹王  ·  霰星铳与爆星榴弹"],
	[72,"pulse",3,"ember","vine",0,"毒沼琥珀  ·  无防毒面具"],
	[72,"pulse",3,"ember","vine",3,"毒沼琥珀  ·  三级面具"],
	[92,"arc",3,"storm","ember",3,"焚脉傀儡  ·  引雷器与流光鞭"],
	[115,"lance",3,"frost","rift",3,"焰心果  ·  贯星矛与穿甲钉"],
]
var tape:=Tape.new()
var path:=""
var errors:=0
var only:=""
var d
var trace:=false
var total:=0


class Sink:
	var events:=[]
	var ticks:=0
	var last:=[]
	var ui_origin:=false
	func event(op:String,data:Array)->void:
		if op!="d" or data!=last:events.append([ticks,op,data])
		last=data if op=="d" else []
		if op=="d" or op=="recall":ticks+=1


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://ecology-%s"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var verify:=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):path=arg.trim_prefix("--out=")
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
		if arg=="--trace":trace=true
		if arg=="--verify":verify=true
	if path.is_empty():path=ProjectSettings.globalize_path("user://ecology.akrep")
	if verify:
		_read()
	elif check(tape.create(path,"武器与生态  ·  井下实战",42),tape.error):
		for i in REEL.size():
			if _include(i):_record(i)
		check(tape.finish(),tape.error)
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("ECOLOGY TRACK · ",total," ticks | ",errors," failures")
	get_tree().quit(int(errors>0))


func check(ok:bool,why:String)->bool:
	if not ok:
		errors+=1
		push_error(why)
	return ok


func _include(i:int)->bool:
	return only.is_empty() or str(i+1) in only.split(",")


func _mount()->void:
	if is_instance_valid(d):d.free()
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	check(d.combat_tuning.is_empty() and d.cave.continental and d.actor==d.rope.anchor,"Real mainland winch")


func _start(kit:Array)->Dictionary:
	Game.new_game("story",42)
	Game.go("base")
	Game.s.site_x=SHAFT[kit[0]]
	Game.s.protection={"bit":8,"jet":3,"lamp":3,"mask":kit[5],"rod":3,"shell":3}
	for key in Game.s.gear:Game.s.gear[key]=4
	check(A.fit(Game.s,kit[1],["ward","overdrive"],kit[2]),"Fit weapon")
	A.Gems.fixture(Game.s,kit[1],[kit[3],kit[4]])
	if kit[1] in ["scatter","lance"]:A.Magazines.grant(Game.s,kit[1],24)
	check(A.valid(Game.s) and Game.start_dive(),"Loadout and transition")
	# Freeze the same plain state as a save slot, including its key order.
	Game.s=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	var state:Dictionary=Game.s.duplicate(true)
	_mount()
	return state


func _mark()->int:
	return hash([d.actor,d.vel,d.depth,d.aim,d.hp,d.oxygen,d.jet_fuel,d.elapsed,d.strike_cooldown,d.firing,
		d.drill_part,d.drill_cell,d.exposure,d.ambience.corrosion,d.projectiles.flights.size(),d.projectiles.cord.size(),
		d.fauna.mobs.size(),Game.s.weapon,Game.s.gems.hits.hash(),Game.s.magazines.hash(),Game.s.bag.hash()])


func _press(k:int)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	d._unhandled_input(e)


func _shaft()->void:
	var ray:Vector2=d.fauna.assist(Vector2.ZERO) if d.fauna.combat else Vector2.ZERO
	var dig:=Vector2.DOWN if ray.is_zero_approx() else Vector2.ZERO
	d.advance(DT,0,true,false,dig,ray)


func _duel(unit:Dictionary,clock:int)->void:
	var at:Vector2=unit.p-Vector2(0,4)
	var delta:Vector2=at-d.actor
	var visible:bool=d.fauna._target_visible(unit,at)
	var melee:bool=Game.s.weapon=="blade"
	var distance:=19. if melee else (40. if Game.s.weapon=="scatter" else 66.)
	var dx:=signi(roundi(delta.x)) if absf(delta.x)>(distance if visible else 8.) else 0
	if unit.has("snare"):dx=1 if delta.x>=0. else -1
	var jump:bool=unit.state=="charge" and unit.pattern=="breaker" or d.exposure=="lava"
	var pull:bool=jump and delta.y<51.
	var aim:=delta.normalized()
	if not visible and d.grounded and delta.y< -12 and d.find_tile(aim)==d.NONE:_press(KEY_SPACE)
	if visible and Game.s.weapon=="arc" and d.projectiles.modes.has("arc"):
		aim=aim.rotated(sin(clock*.14)*.23)
	d.advance(DT,dx,not jump and delta.y>22,pull,Vector2.ZERO if visible else aim,aim if visible else Vector2.ZERO)


func _bed(goal:int)->bool:
	var bed:Vector2i=d.harvest.beds[BEDS[goal]]
	var offset:Vector2=d.center_of(bed)-d.actor
	if offset.length()<=35 and d.interact_bed(bed):return true
	if d.actor.y<d.TILE*(goal-2.5):
		_shaft()
	else:
		var dx:=signi(roundi(offset.x)) if absf(offset.x)>12 else 0
		d.advance(DT,dx,false,offset.y< -20,Vector2(dx,0))
	return false


func _record(index:int)->void:
	var kit:Array=REEL[index]
	var goal:int=kit[0]
	var gun:String=kit[1]
	var start:=_start(kit)
	var elite:Dictionary={}
	for m in d.fauna.mobs:
		if m.elite==goal:elite=m
	var sink:=Sink.new()
	Game.replay_sink=sink
	var marks:=[]
	var shots:=[0,0]
	var proc:=0
	var wet:=0
	var damage:=0.
	var toggled:=false
	var done:=-1
	var low:float=d.hp
	var empty:=0
	var previous_depth:=0
	for i in 2700:
		if d.hp<=0 or d.finished or not d.card.is_empty():break
		if d.depth>previous_depth:previous_depth=d.depth
		if done<0 and not elite.is_empty() and elite.hp<=0:done=i
		if done>=0 and i>=done+80:break
		if trace and i%120==0:print("STEP ",index+1," t ",i/60.," at ",d.actor," hp ",d.hp," elite ",elite.get("hp",-1)," shots ",shots," liquid ",d.exposure)
		if gun in A.MODES and not toggled and (shots[0]>=2 or (goal==48 and shots[0]>=1) or d.depth>=goal-5):
			_press(KEY_V)
			toggled=true
		if d.hp<d.hp_max*.32 and Game.s.consumables.med>0:d.use_supply("med")
		var before:float=d.hp
		var old:float=d.firing
		if done>=0:
			if goal==48 and i-done<47:
				# Sweep the return passage with the alternate trigger.
				var bearing:=Vector2.UP.rotated(sin((i-done)*.078)*.65)
				d.advance(DT,0,false,false,Vector2.ZERO,bearing)
			else:d.advance(DT)
		elif goal in BEDS:
			if _bed(goal):
				done=i
				d.advance(DT)
		elif d.depth>=goal-3:
			_duel(elite,i)
		else:
			_shaft()
		if d.firing>old:shots[int(toggled)]+=1
		if d.ambience.poisoned:wet+=1
		if d.ambience.corrosion>0:damage+=maxf(0.,before-d.hp)
		if gun in A.Magazines.FEEDS and Game.s.magazines[gun].wait>0.:empty+=1
		for e in d.view._effects:
			if e.kind=="gem" and e.age<=DT+.00001:proc+=1
		low=minf(low,d.hp)
		marks.append(_mark())
	Game.replay_sink=null
	var record:={"title":kit[6],"phase":"dive","state":start,"ticks":sink.ticks,"events":sink.events,"extra":{"checks":marks}}
	print("TAKE ",index+1," ",kit[6]," ",JSON.stringify({"steps":sink.ticks,"depth":previous_depth,"low":low,
		"changes":sink.events.size(),"shots":shots,"procs":proc,"poison":wet,"loss":damage,"reload":empty,
		"elite_hp":elite.get("hp",-1),"haul":Game.s.bag,"done":done}))
	check(sink.ticks==marks.size(),"Input tick count")
	check(done>=0 and d.hp>0,"Survive and complete "+kit[6])
	check(shots[0]>0 and (goal not in [48,58,92] or shots[1]>0),"Visible discharges in both modes")
	check(proc>0,"Registered a socket trigger")
	if goal==72:
		check(wet>60 and (damage>0.)==(kit[5]==0),"Mask prevents corrosion over the same route")
	if goal in BEDS:
		var item:String=d.harvest.IDS[BEDS[goal]]
		check((Game.count(item,true)>0)==(kit[5]>0),"Real harvest follows equipment")
	if gun in ["arc","lance"]:check(empty>0,"Automatic reload seen")
	check(tape.append(record),tape.error)
	total+=sink.ticks
	d.free()


func _read()->void:
	if not check(tape.open(path),tape.error):return
	Game.replay_playing=true
	for i in tape.info.parts.size():
		if not _include(i):continue
		var part:Dictionary=tape.get_part(i)
		if not check(not part.is_empty(),tape.error):break
		Game.s=part.state
		_mount()
		d.process_mode=Node.PROCESS_MODE_DISABLED
		var pos:=0
		var hold:=[]
		for frame in part.ticks:
			while pos<part.events.size() and part.events[pos][0]==frame:
				var event:Array=part.events[pos]
				if not check(Track.valid(event[1],event[2]),"Valid replay event"):return
				if event[1]=="d":hold=event[2]
				else:check(Track.command(d,event[2]),"Recorded operation")
				pos+=1
			Track.step(d,hold)
			if not check(_mark()==part.extra.checks[frame],"State drift in %s tick %d"%[part.title,frame]):break
			total+=1
		print("REPLAY ",i+1," ",part.title," ticks ",part.ticks," hp ",d.hp)
		d.free()
	Game.replay_playing=false
	tape.close()
