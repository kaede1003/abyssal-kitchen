extends "res://tests/depth_events.gd"
## Run proper 60 Hz gate fights from isolated full-life arrival slots. The
## optional film only samples the laser turn and the end of the recovery.
const Laser=preload("res://game/world/warden_laser.gd")
const Auto=preload("res://tests/hunt_inputs.gd")
var entries:="res://artifacts/combat/entries"
var display:=false
var reload_test:=false
var samples:=0


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Game.storage.folder="user://zenith-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--entries="):entries=arg.trim_prefix("--entries=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
			display=true
		if arg=="--reload":reload_test=true
	for no in [13,16]:
		for dodge in [false,true]:
			await _act(no,dodge)
			if is_instance_valid(d):d.free()
	await Sound.shutdown()
	print("LASER STAGE · ",checks," checks | ",failures," failed | ",samples," frames")
	get_tree().quit(int(failures>0))


func _checkpoint()->void:
	var before:Dictionary=d.fauna.guardian.duplicate(true)
	d.sync_save()
	if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Read laser save"):return
	d.free()
	mount()
	var m:Dictionary=d.fauna.guardian
	check(m.has("laser") and m.state==before.state and is_equal_approx(m.timer,before.timer),"Restore the live countdown")
	check(m.grazed==before.grazed and m.fired==before.fired and m.lanes.size()==before.lanes.size(),"Restore paid contacts")
	for i in m.lanes.size():
		var a:Dictionary=m.lanes[i]
		var old:Dictionary=before.lanes[i]
		check(is_equal_approx(a.x,old.x) and is_equal_approx(a.v,old.v) and is_equal_approx(a.delay,old.delay),"Restore clipped shaft")


func _act(no:int,dodge:bool)->void:
	Sound.set_levels(0,0,0)
	var id:="B%03d"%no
	var door:=ProjectSettings.globalize_path(entries.path_join(id).path_join("entry.sav"))
	var dest:=ProjectSettings.globalize_path(Game.storage._path(2))
	if not check(DirAccess.copy_absolute(door,dest)==OK,"Copy full gate entry "+id):return
	if not check(Game.read_slot(2) and not Game.storage.recovered,"Load gate entry "+id):return
	mount()
	var m:Dictionary=d.fauna.guardian
	if not check(m.hp==m.total and m.warden==id,"Original pool "+id):return
	for tick in 1500:
		if m.has("laser") or d.hp<=0 or d.recovering:break
		Auto.run(d,DT)
	if not check(m.has("laser"),"Scheduled "+id+" after "+str(m.round)+" rounds"):return
	var aim:Vector2=m.target
	var hp:float=d.hp
	var recorded:=false
	var fired:=0
	var touched:=false
	var remaining:=0
	var air:=false
	var flash:=false
	var stage_id:=id+("_evade" if dodge else "_stay")
	print("BEGIN ",stage_id," frame ",samples," round ",m.round," turn ",m.hunt_turn," pilot ",d.actor," relative ",d.actor-d.fauna.wyrm.origin," velocity ",d.vel," enemy ",m.p," HP ",hp," lanes ",m.lanes.size())
	Sound.set_levels(.94,.24,.95)
	var sign_x:=1 if aim.x<d.fauna.wyrm.origin.x else -1
	for tick in 265:
		if d.hp<=0 or d.recovering:break
		if m.has("laser"):
			var age:=Laser.clock(m,m.lanes[0])
			if reload_test and not recorded and age>-.32:
				_checkpoint()
				m=d.fauna.guardian
				recorded=true
			if m.fired!=fired:
				fired=m.fired
				print("FLASH ",stage_id," frame ",samples," bits ",fired," pilot ",d.actor-aim," HP ",d.hp," hit ",m.grazed)
			if m.grazed:touched=true
			if age<0.:check(d.hp==hp and not touched,"Thin shaft harmless "+stage_id)
			if reload_test and not flash and age>.064:
				_checkpoint()
				m=d.fauna.guardian
				flash=true
		else:
			remaining+=1
			if remaining>=20:break
		if display:
			d.view.queue_redraw()
			d.hud.queue_redraw()
			await RenderingServer.frame_post_draw
			if m.has("laser"):
				var age:=Laser.clock(m,m.lanes[0])
				if absf(age+.24)<DT*.5 or absf(age-.067)<DT*.5 or absf(age-.49)<DT*.5:
					var path:=stage_id+("_thin" if age<0. else ("_thick" if age<.25 else "_late"))+".png"
					check(get_viewport().get_texture().get_image().save_png(shots.path_join(path))==OK,"Screenshot")
		samples+=1
		var move:=0
		if dodge and m.has("laser"):
			var x:float=d.actor.x-aim.x
			if absf(x)<21. and not air:
				move=sign_x
			else:
				air=true
		d.advance(DT,move)
	check(fired>0 and not m.has("laser"),"Laser completed "+stage_id)
	check(touched!=dodge and (d.hp==hp if dodge else d.hp<hp),"Live contact "+stage_id)
	print("END ",stage_id," hit ",touched," HP ",hp," -> ",d.hp," drift ",d.actor-aim)
