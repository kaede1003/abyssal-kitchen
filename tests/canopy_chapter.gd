extends "res://tests/depth_events.gd"
## Real access, without altering the cave or the pilot's health, ammo or
## hazards. Only the equipment tier and the first hull repair are fixtures.
const Chap=preload("res://game/world/canopy_chapter.gd")
const Steps=preload("res://tests/canopy_chapter_inputs.gd")
const Saga=preload("res://game/world/chapters.gd")
var choice:=0
var timed:=false
var planet:=0
var tier:=true


func equip(i:int)->Dictionary:
	Game.new_game("endless" if planet else "story",planet if planet else 42)
	Game.go("base")
	Game.s.repaired=1 if not planet else 3
	Game.s.protection={"bit":3+i if tier else 8,"mask":1 if tier else 3,"jet":2 if tier else 3,"rod":2,"lamp":2,"shell":2}
	for k in Game.s.gear:Game.s.gear[k]=3 if tier else 4
	var rank:=2+i if tier else 4
	Game.s.gear.drill=rank
	Expedition.Arsenal.fit(Game.s,"pulse",[],rank)
	var info:Dictionary=Saga.manifest(Game.s)[i+2]
	check(Game.move_district(info.port),"Travel")
	Game.s.site_x=info.x
	return info


func survey()->void:
	for star in [0,51,46,56]:
		planet=star
		for i in 2:
			var info:=equip(i)
			var c:=Expedition.Caverns.new()
			c.setup(Game.cave_seed(),Game.s.biome,1,Game.s.world)
			var route:=Chap.plan(c,info)
			check(info.x in c.stops,"Legal winch")
			check(route!=Vector2i.ZERO,"Gallery "+str(star))
			check(info.y+abs(route.x)<Game.attr("rope"),"Sufficient cable")
			for y in info.y+1:
				check(not c.solid(info.x,y) or c.hardness(info.x,y)>0,"Clearable bore")
			print("PLAN ",star," · ",i," · ",route)


func resume(index:int)->void:
	var saved:Dictionary=d.saga.parts[index].task.duplicate(true)
	d.sync_save()
	check(Saga.valid(Game.s),"Save legal")
	for invalid in [{"stage":-1},{"span":999},{"age":-1},{"tint":2},{"wind":2.1},{"py":-450.},{"struck":not saved.struck},{"returning":not saved.get("returning",false)}]:
		var state:Dictionary=Game.s.duplicate()
		state.dive=state.dive.duplicate(true)
		state.dive.chapters[str(index)]=saved.merged(invalid,true)
		check(not Saga.valid(state),"Reject invalid proof "+str(invalid))
	if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Read save"):return
	d.free()
	mount()
	var task:Dictionary=d.saga.parts[index].task
	for k in saved:
		if saved[k] is float:check(is_equal_approx(saved[k],task[k]),"Restored "+k)
		else:check(saved[k]==task[k],"Restored "+k)


func find_station(info:Dictionary)->bool:
	var rig=d.saga.parts[info.index]
	var p:Vector2=rig.anchor
	check(not rig.use(d,p) and rig.tip(d,p)=="","No premature contact")
	for i in 4800:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if not d.cave.solid(info.x,info.y) and d.actor.distance_to(p)<15:break
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if foe.kind!="boss" and foe.wake and foe.p.distance_to(d.actor)<40 and d.fauna._target_visible(foe,foe.p):
					shot=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
	if not check(d.hp>0 and d.actor.distance_to(p)<18,"Station "+str([p,d.actor,d.hp,d.death_cause])):return false
	check(rig.tip(d,p).contains(info.title),"Hover for interaction")
	if info.index==3 and not timed:
		var value:int=Game.s.protection.mask
		Game.s.protection.mask=0
		key(KEY_E)
		check(rig.task.is_empty(),"Reject unfiltered exposure")
		Game.s.protection.mask=value
	key(KEY_E)
	if not check(rig.active(),"Activate"):return false
	print("SITE ",info.title," ",rig.anchor," ",rig.task," hp ",d.hp)
	check(not rig.use(d,p+Vector2(51,50)),"No action through remote input")
	return true


func shot(tag:String)->void:
	if shots.is_empty():return
	# Gameplay ticks run synchronously, HUD damage fades on rendered frames.
	for frame in 17:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(tag+".png"))==OK,"Capture "+tag)


func play(i:int)->void:
	var info:=equip(i)
	var index:int=info.index
	if not check(Game.start_dive(),"Enter "+info.title):return
	mount()
	if not await find_station(info):
		d.free()
		return
	var rig=d.saga.parts[index]
	var start:float=d.elapsed
	var prior:=-1
	var reloaded:=false
	var misfired:=false
	var did_shot:=false
	for tick in 5400:
		if not rig.active() or d.hp<=0 or not d.card.is_empty():break
		var stage:int=rig.task.stage
		if stage!=prior:
			prior=stage
			if trace:print("PASS ",stage," t ",tick," next ",rig.marker())
			await shot(str(index)+"-"+str(stage))
		if not timed and not misfired and stage==2 and rig.near(d,rig.marker()) and not rig.light_stop(d).is_finite():
			if i==0:
				if rig.task.tint==rig.task.warm:key(KEY_L)
				key(KEY_E)
				check(rig.task.stage==2,"Wrong wavelength stays unaligned")
				misfired=true
			else:
				key(KEY_E)
				var target:Vector2=rig.corner(2)
				var aimed:Vector2=d.actor.direction_to(target)
				d.advance(DT,0,false,false,Vector2.ZERO,aimed.orthogonal())
				check(rig.task.stage==3 and rig.task.phase==0,"No lock without a hit")
				if not planet:
					# Luring from the nest side leads the beetle away from
					# the bud. The failed hunt must not strand this save.
					for j in 24:
						if d.strike_cooldown<=0:break
						d.advance(DT)
					d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(target))
					check(rig.task.phase==1,"Bad angle still wakes the predator")
					for j in 100:
						if not rig.task.phase:break
						d.advance(DT)
					check(rig.task.stage==3 and rig.task.phase==0 and not rig.task.struck,"Wrong side can retry")
				misfired=true
		if not timed and not reloaded and ((i==0 and rig.task.stage==3) or (i==1 and rig.task.phase==1)):
			resume(index)
			rig=d.saga.parts[index]
			reloaded=true
		if not did_shot and ((i==0 and stage==3 and tick%24==0) or (i==1 and rig.task.phase==1 and rig.task.wind<.66)):
			await shot(str(index)+"-action")
			did_shot=true
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if trace and tick%40==0:print("TRACE ",tick," ",stage," ",rig.task.phase," actor ",d.actor," goal ",rig.marker()," block ",rig.light_stop(d)," cut ",d.drill_cell," hp ",d.hp," jet ",d.jet_fuel," rope ",d.rope.length*.05)
		Steps.step(d,info,choice)
	if not check(d.hp>0 and rig.task.get("returning",false),"Complete "+str([rig.task,d.actor,d.hp,d.death_cause])):
		d.free()
		return
	check(rig.task.choice==choice,"Selected resolution")
	check(rig.valid() and not rig.use(d),"Sealed result cannot be changed")
	if not timed:
		check(reloaded and misfired,"Exercise mistakes and reload")
		resume(index)
		d.saga.land(Game,true)
		check(not Game.s.world.atlas.get("chapters",{}).has(str(index)),"Death forfeits cargo")
	var goods:Dictionary=Saga.GIFTS[index][choice]
	var recorded:Dictionary=Game.s.world.atlas.get("assays",{}).duplicate()
	var stock:={}
	for part in goods:stock[part]=Game.count(part)+Game.count(part,true)
	var elapsed:float=d.elapsed
	var hp:float=d.hp
	var air:float=d.oxygen
	key(KEY_R)
	key(KEY_ENTER)
	var fly:=0
	for j in 90:
		d._physics_process(DT)
		fly+=1
		if Game.s.phase=="base":break
	d.free()
	check(Game.s.phase=="base" and Game.s.world.atlas.get("chapters",{}).get(str(index),{}).get("choice",-1)==choice,"Record return")
	for zone in Game.s.world.atlas.get("assays",{}):
		if not recorded.has(zone):
			var extra:String=preload("res://game/world/assay.gd").REAGENT[int(zone)]
			if stock.has(extra):stock[extra]+=1
	for part in goods:check(Game.count(part)==stock[part]+goods[part],"Once-only return "+str(part))
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Saga.manifest(Game.s)[index].done,"Permanent completion")
	check(Game.s.get("souvenirs",{}).get("found",{}).get(str(index))==(1<<choice),"Keepsake engraving")
	print("RUN ",planet," ",index," ",choice," ",roundi(start/DT)," ",roundi((elapsed-start)/DT)," ",fly," ",snappedf(elapsed+fly*DT,.01)," ",roundi(hp)," ",roundi(air))


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://canopy-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var args:=OS.get_cmdline_user_args()
	trace="--trace" in args
	timed="--timed" in args
	tier="--max" not in args
	choice=1 if "--alternate" in args else 0
	for arg in args:
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
		if arg.begins_with("--seed="):planet=arg.trim_prefix("--seed=").to_int()
	if "--survey" in args:survey()
	else:
		for i in 2:
			if str(1-i) not in args:await play(i)
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("CANOPY · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
