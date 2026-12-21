extends Node
## godot --resolution 1440x810 res://tests/shrine_art.tscn -- out=/tmp/shrine
const Dive=preload("res://game/world/expedition.gd")
const Art=preload("res://game/world/shrine_art.gd")
var checks:=0
var failures:=0
var shots:=""


func check(ok:bool,text:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(text)


func _capture(id:String)->void:
	if shots.is_empty() or DisplayServer.get_name()=="headless":return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(id+".png"))==OK,"Capture "+id)


func _ready()->void:
	Game.test_mode=true
	Game.settings.hints=true
	Game.settings.autopause=false
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):shots=arg.trim_prefix("out=")
	if not shots.is_empty():DirAccess.make_dir_recursive_absolute(shots)
	_locales()
	Game.new_game("story",107)
	Game.s.tide_shell=1
	Game.go("base")
	Game.start_dive()
	var d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	await get_tree().process_frame
	check(not Art.marker(d).is_finite(),"No cue at the surface")
	await _hall(d)
	d.queue_free()
	await Sound.shutdown()
	check(checks>=20,"All checks ran")
	print("Resonance: ",checks," checks, ",failures," failures")
	get_tree().quit(int(failures>0))


func _locales()->void:
	var first:="4  唤潮螺  ·  在地下 80 米以深的大型遗迹召唤守卫"
	var texts:=[preload("res://game/world/free_guard.gd").SHRINE_HINT,
		first+"\n5  切换召唤目标",first+"\n手采晶矿或击败精英可补充唤潮螺","到站前，离井 6 米横钻岩壁"]
	texts.append_array(preload("res://game/world/wind_current.gd").PERKS.values())
	for code in L10n.CODES:
		if code=="zh_CN":continue
		L10n._activate(code)
		for source in texts:
			var translated:=L10n.t(source)
			check(translated!=source and translated.count("\n")==source.count("\n"),code+" "+source)
	L10n._activate("zh_CN")


func _hall(d)->void:
	# This is a render fixture, never a navigation input. Put a short local
	# winch inside a generated deep hall without modifying its layout.
	var center:=Vector2.INF
	for room in d.cave.sites.rooms:
		if room.micro or room.origin.y<80:continue
		var cell:Vector2i=room.origin+Vector2i(6*room.dir,4)
		var place:=Dive.center_of(cell-Vector2i(3*room.dir,0))
		if not d.rope.fits(place) or not d.rope.clear(place,Dive.center_of(cell)):continue
		var anchor:=place+Vector2.UP*40
		if not d.rope.clear(anchor,place):continue
		d.rope.setup(d.cave,anchor,90,[[place.x,place.y]])
		d._update_position()
		if not Art.marker(d).is_finite():continue
		center=Dive.center_of(cell)
		break
	check(center.is_finite(),"Found an eligible deep hall")
	if not center.is_finite():return
	d.view._focus=d.view._target()
	d.view.tick(1./60.)
	d.hud.tick(1./60.)
	check(Art.marker(d)==center,"Offer at visible shrine centre")
	await _capture("01-offer")
	var tile:=Dive.tile_at(center)
	var k:int=tile.y*d.cave.width+tile.x+d.cave.half_width
	d.sight.visible[k]=0
	check(not Art.marker(d).is_finite(),"No cue on remembered tiles")
	d.sight.visible[k]=1
	var wall:=Dive.tile_at((center+d.actor)*.5)
	var old:String=d.cave.tile(wall.x,wall.y)
	d.cave._put(wall.x,wall.y,"rock")
	check(not Art.marker(d).is_finite(),"No cue through a new wall")
	d.cave._put(wall.x,wall.y,old)
	Game.s.tide_shell=0
	check(not Art.marker(d).is_finite(),"No cue with an empty conch")
	Game.s.tide_shell=1
	Game.settings.hints=false
	check(not Art.marker(d).is_finite(),"No cue with hints turned off")
	Game.settings.hints=true
	check(d.summon_guard(),"Summon from the shown site")
	Game.s.tide_shell=1
	check(not Art.marker(d).is_finite(),"No duplicate cue during a fight")
	d.view.tick(1./60.)
	d.hud.tick(1./60.)
	await _capture("02-summoned")
