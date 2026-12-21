extends "res://tests/depth_events.gd"
const Scenes=preload("res://game/world/chapters.gd")
const Vault=preload("res://game/world/vault_chapter.gd")
const Inputs=preload("res://tests/vault_chapter_inputs.gd")
var timed:=false
var planet_id:=0
var choice:=0
var at:=0


func photo(name:String)->void:
	for frame in 2:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(name+".png"))==OK,"Photograph "+name)


func descend(scene)->bool:
	var p:Vector2=scene.anchor
	check(not scene.use(d,p) and scene.tip(d,p).is_empty(),"Inactive in unexplored chambers")
	var item:Dictionary=scene.site
	for i in 6000:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if not d.cave.solid(item.x,item.y) and d.actor.distance_to(p)<15:break
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if not foe.wake or foe.kind=="boss" or foe.elite:continue
				if foe.p.distance_to(d.actor)<36 and d.fauna._target_visible(foe,foe.p):
					shot=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
	print("ARRIVE ",item.title," actor ",d.actor," hp ",d.hp," oxygen ",d.oxygen," t ",d.elapsed)
	if not check(d.actor.distance_to(p)<18 and d.hp>0,"Reached vault from surface"):return false
	check(scene.tip(d,p).contains(item.title),"Reachable hint")
	key(KEY_E)
	return check(scene.running(),"Activated")


func reload_stage()->void:
	d.sync_save()
	var record:Dictionary=d.saga.parts[at].task.duplicate(true)
	check(Scenes.valid(Game.s),"Chapter in save domain")
	var bad:Dictionary=Game.s.duplicate(true)
	bad.dive.chapters[str(at)].arms[0]=500
	check(not Game.storage._valid(bad),"Reject remote bearings")
	bad=Game.s.duplicate(true)
	var altered:Dictionary=bad.dive.chapters[str(at)]
	if at==5:altered.face[0]=8
	else:altered.travel=-100
	check(not Game.storage._valid(bad),"Reject invalid phases")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Persistent progress")
	d.free()
	mount()
	var next:Dictionary=d.saga.parts[at].task
	check(next.size()==record.size(),"No reset after reload")
	for k in record:
		if record[k] is float:check(is_equal_approx(next[k],record[k]),"Saved motion "+k)
		else:check(record[k]==next[k],"Saved "+k)


func route(index:int)->void:
	at=index
	if planet_id:Game.new_game("endless",planet_id)
	else:Game.new_game("story",42)
	# Regression for the short M16 layouts retained by old saves.
	Game.s.world.atlas.erase("gulf")
	Game.s.world.atlas.erase("crosscut")
	Game.go("base")
	Game.s.repaired=3 if planet_id else 2
	Game.s.protection={"bit":at+1,"lamp":3,"rod":3,"shell":3,"mask":3}
	for id in Game.s.gear:Game.s.gear[id]=4
	Expedition.Arsenal.fit(Game.s,"pulse",[],3)
	var item:Dictionary=Scenes.manifest(Game.s)[at]
	if not check(Game.move_district(item.port),"Legal move from two repairs"):return
	Game.s.site_x=item.x
	if not check(Game.start_dive(),"Lower the cable"):return
	mount()
	var rig=d.saga.parts[at]
	if not descend(rig):
		d.free()
		return
	if trace:print("TASK ",rig.task)
	var start:float=d.elapsed
	if not timed:
		var initial:Dictionary=rig.task.duplicate(true)
		check(not rig.use(d,rig.anchor+Vector2(50,0)),"No remote activation")
		key(KEY_E)
		d.advance(DT,0,false,false,Vector2.ZERO,Vector2.UP)
		check(rig.task==initial,"Repeated click and vertical miss are harmless")
		reload_stage()
		rig=d.saga.parts[at]
	var saved:=false
	var tag:=""
	for i in 4800:
		if not rig.running() or d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<26 and Game.s.consumables.air>0:key(KEY_2)
		var stage:=str(rig.task.get("stage",rig.task.get("mask")))
		if tag!=stage:
			if trace:print("STAGE ",stage," ",rig.task)
			if not shots.is_empty():await photo("vault"+str(at)+"-"+stage)
			tag=stage
		if trace and i%30==0:print("STEP ",i," rel ",d.actor-rig.anchor," vel ",d.vel," jet ",snappedf(d.jet_fuel,.01)," dig ",d.drill_cell," hit ",d._drill_material," exposure ",d.exposure," hp ",d.hp," cart ",rig.task.get("travel"))
		if not saved and not timed and (rig.task.get("mask",0)==1 or rig.task.get("travel",0.)>=16):
			saved=true
			reload_stage()
			rig=d.saga.parts[at]
		Inputs.step(d,item,choice)
	if not shots.is_empty():await photo("vault"+str(at)+"-done")
	if not check(d.hp>0 and rig.task.get("returning",false),"Delivered "+str(rig.task)+" at "+str(d.actor)):
		d.free()
		return
	if not timed:
		check(saved,"Read mid-puzzle save")
		reload_stage()
		check(not d.saga.parts[at].running(),"Ready for return")
		d.saga.land(Game,true)
		check(not Scenes.manifest(Game.s)[index].done,"No chapter on death")
	var before:={}
	var goods:Dictionary=Scenes.GIFTS[index][choice]
	for k in goods:before[k]=Game.count(k)+Game.count(k,true)
	var peak:float=d.elapsed
	var hp:float=d.hp
	var air:float=d.oxygen
	key(KEY_R)
	key(KEY_ENTER)
	var fly:=0
	for i in 100:
		if Game.s.phase=="base":break
		d._physics_process(DT)
		fly+=1
	check(Game.s.phase=="base" and Game.s.evening,"Surface with rewards")
	var ledger:Dictionary=Scenes.manifest(Game.s)[index]
	check(ledger.done and ledger.choice==choice,"Own choice on the foredeck")
	d.saga.land(Game,false)
	for k in goods:check(Game.count(k)==before[k]+goods[k],"One delivery of "+k)
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Scenes.manifest(Game.s)[index].done,"Persist the final receipt")
	print("VAULT TICKS ",planet_id," ",index," ",choice," ",roundi(start/DT)," ",roundi((peak-start)/DT)," ",fly," ",snappedf(peak+fly*DT,.01)," ",roundi(hp)," ",roundi(air))
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://vault-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--timed":timed=true
		if arg=="--right":choice=1
		if arg.begins_with("--seed="):planet_id=arg.trim_prefix("--seed=").to_int()
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	for i in [5,6]:
		if only.is_empty() or int(only)==i:await route(i)
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("VAULT CHAPTER · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
