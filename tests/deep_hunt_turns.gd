extends "res://tests/deep_hunt_test.gd"
## Follow actual attacks into all three half-health turns. Round-trip the
## warning geometry, then leave it to the ordinary expedition input pilot.


func _turn(index:int)->void:
	planet_id=0
	_init_trial()
	var den:Dictionary=d.fauna.dens.dens[index]
	if not _enter_trial(den,index!=0):
		d.free()
		return
	var recorded:=false
	var threshold:=false
	var m:Dictionary=d.fauna.dens.active
	for i in 3600:
		if not d.fauna.hunting() or d.hp<=0:break
		m=d.fauna.dens.active
		if not m.feral:
			_attack(m,false)
			continue
		if not threshold:
			threshold=true
			check(m.hp==floori(m.total*.5),"Attack stops at the turn "+den.id)
		if not recorded and m.phase==["recoil","flow","cast"][index] and m.timer<=m.duration*.64:
			var before:Dictionary=m.duplicate(true)
			var echo:=Trials.Fight.echo(d.fauna,m)
			var radius:=Trials.Fight.shelter(m)
			await _photo(den.id+"-turn")
			_restore()
			m=d.fauna.dens.active
			check(m.feral and m.target.is_equal_approx(before.target),"Second phase and target survive "+den.id)
			match index:
				0:
					check(absf(m.target.x-m.p.x)>30. and not m.weak,"Ground fissure has a real return path")
				1:
					check(absf(m.tide_end-m.tide_start)>14. and m.p.x!=m.tide_start,"Shelter moves during flow")
					check(radius>35. and radius<54. and is_equal_approx(radius,Trials.Fight.shelter(m)),"Shelter has the same shrinking radius")
				2:
					var restored:=Trials.Fight.echo(d.fauna,m)
					check(m.plates_den==[0,0] and m.weak and echo.size()==2 and restored.size()==2,"Both crystals broken and the echo has a ray")
					if restored.size()==2 and echo.size()==2:
						check(echo[0].is_equal_approx(restored[0]) and echo[1].is_equal_approx(restored[1]),"Echo geometry survives")
			recorded=true
		_attack(m,false)
	check(recorded and m.hp==0 and d.hp>0,"Complete the restored duel "+den.id)
	d.free()


func _first_moth()->void:
	# Select an endless world by the real shuffle before generating its
	# rooms. Only the first slot loses half its health from both wings.
	var selection:Dictionary=Game.s.duplicate(true)
	selection.world.continent.story=false
	for star in range(1,61):
		selection.seed_id=star
		if Trials.routes(selection)[0].id=="moth":
			planet_id=star
			break
	_init_trial()
	var den:Dictionary=d.fauna.dens.dens[0]
	check(den.id=="moth" and den.rank==0,"Shuffled first den")
	if _enter_trial(den,false):
		var m:Dictionary=d.fauna.dens.active
		for i in 1050:
			if m.weak or d.hp<=0:break
			_attack(m,false)
		check(m.plates_den==[0,0] and m.feral and m.hp==m.total-2*m.plate_hp,"Both real crystals break before phase two")
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://den-turns-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	for i in 3:await _turn(i)
	_first_moth()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("DEN TURNS · ",checks," checks | ",errors," failed")
	get_tree().quit(int(errors>0))
