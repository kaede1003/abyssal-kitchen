extends Control
const UI=preload("res://game/ui/ui.gd")
const Options=preload("res://game/ui/menu.gd")
const Dive=preload("res://game/world/expedition.gd")
const HUD=preload("res://game/world/dive_hud.gd")
var screen:Control
var checks:=0
var failed:=0
var folder:=""


func verify(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(note)


func snapshot(id:String)->void:
	if folder.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	verify(get_viewport().get_texture().get_image().save_png(folder.path_join(id+".png"))==OK,"Capture "+id)


func ledgers()->void:
	var save:=Game.s.duplicate(true)
	verify(Game.storage._valid(save),"Current save")
	for id in ["kit","invited","regulars","freight"]:
		save.erase(id)
	save.world.continent.erase("routes")
	verify(Game.storage._valid(save),"Compatible earlier voyage")
	var damaged:=save.duplicate(true)
	damaged.world.continent.routes=7
	verify(not Game.storage._valid(damaged),"Do not silently change future landforms")
	for bad in [{"regulars":false},{"regulars":{"mole":{"visits":1,"chapter":4,"last_dish":"soup"}}},
		{"invited":"missing"},{"freight":{"serial":9,"active":{"lane":-1},"cards":{}}},
		{"solar":{"contacts":{"1-2-3":6}}},{"world":{"landing_catch":{"day":1,"food":{"cap":-1}}}}]:
		damaged=save.duplicate(true)
		damaged.merge(bad,true)
		verify(not Game.storage._valid(damaged),"Discard invalid ledger "+str(bad))
	var dir:="user://captain-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	Game.storage.folder=dir
	verify(Game.storage.write(1,save,true) and Game.storage.write(1,save),"Healthy backup")
	var record:=JSON.stringify(damaged)
	var file:=FileAccess.open(Game.storage._path(1),FileAccess.WRITE)
	file.store_line(record.sha256_text())
	file.store_string(record)
	file.close()
	verify(Game.read_slot(1) and Game.storage.recovered and Game.s.world.has("continent"),"Recover last playable ledger")
	for path in DirAccess.get_files_at(dir):DirAccess.remove_absolute(dir.path_join(path))
	DirAccess.remove_absolute(dir)


func origins()->void:
	var title:=preload("res://game/screen/title.gd").new()
	UI.place(self,title,UI.RECT)
	title._start_mode("endless")
	title._look_ok(0)
	var ship=title.modal
	verify(ship.choose_origin and ship.departure_seed==0,"Endless starts random")
	for climate in 8:
		for j in 16:
			var key:=preload("res://game/field/hangar.gd").starting_seed(climate)
			verify(key>0 and Game.Records.travel_climate(key,key%3)==climate,"Target matching seed")
		ship._buttons["climate"+str(climate)].pressed.emit()
		verify(ship.departure_seed>0 and ship.climate==climate,"Choose from the weather bar")
	ship._home()
	verify(ship.departure_seed==0,"Return to random selection")
	ship._weather(3)
	await snapshot("departure")
	var selected:int=ship.departure_seed
	ship._accept()
	verify(Game.s.seed_id==selected and Game.s.climate==3 and Game.s.biome==2,"Fly to the advertised ice planet")
	title._start_mode("story")
	title._look_ok(0)
	title.modal._weather(7)
	verify(title.modal.departure_seed==0,"Story hangar remains a preview")
	title.modal._accept()
	verify(Game.s.mode=="story" and Game.s.seed_id==42,"Preserve the crash site")
	title.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			folder=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
	Game.new_game("endless",51)
	ledgers()
	await origins()
	Game.new_game("story")
	Game.go("base")
	Game.s.gear.armor=4
	Game.s.gear.oxygen=4
	Game.s.repaired=2
	verify(Game.start_dive(),"Embark")
	var d:=Dive.new()
	screen=d
	UI.place(self,screen,UI.RECT)
	d.set_physics_process(false)
	Game.settings.large_text=false
	theme=UI.make_theme()
	var menu:=Options.new()
	UI.place(self,menu,UI.RECT)
	menu.draw_page("settings")
	verify(theme.get_font_size("font_size","TooltipLabel")==18 and HUD.figure_px(28)==28,"Standard readouts")
	var toggle:=menu.find_child("ReadingSize",true,false)
	verify(toggle!=null,"Button is discoverable")
	toggle.pressed.emit()
	verify(Game.settings.large_text and HUD.figure_px(28)==33,"Option updates cockpit")
	verify(theme.get_font_size("font_size","TooltipLabel")==23,"Theme tooltip updated")
	var label:=UI.Hover.new(d,"灯菇　氧气　123")
	verify(label.get_theme_font_size("font_size")==23,"Custom tooltip updated")
	label.free()
	var advance:=UI.FONT.get_string_size("888",HORIZONTAL_ALIGNMENT_LEFT,-1,HUD.figure_px(28)).x
	verify(advance<=65,"Three digits stay off the gauges")
	await snapshot("reading")
	menu.hide()
	for i in 36:d.advance(1.0/60.0,0,true,false,Vector2.DOWN)
	d.hud.queue_redraw()
	await snapshot("large")
	menu._toggle("large_text")
	verify(not Game.settings.large_text and HUD.figure_px(32)==32,"Restore standard text")
	d.hud.queue_redraw()
	await snapshot("standard")
	await get_tree().process_frame
	menu.free()
	d.free()
	await Sound.shutdown()
	print("VOYAGE OPTIONS · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))
