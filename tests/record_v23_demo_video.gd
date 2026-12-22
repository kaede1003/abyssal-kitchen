extends Node
## Records a live 1280x720 @ 30fps H.264 MP4 gameplay demo video directly from Godot's OpenGL3
## renderer showcasing all v0.23.0 Art Redesign v2 upgrades and stride-locked Chef animation.
## Usage:
##   xvfb-run -a -s "-screen 0 1440x810x24" godot --rendering-driver opengl3 --windowed \
##     --resolution 1440x810 --audio-driver Dummy res://tests/record_v23_demo_video.tscn \
##     -- --movie=/abs/path/demo.mp4

const Title = preload("res://game/screen/title.gd")
const Camp = preload("res://game/screen/camp.gd")
const Dive = preload("res://game/world/expedition.gd")
const Dinner = preload("res://game/food/dinner.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const UI = preload("res://game/ui/ui.gd")

const FPS := 30
const DIM := Vector2i(1280, 720)

var root_ctrl: Control
var movie_path := ""
var encoder: Dictionary = {}
var pipe: FileAccess
var frames := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--movie="):
			movie_path = arg.trim_prefix("--movie=")
	if movie_path.is_empty():
		push_error("Missing --movie=/abs/path.mp4")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(movie_path.get_base_dir())
	L10n._activate("zh_CN")
	Game.test_mode = true
	Game.settings.motion = true
	Game.settings.hints = true
	Sound.set_levels(0, 0, 0)
	root_ctrl = Control.new()
	root_ctrl.size = Vector2(1440, 810)
	root_ctrl.theme = UI.make_theme()
	add_child(root_ctrl)
	encoder = OS.execute_with_pipe("ffmpeg", PackedStringArray([
		"-nostdin", "-hide_banner", "-loglevel", "error", "-threads", "2",
		"-f", "rawvideo", "-pix_fmt", "rgba", "-video_size", "%dx%d" % [DIM.x, DIM.y],
		"-framerate", str(FPS), "-i", "pipe:0", "-an",
		"-vf", "scale=in_w:in_h:out_color_matrix=bt709,format=yuv420p", "-colorspace", "bt709",
		"-c:v", "libx264", "-preset", "veryfast", "-crf", "18",
		"-movflags", "+faststart", "-y", movie_path
	]), true)
	if not encoder.has("stdio"):
		push_error("Failed to launch ffmpeg")
		get_tree().quit(1)
		return
	pipe = encoder.stdio
	call_deferred("_record")


func _mount(node: Node) -> void:
	for c in root_ctrl.get_children():
		root_ctrl.remove_child(c)
		c.queue_free()
	root_ctrl.add_child(node)


func _put_tile(dive, x: int, y: int, kind: String) -> void:
	var idx: int = y * dive.cave.width + dive.cave.half_width + x
	dive.cave._grid[idx] = kind
	if kind in ["water", "swamp", "lava"]:
		dive.cave.physics.liquid[idx] = dive.cave.physics.FULL
	else:
		dive.cave.physics.liquid.erase(idx)
	dive.cave._changed(idx)


func _capture_frame() -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_size() != DIM:
		img.resize(DIM.x, DIM.y, Image.INTERPOLATE_LANCZOS)
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	pipe.store_buffer(img.get_data())
	frames += 1


func _record() -> void:
	var dt := 1.0 / float(FPS)

	# ACT 1: Title Screen (2.5s = 75 frames)
	Game.new_game("story", 42)
	var title := Title.new()
	_mount(title)
	for _i in 75:
		title._process(dt)
		await _capture_frame()

	# ACT 2: Camp Apron — Smooth Stride-Locked Walk East, Jump & Land, Walk West, Ornate Brass Dial Dawn->Dusk (8.0s = 240 frames)
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.day = 3
	Game.s.credits = 620
	Game.s.rep = 34
	Game.s.shop.hangar = 1
	Game.s.shop.guard = 1
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	surf.minutes = 490.0 # 08:10 Morning
	surf.player_x = -6.5
	var camp := Camp.new()
	_mount(camp)
	SurfaceWorld.spawn_visitor(camp.visitors_mgr, "caravan_trader", -1)
	SurfaceWorld.spawn_visitor(camp.visitors_mgr, "quest_scholar", 1)
	for v in camp.visitors_mgr.visitors:
		v.state = "waiting"
		v.x = v.stop_x
		v.wait_left = v.wait_total * 0.85
	camp.view._prev_px = -6.5
	camp.view._has_prev_px = true
	camp.view._walk_phase = 0.0
	var sky_period := float(Game.PlanetSky.period(Game.s))
	for i in 240:
		# Sweep day clock smoothly from 08:10 -> 18:45 so Celestial Dial, sky backdrop & weather clock animate together!
		surf.minutes = lerpf(490.0, 1125.0, float(i) / 239.0)
		Game.s.world.atlas[Game.PlanetSky.KEY] = roundi((surf.minutes / 1440.0) * sky_period)
		if i >= 12 and i < 84:
			camp.step_surface(1, dt)
			camp.view.moving = true
		elif i == 84:
			camp.view.moving = false
			camp.jump_surface()
		elif i > 84 and i < 120:
			camp.step_surface(1, dt * 0.45)
			camp.view.moving = (camp.view.jump_y <= 0.5)
		elif i >= 126 and i < 194:
			camp.step_surface(-1, dt)
			camp.view.moving = true
		elif i == 194:
			camp.view.moving = false
			camp.jump_surface()
		else:
			camp.view.moving = false
		camp._process(dt)
		camp.view._process(dt)
		await _capture_frame()

	# ACT 3: Deep Abyssal Excavation — Stride-Locked Cave Run, Glowing Cracks, Water Pool & Weapon Impact VFX (9.5s = 285 frames)
	Game.new_game("story", 42)
	Game.s.day = 4
	Game.s.gear.drill = 3
	Game.s.gear.rope = 2
	Game.s.gear.air = 2
	Game.s.weapon = "blade"
	Game.go("dive")
	var dive := Dive.new()
	_mount(dive)
	dive.set_physics_process(false)
	for _k in 3:
		await get_tree().process_frame
	# Sculpt rich subterranean gallery with water basin, glowing ore/crystal/relic veins, and clean cavern floor
	var cx := 0
	var cy := 9
	for dy in range(-2, 4):
		for dx in range(-6, 7):
			if dy == 3:
				_put_tile(dive, cx + dx, cy + dy, "stone")
			elif dy == 2 and dx >= 2 and dx <= 4:
				_put_tile(dive, cx + dx, cy + dy, "water")
			elif absi(dx) <= 5 and dy <= 1:
				_put_tile(dive, cx + dx, cy + dy, "air")
			elif dy == 2 and dx < 2:
				_put_tile(dive, cx + dx, cy + dy, "stone")
			elif dy == 2 and dx > 4:
				_put_tile(dive, cx + dx, cy + dy, "stone")
	_put_tile(dive, cx - 6, cy, "ore")
	_put_tile(dive, cx - 6, cy + 1, "crystal")
	_put_tile(dive, cx + 6, cy, "relic")
	_put_tile(dive, cx + 6, cy + 1, "ore")
	_put_tile(dive, cx - 2, cy - 2, "cap")
	_put_tile(dive, cx + 2, cy - 2, "crystal")
	for sy in range(0, 17):
		for sx in range(-10, 11):
			var idx: int = sy * dive.cave.width + dive.cave.half_width + sx
			if idx >= 0 and idx < dive.seen.size():
				dive.seen[idx] = 1
	var floor_y := dive.center_of(Vector2i(cx, cy + 1)).y + 2.0
	var start_x := dive.center_of(Vector2i(cx - 4, cy + 1)).x
	dive.climbing = false
	dive.rope.center = Vector2(start_x, floor_y)
	dive.grounded = true
	dive.facing = 1
	dive.vel = Vector2.ZERO
	dive._update_position()
	dive._reveal(dive.tile_at(dive.actor))
	dive.view._focus = dive.view._target()
	dive.view.cam = dive.view._focus.round()
	dive.view._prev_actor_x = dive.actor.x
	dive.view._has_prev_actor = true
	for i in 285:
		dive.elapsed += dt
		if i < 65:
			# Smooth stride-locked cave run right across stone floor
			dive.facing = 1
			dive.vel = Vector2(88.0, 0.0)
			dive.rope.center.x += 88.0 * dt
			dive.grounded = true
			dive.drill_cell = dive.NONE
			dive.firing = 0.0
		elif i < 125:
			# Jump cleanly over the turquoise water pool & land on the far bank!
			var ju := float(i - 65) / 60.0
			dive.facing = 1
			dive.rope.center.x += 72.0 * dt
			dive.rope.center.y = floor_y - sin(ju * PI) * 28.0
			dive.vel = Vector2(72.0, -cos(ju * PI) * 140.0)
			dive.grounded = (i >= 122)
			if i == 122:
				dive.view._landing_at = dive.elapsed
		elif i < 195:
			# Drill into glowing relic vein on east wall with glowing cracks & hot sparks!
			dive.rope.center.y = floor_y
			dive.grounded = true
			dive.vel = Vector2.ZERO
			dive.facing = 1
			dive.aim = Vector2(1.0, -0.15).normalized()
			var target := Vector2i(cx + 6, cy + 1)
			dive.drill_cell = target
			dive.drill_part = clampf(float(i - 125) / 66.0, 0.05, 0.98)
			dive.impact.contact(dive, target, "ore", false)
			if i == 192:
				dive.impact.shatter(dive, target, "ore", false)
				_put_tile(dive, target.x, target.y, "air")
				dive.view.quake(1.2)
		elif i < 245:
			# Stride-locked run back West + Weapon blade slash & pulse impact showcase!
			dive.drill_cell = dive.NONE
			dive.facing = -1
			dive.vel = Vector2(-88.0, 0.0)
			dive.rope.center.x -= 88.0 * dt
			dive.grounded = true
			if i == 215:
				dive.firing_weapon = "blade"
				dive.firing_side = -1
				dive.firing_pitch = 0.0
				dive.firing_duration = 0.28
				dive.firing = 0.28
				dive.view.weapon_fx({"id": "blade", "reach": 42.0}, Vector2.LEFT, PackedVector2Array([dive.actor, dive.actor + Vector2(-42, 0)]))
				dive.view.impact(dive.actor + Vector2(-30, -6), Vector2.LEFT, "blade", Color("ffaa48"), 1.35, 0.26, dive.actor, true)
			if dive.firing > 0.0:
				dive.firing = maxf(0.0, dive.firing - dt)
		else:
			# Pulse rifle discharge with luminous cyan beam & wall sparks!
			dive.vel = Vector2.ZERO
			dive.facing = -1
			if i == 252:
				Game.s.weapon = "pulse"
				dive.firing_weapon = "pulse"
				dive.firing_side = -1
				dive.firing_pitch = -0.08
				dive.firing_duration = 0.24
				dive.firing = 0.24
				var hit_p := dive.actor + Vector2(-72, -10)
				dive.view.weapon_fx({"id": "pulse", "reach": 76.0}, Vector2.LEFT, PackedVector2Array([dive.actor + Vector2(0, -6), hit_p]))
				dive.view.impact(hit_p, Vector2.LEFT, "pulse", Color("66f2ff"), 1.15, 0.24, dive.actor, true)
			if dive.firing > 0.0:
				dive.firing = maxf(0.0, dive.firing - dt)
		dive._update_position()
		if i % 3 == 0 or i == 192:
			dive._reveal(dive.tile_at(dive.actor))
		dive.impact.tick(dive, dt)
		dive.view.tick(dt)
		dive.hud.tick(dt)
		dive.view.queue_redraw()
		await _capture_frame()

	# ACT 4: 19:00 Automated Night Diner — Moon Dial, Warm Lanterns, Wok Flame, Eating Guests & Security Guard (7.5s = 225 frames)
	Game.new_game("story", 42)
	Game.s.day = 5
	Game.s.credits = 540
	Game.s.rep = 28
	Game.s.evening = true
	Game.s.shop.hangar = 1
	Game.s.shop.guard = 1
	Game.s.shop.cook = 1
	Game.s.shop.stove = 2
	Game.give("meat", 8)
	Game.give("cap", 8)
	Game.give("spice", 6)
	Game.s.world.atlas[Game.PlanetSky.KEY] = roundi((1230.0 / 1440.0) * float(Game.PlanetSky.period(Game.s)))
	Game.go("dinner")
	var dinner := Dinner.new()
	_mount(dinner)
	for _k in 4:
		dinner._process(dt)
		await get_tree().process_frame
	if dinner.shift.d.stage == "prep":
		dinner._begin()
	# Pre-warm 6 seconds so guests are actively walking in, sitting, cooking, and eating!
	for _k in 90:
		dinner._process(0.065)
	for i in 225:
		if i >= 95 and i < 175:
			dinner.room._guard_goal = 0.92
			dinner.room.security = move_toward(dinner.room.security, 0.92, dt * 1.4)
		else:
			dinner.room._guard_goal = 0.0
			dinner.room.security = move_toward(dinner.room.security, 0.0, dt * 1.2)
		dinner._process(dt * 1.35)
		await _capture_frame()

	pipe.close()
	var deadline := Time.get_ticks_msec() + 30000
	while OS.is_process_running(encoder.pid) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await Sound.shutdown()
	print("DEMO VIDEO OK · %d frames (%.1fs) -> %s" % [frames, float(frames) / float(FPS), movie_path])
	get_tree().quit(0)
