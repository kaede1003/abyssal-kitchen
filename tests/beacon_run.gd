extends "res://tests/vault_chapter.gd"
## Actual rig, map history, fog of war, shots and transfer to the next leg.
const Run=preload("res://tests/beacon_run_inputs.gd")
const Convoy=preload("res://game/world/convoy.gd")
var cross:=false


func resume()->void:
	d.sync_save()
	var record:Dictionary=d.convoy.packed()
	check(Convoy.valid(Game.s),"Savable signal")
	var bad:Dictionary=Game.s.duplicate(true)
	bad.dive.convoy.task.arm=150
	check(not Convoy.valid(bad),"Reject impossible tower")
	bad=Game.s.duplicate(true)
	bad.dive.convoy.task.lock=true
	bad.dive.convoy.task.bend=false
	check(not Convoy.valid(bad),"Cannot catch light without a prism")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Read stage in slot")
	d.free()
	mount()
	var restored:Dictionary=d.convoy.packed()
	check(record.leg==restored.leg and record.task.size()==restored.task.size(),"Stay on the same beam")
	for field in record.task:
		if field=="charge":check(is_equal_approx(record.task.charge,restored.task.charge),"Restore progress")
		else:check(record.task[field]==restored.task[field],"Restore "+field)


func route(index:int)->void:
	Game.new_game("story" if not planet_id else "endless",planet_id if planet_id else 42)
	Game.go("base")
	Game.s.repaired=3 if planet_id else 2
	Game.s.protection={"bit":7,"lamp":3,"rod":3,"shell":3,"mask":3}
	for id in Game.s.gear:Game.s.gear[id]=4
	Expedition.Arsenal.fit(Game.s,"pulse",[],3)
	if not planet_id:
		Game.s.world.atlas.chapters={}
		for n in [5,6]:
			Game.s.world.atlas.chapters[str(n)]={"day":1,"choice":index}
			Game.Keepsakes.learn(Game.s,n,index)
	var item:Dictionary=Convoy.manifest(Game.s)[0]
	var cargo:=1-index if cross else index
	if not check(Game.move_district(item.port),"Move after second hull repair"):return
	Game.s.site_x=item.x
	if not check(Game.start_dive(),"Lower the winch"):return
	mount()
	if not check(d.convoy.stage==0 and d.convoy.part!=null,"Beacon available after chapter"):return
	var b=d.convoy.part
	if not await descend(b):
		d.free()
		return
	var start:float=d.elapsed
	var rolled:=false
	var mark:=""
	check(b.chart()==(item.map==0),"Recorded chart or salvaged mirror")
	for i in 1700:
		if d.convoy.stage!=0 or d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<26 and Game.s.consumables.air>0:key(KEY_2)
		if trace and i%20==0:print("TRACE ",i," ",d.actor-b.anchor," vel ",d.vel," jet ",snappedf(d.jet_fuel,.01)," dig ",d.drill_cell," hit ",d._drill_material," ",d.exposure," hp ",d.hp," ",b.task)
		var keyframe:="start"
		if b.ready(d):keyframe="return"
		elif b.task.lock:keyframe="lock"
		elif b.task.bend:keyframe="bend"
		if mark!=keyframe:
			if not shots.is_empty():await photo("beacon"+str(item.map)+"_"+keyframe)
			mark=keyframe
		if not timed and not rolled and b.task.bend:
			rolled=true
			key(KEY_E)
			check(not b.task.bend and not b.task.lock,"Retrieve a misplaced lens")
			key(KEY_E)
			check(b.task.bend and not b.task.lock,"Correct the path again")
			resume()
			b=d.convoy.part
		Run.step(d,item,cargo)
	if not timed:check(rolled,"Save after the first bend")
	if check(d.convoy.stage==1 and d.hp>0,"Live hand-off to dock, relative exit "+str(d.actor-b.anchor)+" "+str(b.task)):
		check(Convoy.logbook(Game.s).steps==[cargo],"Cargo committed once")
		check(d.convoy.part.site.cargo==cargo and Convoy.logbook(Game.s).map==item.map,"Guide the next leg")
		check(absf(d.actor.x-b.anchor.x)<=7.,"Exit over the borehole")
		d.sync_save()
		check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Convoy.logbook(Game.s).steps==[cargo],"Persistent transfer")
		print("BEACON TICKS ",planet_id," ",item.map," ",cargo," ",roundi(start/DT)," ",roundi((d.elapsed-start)/DT)," ",snappedf(d.elapsed,.01)," ",roundi(d.hp)," ",roundi(d.oxygen))
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://beacon-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--timed":timed=true
		if arg=="--cross":cross=true
		if arg.begins_with("--seed="):planet_id=arg.trim_prefix("--seed=").to_int()
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	for i in [0,1]:
		if only.is_empty() or int(only)==i:await route(i)
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("BEACON · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
