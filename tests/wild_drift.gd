extends "res://tests/depth_events.gd"
const Drive=preload("res://tests/wild_drift_inputs.gd")
const World=preload("res://game/world/biosphere.gd")
const INDEX:=2
var seeds:=[0,51]
var picks:=[0,1]
var timed:=false


func photograph(tag:String)->void:
	if shots.is_empty():return
	# Advance the presentation tween so a damage flash from several
	# seconds of batched simulation does not colour the next photograph.
	for frame in (15 if is_instance_valid(d.flash) and d.flash.modulate.a>.08 else 2):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(tag+".png"))==OK,"Frame "+tag)


func resume()->void:
	d.sync_save()
	var before:Dictionary=d.wilds.parts[INDEX].task.duplicate(true)
	check(World.valid(Game.s),"Can save drifting bones")
	var bad:Dictionary=Game.s.duplicate(true)
	bad.dive.wilds["2"].v=999.
	check(not World.valid(bad),"Reject out-of-bounds speed")
	bad=Game.s.duplicate(true)
	bad.dive.wilds["2"].heart=true
	bad.dive.wilds["2"].locks=0
	check(not World.valid(bad),"No heart before resonating both sockets")
	if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Read live state"):return
	d.free()
	mount()
	var after:Dictionary=d.wilds.parts[INDEX].task
	if not check(after.size()==before.size(),"Saved shape intact"):return
	for k in before:
		if before[k] is float:check(is_equal_approx(before[k],after[k]),"Motion "+k)
		else:check(before[k]==after[k],"Retain "+k)


func route(seed_id:int,pick:int)->void:
	Game.new_game("endless" if seed_id else "story",seed_id if seed_id else 42)
	Game.go("base")
	Game.s.repaired=1
	Game.s.protection={"bit":4,"lamp":2,"rod":2,"shell":2,"mask":2,"jet":2}
	for k in Game.s.gear:Game.s.gear[k]=3
	Expedition.Arsenal.fit(Game.s,"pulse",[],2)
	var site:Dictionary=World.manifest(Game.s)[INDEX]
	site.pick=pick
	if not check(Game.move_district(site.port),"West borefield from first repair"):return
	Game.s.site_x=site.x
	if not check(Game.start_dive(),"Lower the winch"):return
	mount()
	var m=d.wilds.parts[INDEX]
	check(not m.use(d,m.anchor) and m.tip(d,m.anchor)=="","No interaction through fog")
	for i in 3900:
		if d.hp<=0 or not d.card.is_empty() or m.live():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if foe.kind!="boss" and foe.wake and foe.p.distance_to(d.actor)<40 and d.fauna._target_visible(foe,foe.p):
					shot=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
	var entered:float=d.elapsed
	print("BONES ",seed_id," ",pick," variant ",site.variant," ",d.actor," hp ",d.hp," air ",d.oxygen," t ",entered)
	if not check(m.live() and d.actor.distance_to(m.anchor)<=36. and d.hp>0,"Visible and close to whale"):return
	check(m.tip(d,m.anchor).contains(site.title),"Hover while in view")
	check(not m.use(d,m.anchor),"No instant completion")
	var saved:=false
	var stages:={}
	var hp:float=d.hp
	var peak:=0.
	var max_grade:=0.
	for i in 2400:
		if not m.live() or d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		var tag:=str(m.task.seal)+"-"+str(m.task.locks)+"-"+str(int(m.task.heart))
		if trace and (not stages.has(tag) or i%30==0):print("TRACE ",i," ",d.actor-m.anchor," v ",d.vel," jet ",snappedf(d.jet_fuel,.01)," ",d.exposure," hp ",d.hp," dig ",d.drill_cell," ",m.task)
		if not stages.has(tag):
			stages[tag]=snappedf(d.elapsed-entered,.001)
			check(m.valid(),"Reachable "+tag)
			await photograph("drift-%d-%d-%s"%[seed_id,pick,tag])
		if not saved and absf(m.speed(m.task.focus))>22. and not timed:
			saved=true
			resume()
			m=d.wilds.parts[INDEX]
		Drive.step(d,site)
		max_grade=maxf(max_grade,absf(m.task.grade))
		peak=maxf(peak,d.rope.length/20.)
	if not check(d.hp>0 and m.task.get("returning",false) and m.task.choice==pick,"Deliver "+str(d.actor)+" "+str(m.task)):return
	if not timed:
		check(saved and max_grade>.20,"Physical tilt and save during flight")
		resume()
		d.wilds.land(Game,true)
		check(not World.manifest(Game.s)[INDEX].done,"Clone does not bank a find")
	var expected:={}
	for k in World.GIFTS[INDEX]:expected[k]=Game.count(k)+Game.count(k,true)+World.GIFTS[INDEX][k]
	var peak_time:float=d.elapsed
	print("DRIFT TICKS ",seed_id," ",site.variant," ",pick," ",roundi(entered/DT)," ",roundi((peak_time-entered)/DT)," ",snappedf(peak_time,.001)," hp ",hp," -> ",d.hp," air ",roundi(d.oxygen)," rope ",snappedf(peak,.01)," tilt ",snappedf(max_grade,.01)," ",stages)
	key(KEY_R)
	key(KEY_ENTER)
	for i in 90:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	var result:Dictionary=World.manifest(Game.s)[INDEX]
	check(Game.s.phase=="base" and result.done and result.choice==pick,"Only the selected ending")
	d.wilds.land(Game,false)
	for k in expected:check(Game.count(k)==expected[k],"One reward "+k)
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Persistent branch")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://drift-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--timed":timed=true
		if arg.begins_with("--seed="):seeds=[arg.trim_prefix("--seed=").to_int()]
		if arg.begins_with("--pick="):picks=[arg.trim_prefix("--pick=").to_int()]
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	for seed_id in seeds:
		for pick in picks:
			await route(seed_id,pick)
			if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("DRIFT · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
