extends Node
## Test against the actual sky sampler. No wall-clock or UI frame count
## is a source of time. Optional --shots=/absolute/path exports the HUD.
const Ship=preload("res://game/screen/camp.gd")
const Meter=preload("res://game/screen/sky_meter.gd")
const Sun=preload("res://game/core/planet_sky.gd")
const UI=preload("res://game/ui/ui.gd")
var checks:=0
var failures:=0
var folder:=""


func verify(condition:bool,why:String)->void:
	checks+=1
	if not condition:
		failures+=1
		push_error(why)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			folder=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
	Game.storage.folder="user://dial-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.new_game("story",42)
	Game.go("base")
	L10n._activate("zh_CN")
	var camp:=Ship.new()
	camp.theme=UI.make_theme()
	camp.size=UI.RECT.size
	add_child(camp)
	camp.view.set_process(false)
	camp.set_process(false)
	var hud:=camp.hud
	var tab:Button=hud.get_node("Atmosphere")
	var meter:Meter=tab.get_child(0)
	var profile:=Rect2(18,13,437,96)
	verify(profile.encloses(tab.get_rect()),"Right edge of profile")
	for name in ["Planet","Guestbook","Profile"]:
		if hud.has_node(name):verify(not tab.get_rect().intersects(hud.get_node(name).get_rect()),"No overlap with "+name)
	var shifts:=int(Game.s.day)
	for evening in [true,false]:
		Game.s.evening=evening
		for i in 4:
			Game.s.world.atlas[Sun.KEY]=roundi(i*.25*Sun.period(Game.s))
			var state:=Game.s.duplicate(true)
			meter.refresh()
			verify(meter.stamp==["00:00","06:00","12:00","18:00"][i],"Local time at quarter "+str(i))
			verify(meter.twilight==["夜晚","黎明","白昼","黄昏"][i],"Phase independent of shift")
			verify(Game.s==state,"Reading the dial must not mutate the profile")
	var start:=meter.stamp
	for i in 60:meter._process(1./60.)
	verify(start==meter.stamp,"Paused media ticks cannot advance the displayed time")
	Sun.advance(Game.s,600)
	meter._process(.2)
	verify(start!=meter.stamp and Game.s.day==shifts,"Fast-forward playback follows only planetary ticks")
	tab.pressed.emit()
	verify(camp.modal_id=="hangar","The weather instrument opens the hangar")
	camp.close_modal()
	await _climates(camp)
	camp.free()
	_text()
	for f in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(f))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("SKY METER · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))


func _climates(camp:Ship)->void:
	var sheet:=Image.create(3*448,8*104,false,Image.FORMAT_RGBA8)
	for id in 8:
		if id>0:
			for n in range(10,100):
				if Game.Records.travel_climate(n,n%3)==id:
					Game.new_game("endless",n)
					break
		verify(Game.s.climate==id,"Use the same planet as the sky reel")
		camp.rebuild()
		var tab:Button=camp.hud.get_node("Atmosphere")
		var meter:Meter=tab.get_child(0)
		var have:={}
		var origin:=roundi(Sun.period(Game.s)*float(id%4)/4.)
		for t in range(0,Sun.period(Game.s)*2,60):
			Game.s.world.atlas[Sun.KEY]=origin+t
			meter.refresh()
			if have.has(meter.level):continue
			verify(meter.level in [0,1,2],"Match climate level")
			verify(tab.get_meta("hover_text").contains(Sun.WEATHER[id][meter.level]),"Tooltip follows the front")
			verify(tab.get_meta("hover_text").contains("机库停运")!=Game.s.protected_sky,"Preserve climate protection")
			have[meter.level]=true
			if not folder.is_empty():
				camp.view.queue_redraw()
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var img:=get_viewport().get_texture().get_image()
				if id==0 and meter.level==0:verify(img.save_png(folder.path_join("Camp.png"))==OK,"Full screenshot")
				img.resize(1440,810,Image.INTERPOLATE_LANCZOS)
				img.convert(sheet.get_format())
				sheet.blit_rect(img,Rect2i(12,9,448,104),Vector2i(448*meter.level,104*id))
			if have.size()==3:break
		verify(have.size()==3,"Reached all three fronts on climate "+str(id))
	if not folder.is_empty():verify(sheet.save_png(folder.path_join("Meter.png"))==OK,"All climates")


func _text()->void:
	for lang in L10n.CODES:
		if lang=="zh_CN":continue
		L10n._activate(lang)
		for group in Sun.WEATHER:
			for word in group:
				var translated:=L10n.t(word)
				var px:=L10n.fit(UI.FONT,translated,125,21)
				verify(UI.FONT.get_string_size(translated,0,-1,px).x<=125,"Word must fit "+lang+" "+translated)
				if lang not in ["ja","zh_TW"]:verify(translated!=word,"Missing climate translation "+lang+" "+word)
	L10n._activate("zh_CN")
