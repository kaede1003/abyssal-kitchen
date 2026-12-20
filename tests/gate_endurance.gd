extends "res://tests/depth_events.gd"
## Start an actual large planet with the named equipment, descend through
## the shaft, compare still and mobile policies from its untouched gate.
## A checkpoint can instead supply the existing gear, inventory and wounds.
const Gate=preload("res://game/world/gate_endurance.gd")
const Driver=preload("res://tests/hunt_inputs.gd")
var planet:=51
var rank:=4
var door:=""
var export_gate:=""
var wall:=0
var target_time:=0
var stand_only:=false
var resume:=false
var proof:=preload("res://tests/gate_proof.gd").new()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://ward-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):planet=int(arg.trim_prefix("--seed="))
		if arg.begins_with("--rank="):rank=int(arg.trim_prefix("--rank="))
		if arg.begins_with("--door="):door=arg.trim_prefix("--door=")
		if arg.begins_with("--export="):export_gate=arg.trim_prefix("--export=")
		if arg.begins_with("--sample="):target_time=int(arg.trim_prefix("--sample="))
		if arg=="--stand-only":stand_only=true
		if arg=="--resume":resume=true
		if arg=="--trace":trace=true
	proof.configure(OS.get_cmdline_user_args())
	if proof.enabled():resume=true
	wall=Time.get_ticks_msec()
	if _reach() and (not proof.enabled() or proof.prepare(self)):
		_fight(true)
		if not stand_only and _reload():_fight(false)
	if proof.enabled():check(proof.seen_final,"Complete evidence")
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("GATE ENDURANCE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _reload()->bool:
	if not check(Game.read_slot(2) and not Game.storage.recovered,"Restore gate slot"):return false
	if is_instance_valid(d):d.free()
	mount()
	return true


func _reach()->bool:
	if door.is_empty():
		Game.new_game("story" if proof.expected=="B014" and planet==42 else "endless",planet)
		if proof.enabled():Game.s.support={"slot":2,"2":2}
		Game.s.clues=3
		Game.s.protection={"bit":8,"lamp":3,"jet":3,"mask":3,"shell":3,"rod":3}
		for k in Game.s.gear:Game.s.gear[k]=4
		Expedition.Arsenal.fit(Game.s,"pulse",["ward","overdrive"],rank)
		Game.s.site_x=Expedition.Caverns.vault_column(Game.cave_seed(),true)
		Game.go("base")
		if not check(Game.start_dive(),"Enter continental map"):return false
		mount()
	else:
		if not check(door.is_absolute_path() and DirAccess.copy_absolute(door,ProjectSettings.globalize_path(Game.storage._path(2)))==OK,"Original checkpoint"):return false
		if not _reload():return false
	var m:Dictionary=d.fauna.guardian
	if not check(m.has("gate_pool") and m.total>=Gate.BASE,"Guardian recalibrated"):return false
	print("WARDEN ",Game.s.seed_id," ",Game.s.warden," hp ",m.hp," stats ",d.weapon_stats())
	for i in 5400:
		if d.fauna.boss_active or d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.46 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24. and Game.s.consumables.air>0:key(KEY_2)
		var shot:=Vector2.ZERO
		if d.fauna.combat and d.exposure!="lava":
			for foe in d.fauna.mobs:
				if foe.kind=="boss" or foe.elite or not foe.wake:continue
				if foe.p.distance_to(d.actor)<=107 and d.fauna._target_visible(foe,foe.p):
					shot=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
	print("WARD REACH ",d.actor," t ",d.elapsed," hp ",d.hp," air ",d.oxygen," cause ",d.death_cause)
	if not check(d.fauna.boss_active and d.hp>0,"Reach gate"):return false
	if proof.enabled():proof.reserve(d)
	d.sync_save()
	if not check(Game.storage.write(2,Game.s,true),"Keep arrival"):return false
	if not export_gate.is_empty():check(DirAccess.copy_absolute(ProjectSettings.globalize_path(Game.storage._path(2)),export_gate)==OK,"Export gate")
	return _reload()


func _fight(stand:bool)->void:
	var m:Dictionary=d.fauna.guardian
	var start:float=d.elapsed
	var hp:float=d.hp
	var air:float=d.oxygen
	var shields:=0
	var shots_fired:=0
	var hits:=0
	var damage:=0
	var effective:=0.
	var last_hit:=-INF
	var travel:=0.
	var restored:=false
	var initial:int=m.hp
	for i in (1800 if stand else (target_time*60 if target_time>0 else 288000)):
		if d.hp<=0. or Game.s.boss_dead or not d.card.is_empty() or not d.fauna.boss_active:break
		if i%3600==0 or trace and i%300==0:
			print("WARD ",i," t ",snappedf(d.elapsed-start,.01)," ",m.state," at ",d.actor-d.center_of(d.cave.vault)," hp ",d.hp," air ",d.oxygen," move ",m.press_age," boss ",m.hp," hits ",hits," seconds ",snappedf(effective,.01)," cpu ",(Time.get_ticks_msec()-wall)*.001)
		if not stand and proof.enabled():proof.observe(self,m,i,hits,effective)
		var last:Vector2=d.actor
		var before:int=m.hp
		var ready:bool=d.reflector.cooldown<=0.
		var charge:float=d.strike_cooldown
		if stand:
			var dir:Vector2=d.fauna.assist(Vector2.RIGHT) if charge<=DT else Vector2.ZERO
			d.advance(DT,0,false,false,Vector2.ZERO,dir,true)
		else:Driver.run(d,DT)
		if d.strike_cooldown>charge:
			shots_fired+=1
			if m.hp<before:
				hits+=1
				effective+=minf(d.strike_interval,d.elapsed-last_hit)
				last_hit=d.elapsed
		damage+=before-m.hp
		if ready and d.reflector.cooldown>0.:shields+=1
		hp=minf(hp,d.hp)
		air=minf(air,d.oxygen)
		travel+=d.actor.distance_to(last)
		if resume and not stand and not restored and m.hp<m.total*.73 and m.press_age>.25:
			restored=true
			proof.reload_hp=m.hp
			d.sync_save()
			if not check(Game.storage.write(2,Game.s,true),"Mid-fight write") or not _reload():return
			var after:Dictionary=d.fauna.guardian
			check(m.hp==after.hp and m.total==after.total and m.get("plates")==after.get("plates"),"Preserve every broken plate")
			check(is_equal_approx(m.press_age,after.press_age) and is_equal_approx(m.press_echo,after.press_echo),"Preserve pressure and last hit")
			m=after
	var dealt:={"stationary":stand,"seed":Game.s.seed_id,"key":Game.s.warden,"time":snappedf(d.elapsed-start,.001),"effective":snappedf(effective,.001),"total":initial,"remaining":m.hp,"damage":damage,"shots":shots_fired,"hits":hits,"shields":shields,"air_min":air,"hp_min":hp,"hp":d.hp,"cause":d.death_cause,"won":Game.s.boss_dead,"travel":snappedf(travel,.01)}
	print("WARD RESULT ",JSON.stringify(dealt))
	check(damage==initial-m.hp and shots_fired>0,"Reconcile fired shots and actual health")
	if stand:
		check(d.hp<=0 and not Game.s.boss_dead and Game.count("core",true)==0,"Standstill loses")
	elif target_time>0:
		check(d.hp>0 and damage>0 and d.elapsed-start>=target_time-.01,"Stay alive through sample")
	else:
		check(Game.s.boss_dead and d.hp>0 and m.hp==0 and travel>0.,"Defeat moving guardian")
		check(effective>=600.,"Minimum effective contact time")
		if resume:check(restored,"Live save exercised")
	if proof.enabled():proof.finish(self,dealt)
