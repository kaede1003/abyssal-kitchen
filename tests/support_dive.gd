extends "res://tests/depth_events.gd"
## Render an auxiliary instrument over a real mid-fight save. The kit is
## equipped in this fixture solely to inspect the HUD and save contract.
const Support=preload("res://game/core/life_support.gd")
const Driver=preload("res://tests/reef_king_inputs.gd")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://support-readout-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0.,0.,0.)
	var source:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dock="):source=arg.trim_prefix("--dock=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":shots=arg.trim_prefix("--shots=")
	if not shots.is_empty():DirAccess.make_dir_recursive_absolute(shots)
	for i in 3:
		if source.is_empty():
			Game.new_game("story")
			Game.go("base")
			Game.s.support={"slot":i,str(i):2}
			if not check(Game.start_dive(),"New dive with kit"):break
		else:
			var state:Dictionary=FileAccess.open(source,FileAccess.READ).get_var()
			state.support={"slot":i,str(i):2}
			if not check(Game.storage.write(1,state,true) and Game.read_slot(1),"Read area"):break
		mount()
		check(d.support.kit==i and d.support.level==2 and d.hud._regions.has("aux"),"Socket at spawn")
		if source.is_empty():
			for n in 5:d.advance(DT)
		else:
			for n in 66:Driver.step(d,d.reef.parts[3].site)
		if not shots.is_empty():
			for n in 2:await get_tree().process_frame
			await RenderingServer.frame_post_draw
			check(get_viewport().get_texture().get_image().save_png(shots.path_join("support%d.png"%i))==OK,"Capture kit")
		d.sync_save()
		var broken:=Game.s.duplicate(true)
		broken.dive.support.charges=6
		check(not Game.storage._valid(broken),"Reject impossible reserve")
		broken=Game.s.duplicate(true)
		broken.dive.support.heat=NAN
		check(not Game.storage._valid(broken),"Reject invalid progress")
		broken=Game.s.duplicate(true)
		broken.support.slot=(i+1)%3
		check(not Game.storage._valid(broken),"Cannot equip unbuilt hardware")
		check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Round trip")
		check(not Support.equip(Game,-1) and not Support.build(Game,i),"Cannot change power circuit underground")
		d.free()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("SUPPORT DIVE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
