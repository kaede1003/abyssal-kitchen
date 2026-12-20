extends "res://tests/depth_events.gd"
const Walk=preload("res://tests/echo_path_inputs.gd")
const Path=preload("res://game/world/echo_path.gd")
var planet:=0
var cargo:=0
var dock:=0
var timed:=false
var recovery:=false
var saved:={}


func photo(name:String)->void:
	if shots.is_empty():return
	for frame in 2:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(name+".png"))==OK,"Frame "+name)


func resume(expected:=2)->void:
	d.sync_save()
	var record:Dictionary=d.convoy.packed()
	var bad:Dictionary=Game.s.duplicate(true)
	bad.dive.convoy.task.arm=230
	check(not Game.Convoy.valid(bad),"Reject invalid echo corridor")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Load live escort")
	d.free()
	mount()
	check(d.convoy.detour and d.convoy.stage==expected,"Still on quiet path")
	if record.task.roof:
		check(not d.cave.physics.canopy.is_empty(),"Loose rock stays caught after loading")
	if record.task.roof==3:
		check(d.cave.physics.canopy.size()==absi(record.task.arm)-1,"Net stops short of the lift")
	var fresh:Dictionary=d.convoy.packed()
	for k in record.task:
		if k in ["charge","pos","rivet"]:check(is_equal_approx(record.task[k],fresh.task[k]),"Restore "+k)
		else:check(record.task[k]==fresh.task[k],"Restore "+k)


func flight()->void:
	Game.new_game("endless" if planet else "story",planet if planet else 42)
	Game.go("base")
	Game.s.repaired=2
	Game.s.protection={"bit":7,"mask":3,"lamp":3,"rod":3,"shell":3,"jet":3}
	for k in Game.s.gear:Game.s.gear[k]=4
	if recovery:Game.s.gear.oxygen=1
	Game.Arsenal.fit(Game.s,"pulse",[],3)
	if not check(Game.move_district(Game.Convoy.PORT),"Reach port"):return
	var atlas:Dictionary=Game.s.world.atlas
	for i in [5,6]:
		atlas.get_or_add("chapters",{})[str(i)]={"day":1,"choice":dock}
		Game.Keepsakes.learn(Game.s,i,dock)
	atlas.convoy={"map":dock,"rail":dock,"steps":[cargo,dock]}
	var site:Dictionary=Game.Convoy.manifest(Game.s)[2]
	Game.s.site_x=site.x
	if not check(Game.start_dive(),"Take the western cable"):return
	mount()
	if not check(d.convoy.stage==2 and d.convoy.part!=null,"Dock available"):return
	var station:Vector2=d.convoy.part.anchor
	key(KEY_L)
	check(not d.convoy.detour,"No remote operation")
	for i in 5800:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if not d.cave.solid(site.x,site.y) and d.actor.distance_to(station)<15:break
		var aim:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if foe.kind!="boss" and foe.wake and foe.p.distance_to(d.actor)<40 and d.fauna._target_visible(foe,foe.p):
					aim=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if aim.is_zero_approx() else Vector2.ZERO,aim)
	print("DOCK ",planet," ",d.actor," ",d.hp," ",d.oxygen," ",d.elapsed)
	if not check(d.hp>0 and d.actor.distance_to(station)<15,"Reach pier"):return
	key(KEY_L)
	if not check(d.convoy.detour and d.convoy.part.active(),"Light chooses peaceful route"):return
	var start:float=d.elapsed
	var recovered:=false
	var marks:=[]
	var reached:={}
	for i in 2700:
		if d.hp<=0 or not d.card.is_empty() or d.convoy.stage!=2:break
		var leg=d.convoy.part
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if trace and i%30==0:print("TRACE ",i," ",d.actor-station," vel ",d.vel," jet ",snappedf(d.jet_fuel,.01)," cut ",d.drill_cell," ",d.exposure," hp ",d.hp," ",leg.task)
		var step:int=leg.task.step
		if not step in marks:
			marks.append(step)
			reached[step]=snappedf(d.elapsed-start,.001)
			await photo("echo"+str(planet)+"-"+str(step))
			if step>0:
				if recovery:
					d.sync_save()
					saved[step]=Game.s.duplicate(true)
				check(Path.valid_checkpoint(leg.checkpoint()),"Breathing room on "+str(step))
				if not timed:
					d.convoy.land(Game,true)
					check(Game.Convoy.logbook(Game.s).echo==leg.checkpoint() and not Game.Convoy.logbook(Game.s).has("paid"),"Retain shelter and no victory on death")
					resume()
					leg=d.convoy.part
		if not timed and not recovered and not leg.can_brace(d):
			if not leg.task.stalled:
				Walk.Pilot.walk(d,leg.goal())
				continue
			recovered=true
			check(leg.alarm>0. and leg.task.step==0,"Caught by sonar, stay in play")
			await photo("alarm"+str(planet))
			resume()
		Walk.step(d,site)
	if not timed:check(recovered,"Recover a noisy escort")
	if not check(d.convoy.stage==3 and d.hp>0,"Reach dark dock "+str(d.actor)+" "+str(d.convoy.part.task)):return
	check(marks==[0,1,2,3] and d.convoy.part.task.choice==2,"All shelters, peaceful completion")
	print("ECHO TICKS ",planet," ",cargo," ",dock," ",roundi(start/DT)," ",roundi((d.elapsed-start)/DT)," ",snappedf(d.elapsed,.001)," ",roundi(d.hp)," ",roundi(d.oxygen)," ",reached)
	if not timed:resume(3)
	key(KEY_R)
	key(KEY_ENTER)
	for i in 90:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	var book:Dictionary=Game.Convoy.logbook(Game.s)
	check(Game.s.phase=="base" and book.get("paid",false) and book.steps==[cargo,dock,2] and not book.has("echo"),"Claim once on the surface")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Save finished run")


# Begin with a real checkpoint on each branch, before a victory and
# without pre-filling the atlas. At the lift let oxygen run out naturally.
# The two control branches inject one fatal hit to test the clone screen.
func recover_step(step:int)->bool:
	if is_instance_valid(d):d.free()
	if not check(saved.has(step) and Game.storage.write(1,saved[step],true) and Game.read_slot(1),"Restore original snapshot"):return false
	mount()
	var site:Dictionary=d.convoy.part.site
	var marker:Dictionary=d.convoy.part.checkpoint()
	var ledger:Dictionary=Game.s.stock.duplicate(true)
	if step==2:
		for i in 6000:
			if d.hp<=0 or not d.card.is_empty():break
			d.advance(DT)
	else:
		for i in 60:
			if d.invincible<=0:break
			d.advance(DT)
		d.hurt(1000.,d.actor,"克隆分支测试")
		d.advance(DT)
	if not check(d.card=="death","Death card at shelter "+str(step)):return false
	print("CLONE ",step," ",d.death_cause," ledger ",marker)
	key(KEY_ENTER)
	if not check(Game.s.phase=="base" and Game.s.debrief.dead and Game.s.stock==ledger,"Clone receives no cargo"):return false
	if not check(Game.Convoy.logbook(Game.s).get("echo")==marker and not Game.Convoy.logbook(Game.s).has("paid"),"No receipt after death"):return false
	d.free()
	if not check(Game.start_dinner(),"Open restaurant after a death"):return false
	Game.finish_dinner({})
	if not check(Game.storage.write(2,Game.s,true) and Game.read_slot(2) and Game.s.day==2,"Persist shelter overnight"):return false
	if not check(Game.start_dive(),"Second morning dive"):return false
	mount()
	if not check(d.cave.physics.canopy.is_empty(),"Physical net released on leaving the dive"):return false
	for i in 5500:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if not d.cave.solid(site.x,site.y) and d.actor.distance_to(d.convoy.part.anchor)<15:break
		d.advance(DT,0,true,false,Vector2.DOWN)
	if not check(d.hp>0 and d.actor.distance_to(d.convoy.part.anchor)<15,"Reach pier again"):return false
	key(KEY_L)
	if not check(d.convoy.detour and d.convoy.part.checkpoint()==marker,"Lamp resumes same step and geometry"):return false
	var start:float=d.elapsed
	for i in 2200:
		if d.convoy.stage==3 or d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if trace and i%90==0:print("RETURN ",step," ",i," ",d.actor-d.convoy.part.anchor," ",d.convoy.part.task)
		Walk.step(d,site)
	if not check(d.convoy.stage==3 and d.hp>0,"Finish from shelter "+str(step)):return false
	print("RESUMED ",step," approach ",snappedf(start,.001)," active ",snappedf(d.elapsed-start,.001)," health ",d.hp)
	key(KEY_R)
	key(KEY_ENTER)
	for i in 90:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	var book:Dictionary=Game.Convoy.logbook(Game.s)
	return check(Game.s.phase=="base" and book.get("paid",false) and book.steps==[cargo,dock,2] and not book.has("echo"),"No duplicate delivery")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://echo-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--recovery":recovery=true
		if arg=="--timed":timed=true
		if arg=="--whale":cargo=1
		if arg=="--east":dock=1
		if arg.begins_with("--seed="):planet=arg.trim_prefix("--seed=").to_int()
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	await flight()
	if recovery:
		for step in [2,1,3]:
			if not recover_step(step):break
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("ECHO · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
