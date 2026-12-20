extends "res://tests/story_campaign.gd"
## Arguments after -- for a two-step experiment with a real run.
## 1. --chapters --convoy --kitchen-route --from=7 --checkpoints=/path/to/mornings --export-door=/tmp/door.sav
## 2. --door=/tmp/door.sav [--delay=8] [--shots=/tmp/prisms]
## Replay the recorded movement and auto-aim buttons. No medkits or oxygen
## tanks in either run. A shorter replay must match the exact input prefix.
## A "core" result counts recovery within the original tape's time limit.
## Reuse the actual campaign path through the firefruit bed. Capture the
## shaft while the seal is still intact, before the boss enters combat.
var door:=""
var saved:=false


func _shaft_step(d)->void:
	if not saved and not door.is_empty() and d.depth>=d.cave.gate.y-2:
		d.sync_save()
		if _check(Game.storage.write(2,Game.s,true),"Save original depth, enemies and loadout"):
			saved=_check(DirAccess.copy_absolute(ProjectSettings.globalize_path(Game.storage._path(2)),door)==OK,"Copy pre-gate save")
			print("GATE ORIGINAL ",Game.s.day," ",Game.s.warden," ",d.depth," ",d.hp," ",d.oxygen," ",Game.s.weapon," ",Game.s.gear," ",Game.s.consumables)
	super._shaft_step(d)


func _export()->bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--export-door="):door=arg.trim_prefix("--export-door=")
	if not _check(sections.first==7 and sections.resume(self),"Load the real campaign's morning"):return false
	if not await ConvoyInputs.voyage(self):return false
	if not kitchen_route and not await _hunt(118 if relic_route else 107):return false
	if not await _hunt(115):return false
	return await _sortie(144) and _check(saved,"Pre-gate snapshot")

const Probe=preload("res://tests/gate_reflector_dive.gd")
var shots_dir:=""
var photographed:={}
var verified:=false
var verbose:=false


func _snap(tag:String)->void:
	if shots_dir.is_empty() or photographed.has(tag):return
	photographed[tag]=true
	dive.view.queue_redraw()
	dive.view._overlay.queue_redraw()
	for frame in 2:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_check(get_viewport().get_texture().get_image().save_png(shots_dir.path_join(tag+".png"))==OK,"Save image "+tag)


func _check_arm(d)->void:
	if verified:return
	d.sync_save()
	if not _check(Game.storage.write(1,Game.s,true),"Persist active lens"):return
	var after:Dictionary=Game.storage.load_slot(1)
	if not _check(not after.is_empty() and not Game.storage.recovered,"Load lens"):return
	var check_lens=preload("res://game/world/gate_reflector.gd").new()
	check_lens.setup(d,after.dive.get("reflector",{}))
	_check(check_lens.arm==d.reflector.arm and is_equal_approx(check_lens.shield,d.reflector.shield),"Restore current shield")
	_check(is_equal_approx(check_lens.cooldown,d.reflector.cooldown),"Restore cooldown")
	for invalid in [{"cooldown":-1},{"arm":0},{"shield":5.},{"sequence":-1}]:
		after.dive.reflector=d.reflector.packed().merged(invalid,true)
		_check(not Game.storage._valid(after),"Reject malformed save "+str(invalid))
	verified=true


func _round(delay:int,keys:Array)->Dictionary:
	if not _check(Game.read_slot(2) and not Game.storage.recovered,"Read gate snapshot"):return {}
	var d=Probe.new()
	dive=d
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	d.delay=delay
	var using:=not keys.is_empty()
	var lens=d.reflector
	_check(not lens.use(d) and lens.packed().is_empty(),"No interaction before entry")
	for i in 380:
		if d.fauna.boss_active:break
		_shaft_step(d)
	if not _check(d.fauna.boss_active,"Enter the gate"):return {}
	var m:Dictionary=d.fauna.guardian
	var initial:int=m.hp
	var started:float=d.elapsed
	var start_hp:float=d.hp
	var enabled:=0
	var last:=""
	for i in (keys.size() if using else 1800):
		if Game.s.boss_dead or d.hp<=0 or not d.card.is_empty() or not d.fauna.boss_active:break
		var state:String=m.state+":"+m.pattern
		if verbose and last!=state:
			print("CAST ",delay," ",using," ",i," ",state," pos ",d.actor-d.center_of(d.cave.vault)," hp ",d.hp," boss ",m.hp)
		last=state
		if using and lens.ready(d) and m.timer<=.44:
			var p:Vector2=lens.point(d,lens.charging(d))
			_check(lens.tip(d,p)!="" and not lens.use(d,p+Vector2.UP*41),"Hover and reject a distant click")
			await _snap("01-telegraph")
			var before:int=m.hp
			_press(d,KEY_E)
			_check(lens.shield>0 and not lens.use(d) and m.hp==before,"Arm only once without damaging guardian")
			_check(not lens.block(d,26.,d.actor,"共鸣震爆") and not lens.block(d,13.,d.actor,"熔岩灼伤"),"No resonance or environment immunity")
			_check_arm(d)
			enabled+=1
			await _snap("02-armed")
		var count:int=d.reflected
		if using:d.replay(keys[i])
		else:Pilot.run(d,DT,false)
		if d.reflected>count:
			_check(not lens.use(d) and lens.shield<=0. and lens.cooldown>0.,"Absorb one direct attack")
			await _snap("03-impact")
	if not using:_check(lens.packed().is_empty(),"Inactive device adds no save data")
	var result:={"latency":delay,"enabled":using,"engaged":enabled,"blocked":d.reflected,"received":d.impacts,"damage":snappedf(d.lost,.01),"start":start_hp,"hp":snappedf(d.hp,.01),"shots":d.shots,"landed":d.landed,"boss_total":initial,"boss_left":m.hp,"core":Game.count("core",true)>0,"seconds":snappedf(d.elapsed-started,.001),"hits":d.events}
	print("GATE PAIR ",JSON.stringify(result))
	result.keys_pressed=d.tape
	d.free()
	return result


func _campaign()->bool:
	var source:=""
	var delays:=[0,8,16]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--door="):source=arg.trim_prefix("--door=")
		if arg.begins_with("--delay="):delays=[arg.trim_prefix("--delay=").to_int()]
		if arg=="--trace":verbose=true
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots_dir=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots_dir)
	if source.is_empty():return await _export()
	if not _check(DirAccess.copy_absolute(source,ProjectSettings.globalize_path(Game.storage._path(2)))==OK,"Copy snapshot"):return false
	for lag in delays:
		var before:Dictionary=await _round(lag,[])
		if before.is_empty():return false
		var after:Dictionary=await _round(lag,before.keys_pressed)
		if after.is_empty():return false
		_check(before.start==after.start and before.boss_total==after.boss_total,"Same entry stats")
		_check(before.keys_pressed.slice(0,after.keys_pressed.size())==after.keys_pressed,"Replay control tape")
	return _check(verified,"Use the deflector at least once")
