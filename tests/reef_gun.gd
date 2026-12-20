extends Node
## Only initial placement, equipment and HP are fixtures. The trial runs
## the production discharge, sight, collision, knockback and loot paths.
## --csv=/absolute/formations.csv exports the one-second controls.
## --motion=/absolute/mobile.csv also runs nine live checks at 60 Hz.
const Trial=preload("res://tests/combat_lab/trial.gd")
const Gun=preload("res://game/world/reef_gun.gd")
const Reef=preload("res://game/world/reef.gd")
const SETS:=[Vector2i(-1,-1),Vector2i(0,-1),Vector2i(1,-1),Vector2i(-1,0),
	Vector2i(-1,1),Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1)]
var failures:=0
var checks:=0
var shots:=""
var rows:=PackedStringArray(["level,core,circuit,method,shots,primary,extra,contacts"])


class SignalProbe extends RefCounted:
	var task:={}
	var seen:=[]
	func on_shot(_d,direction:Vector2,travel:float)->void:
		seen.append([direction,travel])


func _check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("Tide: "+why)


func _arena(parts:Vector2i,overrides:Dictionary={})->Trial:
	var opts:={"pilot":"manual","seconds":2,"target":"bat","weapon":"pulse","level":3,
		"still":true,"health":900,"count":5,"distance":3.5}
	opts.merge(overrides,true)
	var trial:=Trial.new()
	trial.configure(opts,true)
	add_child(trial)
	if parts!=Reef.EMPTY:Game.s.reef_arm={"built":15,"core":parts.x,"circuit":parts.y}
	var lead:=trial.start_at+Vector2(72,-54)
	var axis:=trial.start_at.direction_to(lead)
	var right:=Vector2(-axis.y,axis.x)
	var positions:=[Vector2.ZERO,Vector2(39,0),Vector2(0,42),Vector2(42,-36),Vector2(42,32)]
	for i in trial.meter.mobs.size():
		var m:Dictionary=trial.meter.mobs[i]
		var at:Vector2=lead+positions[i].x*axis+positions[i].y*right
		m.p=at
		m.home=at
		m.target=at
	return trial


func _fire(d:Trial)->void:
	d.step({"shot":d.actor.direction_to(d.foe.p)})


func _photo(d:Trial,name:String)->void:
	if shots.is_empty():return
	d.view.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_check(get_viewport().get_texture().get_image().save_png(shots.path_join(name+".png"))==OK,"Image "+name)


func _compare(level:int)->void:
	var primary:=0
	var rays:=[]
	var shots_taken:=0
	for i in SETS.size():
		var parts:Vector2i=SETS[i]
		var d:=_arena(parts,{"level":level})
		_fire(d)
		if i==0:primary=d.meter.dealt
		var fx:Array=d.reef.gun.flares
		_check(primary>0 and d.foe.total-d.foe.hp==primary,"Original target HP")
		_check(fx.size()==mini(i,1),"One trigger per damaging volley")
		if not fx.is_empty():
			var e:Dictionary=fx[0]
			_check(e.mode==i-1 and e.lines.size()/2==[0,1,1,1,1,2,2,2][i-1],"Shape "+Gun.title(parts))
			_check(e.loss==d.meter.dealt-primary and e.loss<=Gun.CAP,"Measured damage matches visible contacts")
		if i==1:_check(d.foe.cool>0.,"Soft algae delays the next windup")
		for event in d.timeline:
			if event.event=="rays":
				if i==0:rays=event.points
				else:_check(event.points==rays,"Mechanism reach unchanged")
		for frame in range(1,60):
			_fire(d)
			if frame==6 and level==3:await _photo(d,"tide-"+str(i))
		if i==0:shots_taken=d.meter.shots
		var extra:=d.meter.dealt-shots_taken*primary
		_check(d.meter.shots==shots_taken and d.meter.landed==shots_taken,"No bonus trigger pulls")
		_check(d.initial_target-d.remaining()==d.meter.dealt,"Every point is real HP")
		_check(extra>=0 and extra<=shots_taken*mini(Gun.CAP,primary/2),"Bound on all after-hits")
		_check(d.meter.contacts<=shots_taken*3,"No recursive contacts")
		var row:="%d,%d,%d,%s,%d,%d,%d,%d"%[level,parts.x,parts.y,Gun.title(parts),d.meter.shots,shots_taken*primary,extra,d.meter.contacts]
		print("TIDE_GUN ",row)
		rows.append(row)
		d.free()


func _safety()->void:
	for mode in ["miss","cover","range","wall","fog","narrow","alternate","other"]:
		var opts:={"count":2}
		if mode=="cover":opts.cover=true
		if mode=="alternate":opts.alternate=true
		if mode=="other":opts.weapon="lance"
		if mode in ["range","narrow"]:opts.tuning={"reach":70. if mode=="range" else 100.}
		var d:=_arena(Vector2i(1,1),opts)
		var target:Dictionary=d.meter.mobs[1]
		var axis:=d.actor.direction_to(d.foe.p)
		if mode=="wall" or mode=="cover":
			var cell:=d.tile_at(d.foe.p+axis*(23. if mode=="wall" else -28.))
			for j in 8:d.cave._put(cell.x,d.room.y-j,"bedrock")
		if mode=="fog":
			var hidden:=d.tile_at(target.p)
			d.sight.visible[hidden.y*d.cave.width+hidden.x+d.cave.half_width]=0
		if mode=="alternate":
			_fire(d)
			for frame in 45:d.step()
		else:d.meter.attack(Vector2.LEFT if mode=="miss" else axis,true,false)
		if mode in ["miss","range","cover"]:
			_check(d.meter.dealt==0 and d.reef.gun.flares.is_empty(),"No hit through "+mode)
		elif mode in ["wall","fog","narrow"]:
			_check(d.meter.dealt>0 and target.hp==target.total,"No secondary through "+mode)
		else:_check(d.reef.gun.flares.is_empty(),"No trigger on "+mode)
		d.free()
	var lethal:=_arena(Vector2i(1,1),{"health":5,"level":4})
	_fire(lethal)
	_check(lethal.meter.kills==3 and lethal.meter.dealt==15 and lethal.fauna.mobs.size()==2,"Three distinct kills, no double death")
	lethal.free()
	var cap:=_arena(Vector2i(1,0),{"tuning":{"power":275},"health":10000})
	for i in 6:cap.meter.attack(cap.actor.direction_to(cap.foe.p),true,false)
	_check(cap.meter.dealt==6*(275+Gun.CAP) and cap.reef.gun.flares.size()==Gun.MAX_FX,"Bounded damage and visuals at extreme power")
	cap.reef.gun.tick(cap,.43)
	_check(cap.reef.gun.flares.is_empty(),"No lingering effect")
	cap.free()


func _coupling()->void:
	for i in [1,4,5,6]:
		var d:=_arena(SETS[i])
		var axis:=d.actor.direction_to(d.foe.p)
		var side:Dictionary=d.meter.mobs[2]
		d.meter.attack(axis,true,false)
		match i:
			1:_check(d.foe.vel.length()<5. and d.foe.cool>0.,"Tangle damps knockback")
			4:_check(d.foe.vel.dot(axis)>90.,"Resonance pushes away")
			5:_check(side.vel.dot(side.p.direction_to(d.foe.p))>90.,"Net draws in a flanking enemy")
			6:_check(side.cool>0. and d.meter.mobs[1].cool>0.,"Two neighbors slowed")
		d.free()
	var d:=_arena(Vector2i(1,1),{"gems":["frost","storm"],"parts":["siphon"],"hp_pct":40})
	var probe:=SignalProbe.new()
	d.reef.parts[99]=probe
	var before:=d.hp
	d.meter.attack(d.actor.direction_to(d.foe.p),true,false)
	_check(probe.seen.size()==1 and is_equal_approx(probe.seen[0][1],82.),"A single mechanism signal ends at the original collider")
	_check(d.gem_procs==1 and is_equal_approx(d.hp-before,d.weapon_stats().heal),"No second gem or siphon trigger")
	d.free()


func _motion(path:String)->void:
	var table:=PackedStringArray(["seed,level,method,frames,shots,landed,hp_removed,kills,hp_taken"])
	for parts:Vector2i in SETS:
		var d:=_arena(parts,{"still":false,"armor":4,"seconds":4,"health":54})
		while d.outcome.is_empty():
			d.step({"shot":d.meter.assist(Vector2.RIGHT),"assist":true})
		var m:=d.meter
		_check(m.dealt==d.initial_target-d.remaining() and m.kills==5-d.meter.mobs.size(),"Moving target ledger")
		var row:="42,3,%s,%d,%d,%d,%d,%d,%d"%[Gun.title(parts),d.frame,m.shots,m.landed,m.dealt,m.kills,roundi(d.taken)]
		table.append(row)
		print("TIDE_MOBILE ",row)
		d.free()
	_write(path,table)


func _write(path:String,lines:PackedStringArray)->void:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string("\uFEFF"+"\n".join(lines)+"\n")
	file.close()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var out:=""
	var motion:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--csv="):out=arg.trim_prefix("--csv=")
		if arg.begins_with("--motion="):motion=arg.trim_prefix("--motion=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	for lv in [1,3,4]:await _compare(lv)
	_safety()
	_coupling()
	if not out.is_empty():_write(out,rows)
	if not motion.is_empty():_motion(motion)
	await Sound.shutdown()
	print("REEF_GUN · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
