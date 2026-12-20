extends "res://tests/depth_events.gd"
const Driver=preload("res://tests/reef_kelp_inputs.gd")
const Reef=preload("res://game/world/reef.gd")
var star:=42
var timed:=false
var site:Dictionary


func _deploy()->bool:
	Game.new_game("story" if star==42 else "endless",star)
	Game.go("base")
	Game.s.repaired=2
	Game.s.protection={"bit":7,"lamp":3,"mask":3,"rod":3,"shell":3,"jet":3}
	for key_name in Game.s.gear:Game.s.gear[key_name]=4
	Game.Arsenal.fit(Game.s,"pulse",[],3)
	site=Reef.manifest(Game.s)[0]
	if not check(Game.move_district(site.port),"Travel to the reef"):return false
	Game.s.site_x=site.x
	if not check(Game.start_dive(),"Drop the winch"):return false
	mount()
	if Game.s.weapon!="pulse":key(KEY_Q)
	var v=d.reef.parts[0]
	check(not v.active() and not v.use(d,v.anchor),"No interaction with a buried station")
	for tick in 5200:
		if v.active() or d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24. and Game.s.consumables.air>0:key(KEY_2)
		var shot:=Vector2.ZERO
		if d.fauna.combat and tick%160<60:
			for foe in d.fauna.mobs:
				if foe.kind!="boss" and foe.wake and foe.p.distance_to(d.actor)<40. and d.fauna._target_visible(foe,foe.p):
					shot=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
	print("KELP ARRIVAL ",star," ",d.actor," HP ",d.hp," ",snappedf(d.elapsed,.001)," ",v.task)
	if not check(d.hp>0 and v.active() and v.near(d,v.anchor,32.),"Physical activation at the grazing lane"):return false
	d.sync_save()
	return check(Game.storage.write(1,Game.s,true),"Preserve real approach")


func _save()->void:
	d.sync_save()
	var progress:Dictionary=d.reef.parts[0].task.duplicate(true)
	check(Reef.valid(Game.s),"In-flight grazer is valid")
	for bad in [{"arm":0},{"species":3},{"net":2},{"speed":INF},{"pos":-4.},{"pos":1000.},{"returning":true,"choice":0}]:
		var damaged:Dictionary=Game.s.duplicate()
		damaged.dive=Game.s.dive.duplicate(true)
		damaged.dive.reef["0"].merge(bad,true)
		check(not Reef.valid(damaged),"Reject invalid pen state "+str(bad))
	if not check(Game.storage.write(3,Game.s,true),"Save moving grazer"):return
	# An early flash above the wrong bed wastes the turn, not the crop.
	# Reload the original moment to keep timing separate from this probe.
	if not site.variant:
		var rig=d.reef.parts[0]
		key(KEY_L)
		check(rig.task.curl,"A close flash tucks the shell")
		for n in 24:d.advance(DT)
		check(not rig.task.curl and rig.task.phase==rig.GRAZE and rig.task.speed<0.,"Missed enclosure rolls again")
	if not check(Game.read_slot(3) and not Game.storage.recovered,"Read moving grazer"):return
	d.free()
	mount()
	var other:Dictionary=d.reef.parts[0].task
	for k in progress:
		if progress[k] is float:check(is_equal_approx(other[k],progress[k]),"Restore momentum "+k)
		else:check(other[k]==progress[k],"Restore "+k)


func _frame(label:String)->void:
	if shots.is_empty():return
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(label+".png"))==OK,"Capture "+label)


func _run(pick:int)->void:
	site.pick=pick
	var v=d.reef.parts[0]
	var start:float=d.elapsed
	var hp:float=d.hp
	var prior:=""
	var ticks:={}
	var saved:=false
	for i in 2300:
		if not v.active() or d.hp<=0 or not d.card.is_empty():break
		var t:Dictionary=v.task
		var tag:=str(t.phase)+"-"+str(t.net)+"-"+str(t.curl)
		if trace and (tag!=prior or i%75==0):
			print("KELP STEP ",i," at ",d.actor-v.anchor," vel ",d.vel," jet ",d.jet_fuel," HP ",d.hp," ",d.exposure," dig ",d.drill_cell," block ",v.blocked(d)," ",t)
		if tag!=prior:
			check(v.valid(),"Valid "+tag)
			ticks[tag]=i
		if not shots.is_empty() and (tag!=prior or i%60==45):await _frame("farm-%d-%d-%03d"%[star,pick,i])
		if not saved and not timed and t.phase==v.GRAZE and absf(t.speed)>10.:
			saved=true
			_save()
			v=d.reef.parts[0]
		prior=tag
		Driver.step(d,site)
	if not check(d.hp>0 and v.task.get("returning",false) and v.task.choice==pick,"Real delivery "+str(v.task)+" at "+str(d.actor-v.anchor)):return
	check(v.valid() and (timed or saved),"Restored branch reaches the surface")
	print("KELP ",JSON.stringify({"seed":star,"variant":site.variant,"pick":pick,"approach":snappedf(start,.001),"active":snappedf(d.elapsed-start,.001),"arrival_hp":hp,"hp":d.hp,"ticks":ticks}))
	var before:Dictionary=Game.s.stock.duplicate(true)
	d.reef.land(Game,true)
	check(Game.s.stock==before and not Reef.manifest(Game.s)[0].done,"No distribution on death")
	var expected:={}
	for id in Reef.GIFTS[0][pick]:expected[id]=Game.count(id)+Game.count(id,true)+Reef.GIFTS[0][pick][id]
	key(KEY_R)
	key(KEY_ENTER)
	for i in 90:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	var rows:=Reef.manifest(Game.s)
	check(Game.s.phase=="base" and rows[0].choice==pick and rows[2].open,"Unlock city upon banking")
	d.reef.land(Game,false)
	for id in expected:check(Game.count(id)==expected[id],"Precisely one haul "+id)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://kelp-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--timed":timed=true
		if arg.begins_with("--seed="):star=arg.trim_prefix("--seed=").to_int()
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	if _deploy():
		for i in 2:
			if not only.is_empty() and only!=str(i):continue
			if i and only.is_empty():
				d.free()
				if not check(Game.read_slot(1) and not Game.storage.recovered,"Replay from the same winch"):break
				mount()
			await _run(i)
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("REEF KELP · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
