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
	_source_rows()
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
	# The expanded planet places exposed magma well below the original
	# shallow mine. Search the real shaft column down to the last layer.
	for y in range(1,d.cave.depth):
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


func _source_rows()->void:
	# Probe the real generated ore and impact source lists without needing
	# a GPU. A chart bit at the former 97-column index must do nothing.
	var cave=d.cave
	var old_art=cave._art
	var old_visible:PackedByteArray=d.sight.visible
	var old_events:Array=d.view._effects
	var art=cave.Artwork.new()
	cave._art=art
	var field=d.view.Lighting.new()
	var cam:=Vector2(68*20,50*20)
	art._cache(cave,cam)
	var cell:=Vector2i.ZERO
	for candidate in art._lights:
		if not candidate.fluid and candidate.cell.x>48:
			cell=candidate.cell
			break
	_check(cell.x>48,"Seed 42 has a real deposit east of the old half-width")
	var mineral:Vector2=d.center_of(cell)
	var effect:Vector2=d.center_of(Vector2i(74,53))+Vector2(1,3)
	var mark:Vector2i=d.tile_at(effect)
	d.view._effects=[{"kind":"impact","a":effect,"age":.01,"ttl":.35,"force":1.0,"color":Color.RED}]
	d.sight.visible=PackedByteArray()
	d.sight.visible.resize(cave.width*(cave.depth+1))
	for point in [cell,mark]:d.sight.visible[point.y*97+point.x+48]=1
	field.gather(d,cam)
	_check(not field._points.has(mineral) and not field._points.has(effect),"Legacy indices cannot reveal unlit effects")
	d.sight.visible.fill(0)
	for point in [cell,mark]:d.sight.visible[point.y*cave.width+point.x+cave.half_width]=1
	field.gather(d,cam+Vector2.RIGHT*9)
	_check(field._points.has(mineral),"Terrain light uses the active planet stride")
	_check(field._points.has(effect),"Weapon flash uses the active planet stride")
	# The centre 97 columns can still alias an entirely unrelated lit
	# cell farther up the mine when the default stride is hard-coded.
	var middle:=Vector2i(13,53)
	effect=d.center_of(middle)+Vector2(1,3)
	d.view._effects[0].a=effect
	d.sight.visible.fill(0)
	d.sight.visible[middle.y*97+middle.x+48]=1
	field.gather(d,effect-Vector2(240,135))
	_check(not field._points.has(effect),"False positive at the old chart index is rejected")
	d.sight.visible=old_visible
	d.view._effects=old_events
	cave._art=old_art
