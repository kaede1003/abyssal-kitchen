extends "res://tests/story_campaign.gd"
## --reef-slots=/folder/reef replays the actual pre-city morning.
## --before=/absolute/file.sav keeps the untouched 96m approach. Use
## --restore=/absolute/file.sav to repeat that exact trial with rendering.
const Driver=preload("res://tests/reef_nest_inputs.gd")
var shots:=""
var trace:=false


func _mount_nest()->void:
	dive=Dive.new()
	dive.size=Vector2(1440,810)
	add_child(dive)
	dive.set_physics_process(false)


func _reload_nest()->bool:
	dive.sync_save()
	if not _check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Live brood restore"):return false
	dive.free()
	_mount_nest()
	return true


func _photo_nest(tag:String)->void:
	if shots.is_empty():return
	dive.view.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_check(get_viewport().get_texture().get_image().save_png(shots.path_join(tag+".png"))==OK,"Image "+tag)


func _campaign()->bool:
	var before:=""
	var restore:=""
	var source:=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--before="):before=arg.trim_prefix("--before=")
		if arg.begins_with("--restore="):restore=arg.trim_prefix("--restore=")
		if arg.begins_with("--reef-slots="):source=true
		if arg=="--trace":trace=true
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	if restore.is_empty():
		if source:
			var snap=ReefInputs.snapshots(self)
			snap.first=3
			if not _check(snap.resume(self),"Paid reef morning"):return false
		else:
			Game.new_game("story",42)
			Game.go("base")
			Game.s.repaired=2
			Game.s.protection={"bit":7,"lamp":3,"rod":3,"shell":3,"mask":3,"jet":3}
			for k in Game.s.gear:Game.s.gear[k]=4
			Dive.Arsenal.fit(Game.s,"pulse",[],3)
			Game.s.day=2
			Game.s.total_days=2
			Game.s.world.atlas.reef={"0":{"day":1,"choice":1},"1":{"day":1,"choice":1}}
		if Game.s.world.district!=8 and not _check(Game.move_district(8),"Berth 8"):return false
		if not await _enter(80):return false
		if not _check(not dive.reef.parts[4].use(dive),"Remote operation refused"):return false
		if not await _reach(dive,Game.Reef.nest(Game.s),true):return false
		dive.sync_save()
		if not _check(Game.storage.write(1,Game.s,true),"Pre-nest checkpoint"):return false
		if not before.is_empty():
			_check(DirAccess.copy_absolute(ProjectSettings.globalize_path(Game.storage._path(1)),before)==OK,"Rewindable descent")
	else:
		if not _check(DirAccess.copy_absolute(restore,ProjectSettings.globalize_path(Game.storage._path(1)))==OK and Game.read_slot(1),"Original physical approach"):return false
		_mount_nest()
	var nest=dive.reef.parts[4]
	var start:float=dive.elapsed
	var initial:=int(Game.s.stats.get("kills",0))
	print("NEST START ",dive.actor," day ",Game.s.day," t ",start," hp ",dive.hp," O2 ",dive.oxygen," ",dive.exposure," ",Game.Reef.loadout(Game.s))
	if not _check(nest.task.is_empty() and not Game.s.world.atlas.has("nest_cleared"),"No automatic activation"):return false
	await _photo_nest("nest")
	_press(dive,KEY_E)
	if not _check(nest.task.has("live") and nest.task.live!=0,"E calls genuine fauna"):return false
	await _photo_nest("swarm")
	dive.sync_save()
	var bad:=Game.s.duplicate(true)
	bad.dive.reef["4"].live=0
	_check(not Game.storage._valid(bad),"Missing live wing is not a kill")
	var restored:=false
	var flare:=false
	var pod:=false
	var retreat:="--retreat" in OS.get_cmdline_user_args()
	for frame in 1200:
		if dive.hp<=0 or not dive.card.is_empty() or nest.task.returning:break
		if trace and frame%40==0:print("NEST ",frame," ",dive.actor," ",nest.task," down ",nest._cleared()," hp ",dive.hp)
		if not pod and nest.pod_ready() and dive.actor.distance_to(nest.pod())<23.:
			pod=true
			await _photo_nest("pod")
		Driver.step(dive,nest.site)
		if not flare and not dive.reef.gun.flares.is_empty():
			flare=true
			await _photo_nest("volley")
		if not restored and nest._cleared()>0:
			var live:int=nest.task.live
			if not _reload_nest():return false
			nest=dive.reef.parts[4]
			if not _check(nest.task.live==live,"Live identifiers survive restart"):return false
			restored=true
			if retreat:
				var cleared:int=nest._cleared()
				var kills:int=Game.s.stats.kills
				for tick in 180:
					dive.advance(DT,0,false,true)
					if nest.task.is_empty():break
				if not _check(nest.task.is_empty() and Game.s.stats.kills==kills,"Retreat moves surviving bats out without drops"):return false
				if not _reload_nest():return false
				nest=dive.reef.parts[4]
				if not await _reach(dive,nest.site,true):return false
				if not _check(nest.task.is_empty() and nest._cleared()==cleared,"A second arrival preserves defeat history"):return false
				if not _check(nest.use(dive,nest.roost()) and (nest.task.live&cleared)==0,"No second drop on resumed hunt"):return false
				print("NEST RETREAT ",cleared," live ",nest.task.live)
	if not _check(restored and nest.task.get("returning",false) and nest._cleared()==31,"Drill threads and claim crystal wings"):return false
	if not _check(int(Game.s.stats.kills)>=initial+5 and not Game.s.world.atlas.reef.has("4"),"Five combat defeats before collection"):return false
	print("NEST TIME ",dive.elapsed-start," hp ",dive.hp," O2 ",dive.oxygen," kills ",int(Game.s.stats.kills)-initial)
	if not _reload_nest():return false
	dive.reef.land(Game,true)
	if not _check(not Game.s.world.atlas.reef.has("4"),"No reward on death"):return false
	_press(dive,KEY_R)
	_press(dive,KEY_ENTER)
	for frame in 90:
		if Game.s.phase=="base":break
		dive._physics_process(DT)
	return _check(Game.s.phase=="base" and Game.Reef.nest(Game.s).done and Game.storage._valid(Game.s),"Bank once after recall")
