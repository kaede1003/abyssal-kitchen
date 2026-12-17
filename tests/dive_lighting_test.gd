extends SceneTree
## Optional GPU proof. The first frames are live seed-42 play. The subsequent
## lighting studies move only the photo rig to existing pools in that world.
## godot --script res://tests/dive_lighting_test.gd -- out=/path
var d
var game
var out := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)


func _run() -> void:
	game=root.get_node("Game")
	game.test_mode=true
	game.settings.autopause=false
	root.get_node("Sound").set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):out=arg.trim_prefix("out=")
	if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
	game.new_game("story",42)
	game.go("base")
	game.start_dive()
	d=load("res://game/world/expedition.gd").new()
	d.size=Vector2(1440,810)
	root.add_child(d)
	d.set_physics_process(false)
	for i in 140:
		d.advance(1.0/60.0,0,true,false,Vector2.DOWN)
		if d.grounded and d.depth>=6:break
	for i in 105:
		d.advance(1.0/60.0,0,false,false,Vector2.ZERO,d.fauna.assist(Vector2.LEFT),true)
	var before: Dictionary = d.cave.physics.falling.duplicate(true)
	var mobs: Array = d.fauna.packed()
	var rig: Array = d.rope.packed()
	_check(d.view._pilot.name=="Pilot","Native pilot layer")
	_check(d.view._pilot.get_index()<d.view._overlay.get_index(),"Fluid veneer above pilot")
	_check(d.view._wild.get_index()<d.view._cable_layer.get_index(),"Cable crosses wildlife")
	_check(d.view._cable_layer.get_index()<d.view._hostiles.get_index(),"Enemies above cable")
	if DisplayServer.get_name()!="headless":
		d.hud.visible=false
		d.view.get_node("SurveyFilter").visible=false
		d.view.get_node("UndergroundFrame").visible=false
		d.seen.fill(1)
		d.sight.visible.fill(1)
		var live:=await _snap("active")
		var fixed:=await _snap("repeat")
		_check(live.get_data()==fixed.get_data(),"Stable pixels on identical redraw")
		_check(d.view._wild.get_child_count()>0 and d.view._hostiles.get_child_count()>0,"Visible living actors")
		_check(before==d.cave.physics.falling and mobs==d.fauna.packed() and rig==d.rope.packed(),"No simulation changes during rendering")
		_benchmark()
		d.view._cable_layer.hide()
		d.grounded=false
		for kind in ["water","lava"]:
			var anchor:=_pool(kind)
			_check(anchor!=Vector2.ZERO,"Seed 42 includes "+kind)
			if anchor==Vector2.ZERO:continue
			for level in ([0.0,24.0] if kind=="water" else [-11.0]):
				d.rope.center=anchor+Vector2(0,level)
				d.rope.hose.mount=d.actor
				d.view.cam=(d.actor-Vector2(240,128)).round()
				await _snap(kind+"-"+str(roundi(level)))
				if kind=="water":
					var banks:Vector4=d.view._pilot.shade.get_shader_parameter("banks")
					_check(banks.y-d.view.cam.y<=128.5,"Surface follows actual fill height")
					_check(is_equal_approx(banks.y,anchor.y),"Stage-aligned water boundary")
	d.free()
	await root.get_node("Sound").shutdown()
	print("DIVE LIGHT · %d checks | %d failed" % [checks,failures])
	quit(1 if failures else 0)


func _pool(kind: String) -> Vector2:
	for y in range(1,47):
		for x in range(-6,7):
			if d.cave.tile(x,y)!=kind or d.cave.tile(x,y-1)!="air":continue
			if kind=="water" and d.cave.tile(x,y+1)!=kind:continue
			if d.cave.fluid_level(x,y)<.8:continue
			return Vector2((x+.5)*20,roundf((y+1-d.cave.fluid_level(x,y))*20))
	return Vector2.ZERO


func _snap(name: String) -> Image:
	d.view.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var shot:=root.get_texture().get_image()
	if not out.is_empty():
		_check(shot.save_png(out.path_join(name+".png"))==OK,name)
	return shot


func _benchmark() -> void:
	var begin:=Time.get_ticks_usec()
	var actors := 0
	var clock:float=d.elapsed
	for i in 180:
		d.elapsed=clock+i/60.0
		var field=d.view._light
		field.gather(d,d.view.cam)
		actors=1
		field.prepare(d.view._pilot,d,d.view.cam,d.actor,Vector2(8,11))
		for layer in [d.view._wild,d.view._hostiles]:
			for a in layer.get_children():
				if not a.visible:continue
				field.prepare(a,d,d.view.cam,a.m.p,Vector2(9,9))
				actors+=1
	d.elapsed=clock
	print("Visible lighting pass · %d actors · %.2f µs per frame" % [actors,(Time.get_ticks_usec()-begin)/180.0])
