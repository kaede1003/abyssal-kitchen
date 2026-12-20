extends "res://tests/depth_events.gd"
## Equipment and the previous leg's choice are fixtures. Both deliveries
## use one actual surface descent and exercise the normal chapter handoff.
const Driver=preload("res://tests/tow_run_inputs.gd")
const Convoy=preload("res://game/world/convoy.gd")
var seed_id:=0
var timed:=false
var sides:=false


func _save()->bool:
	d.sync_save()
	var current:Dictionary=d.convoy.part.task.duplicate(true)
	if not check(Convoy.valid(Game.s),"Save legal"):return false
	for delta in [{"phase":99},{"lift":-4},{"west":0},{"cargo":1-current.cargo},{"call":8},{"speed":800},{"dock":9},{"stress":1.5}]:
		var s:=Game.s.duplicate()
		s.dive=Game.s.dive.duplicate()
		s.dive.convoy={"leg":1,"task":current.merged(delta,true)}
		check(not Convoy.valid(s),"Reject invalid state "+str(delta))
	if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Write/read progress"):return false
	d.free()
	mount()
	var restored:Dictionary=d.convoy.part.task
	for key in current:
		if current[key] is float:check(is_equal_approx(restored[key],current[key]),"Restore "+key)
		else:check(restored[key]==current[key],"Restore "+key)
	return true


func _descend()->bool:
	Game.new_game("endless" if seed_id else "story",seed_id)
	Game.go("base")
	Game.s.repaired=2
	Game.s.protection={"bit":7,"lamp":3,"rod":3,"mask":3,"shell":3}
	for id in Game.s.gear:Game.s.gear[id]=4
	Expedition.Arsenal.fit(Game.s,"pulse",[],3)
	Game.s.world.atlas.chapters={}
	for i in [5,6]:
		Game.s.world.atlas.chapters[str(i)]={"day":1,"choice":0}
		Game.Keepsakes.learn(Game.s,i,0)
	Game.s.world.atlas.convoy={"map":0,"rail":0,"steps":[0]}
	var site:Dictionary=Convoy.manifest(Game.s)[1]
	if not check(Game.move_district(site.port),"Move to dock"):return false
	Game.s.site_x=site.x
	if not check(Game.start_dive(),"Launch"):return false
	mount()
	var p:Vector2=d.convoy.part.anchor
	check(not d.convoy.use(d,p) and d.convoy.tip(d,p)=="","Station inaccessible through fog")
	for i in 5100:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if not d.cave.solid(site.x,site.y) and d.actor.distance_to(p)<15:break
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for m in d.fauna.mobs:
				if m.kind!="boss" and m.wake and m.p.distance_to(d.actor)<36 and d.fauna._target_visible(m,m.p):
					shot=d.actor.direction_to(m.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
	print("ARRIVE ",d.actor," ",d.hp," ",d.elapsed)
	if not check(d.hp>0 and d.actor.distance_to(p)<15.,"Reach dock from winch"):return false
	d.sync_save()
	return check(Game.storage.write(2,Game.s,true),"Persist arrival")


func _test(cargo:int,choice:int)->void:
	if not check(Game.read_slot(2),"Replay arrival"):return
	# A different manifest from the first leg enters exactly the same shaft.
	Game.s.world.atlas.convoy.steps[0]=cargo
	mount()
	var site:Dictionary=Convoy.manifest(Game.s)[1]
	var start:float=d.elapsed
	var rig=d.convoy.part
	check(d.convoy.tip(d,rig.anchor).contains(site.title),"Anchor hint")
	check(not d.convoy.use(d,rig.anchor+Vector2.RIGHT*35),"Reject remote click")
	key(KEY_E)
	if not check(rig.live(),"Mounted"):return
	print("START ",cargo," ",choice," ",rig.task)
	if not timed:
		if cargo==0:
			for j in 120:
				if rig.task.hold:break
				d.advance(DT,0,false,true)
			check(rig.task.hold and rig.task.phase==rig.HOIST,"Rapid lift slips the clutch")
		else:
			d.advance(DT,0,false,true)
			check(rig.task.hold and rig.task.lift==0.,"Calm the animal before pulling")
		if not _save():return
		rig=d.convoy.part
	var passed:={}
	var saved:=false
	for i in 1800:
		if d.hp<=0 or not d.card.is_empty() or d.convoy.stage!=1:break
		var phase:int=rig.task.phase
		if not passed.has(phase):
			passed[phase]=i
			if not shots.is_empty():await photo("tow-%d-%d"%[cargo,phase])
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if not saved and phase==rig.CROSS and absf(rig.task.x)>14.:
			saved=true
			if not shots.is_empty():await photo("tow-%d-flight"%cargo)
			if not timed:
				if not _save():return
				rig=d.convoy.part
		if trace and i%45==0:print("TOW ",i," ",phase," ",d.actor-rig.anchor," ",rig.load_at()-rig.anchor," stress ",rig.task.stress," hold ",rig.task.hold," v ",rig.task.speed," jet ",d.jet_fuel," hp ",d.hp," cut ",d.drill_cell," block ",rig.blocked(d,1 if choice else -1))
		Driver.step(d,site,choice)
	if not check(d.hp>0 and d.convoy.stage==2,"Deliver "+str([cargo,choice,rig.task,d.actor])):return
	check(saved and passed.size()==3,"All phases")
	check(Game.s.world.atlas.convoy.steps==[cargo,choice],"Correct receipt")
	check(absf(d.actor.x-rig.anchor.x)<=8.,"Leave in shaft")
	d.sync_save()
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Persist successful handoff")
	print("TOW RESULT ",seed_id," ",cargo," ",choice," ",passed," ",snappedf(d.elapsed-start,.001)," ",roundi(d.hp)," ",roundi(d.oxygen))


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://tow-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--timed":timed=true
		if arg=="--both-sides":sides=true
		if arg.begins_with("--seed="):seed_id=arg.trim_prefix("--seed=").to_int()
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	if _descend():
		for cargo in 2:
			for choice in ([cargo,1-cargo] if sides else [cargo]):
				if is_instance_valid(d):d.free()
				await _test(cargo,choice)
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("TOW · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
