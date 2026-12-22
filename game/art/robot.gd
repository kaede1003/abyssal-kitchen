extends RefCounted
## One actor renderer for the lander, dining room, field and portraits.
## Poses use the original 128 × 112 rig with its feet at (61,101). Each
## gameplay art unit corresponds to four pixels in the painted master.
const Weapons=preload("res://game/art/weapon_art.gd")
const Atlas = preload("res://game/art/robot/layout.gd")
const SHEET: Texture2D = preload("res://game/art/robot/components.png")
static var _resolved_sheet: Texture2D
const V23_IDLE: Texture2D = preload("res://game/art/v23/chef/strip_chef_idle.png")
const V23_RUN_DRILL: Texture2D = preload("res://game/art/v23/chef/strip_chef_run_drill.png")
const V23_WALK_FREE: Texture2D = preload("res://game/art/v23/chef/strip_chef_walk_free.png")
const V23_JETPACK: Texture2D = preload("res://game/art/v23/chef/strip_chef_jetpack.png")
const V23_CLEAVER: Texture2D = preload("res://game/art/v23/chef/strip_chef_cleaver_slash.png")
const V23_CLIMB: Texture2D = preload("res://game/art/v23/chef/strip_chef_climb.png")
const V23_AIM: Texture2D = preload("res://game/art/v23/chef/strip_chef_aim.png")
const V23_HURT: Texture2D = preload("res://game/art/v23/chef/strip_chef_hurt.png")
const V23_COOK_0: Texture2D = preload("res://game/art/v23/diner/diner_chef_cook_0.png")
const V23_COOK_1: Texture2D = preload("res://game/art/v23/diner/diner_chef_cook_1.png")
const V23_HATS: Texture2D = preload("res://game/art/v23/chef/hats_4.png")
static var _coat_cache: Dictionary = {}
const COAT_PALETTES := [
	[],
	[Color(52.0/255.0, 134.0/255.0, 138.0/255.0), Color(222.0/255.0, 184.0/255.0, 108.0/255.0)],
	[Color(164.0/255.0, 96.0/255.0, 52.0/255.0), Color(118.0/255.0, 66.0/255.0, 38.0/255.0)],
	[Color(232.0/255.0, 166.0/255.0, 54.0/255.0), Color(178.0/255.0, 112.0/255.0, 34.0/255.0)],
	[Color(244.0/255.0, 238.0/255.0, 218.0/255.0), Color(94.0/255.0, 176.0/255.0, 220.0/255.0)],
	[Color(54.0/255.0, 62.0/255.0, 74.0/255.0), Color(72.0/255.0, 224.0/255.0, 206.0/255.0)],
]

static func _coat_tex(base_tex: Texture2D, coat: int, key: String) -> Texture2D:
	if coat <= 0 or coat >= COAT_PALETTES.size():
		return base_tex
	var cache_id := key + "_" + str(coat)
	if _coat_cache.has(cache_id):
		return _coat_cache[cache_id]
	var img := base_tex.get_image()
	if img == null or img.is_empty():
		return base_tex
	var copy := img.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	var pal: Array = COAT_PALETTES[coat]
	var body_c: Color = pal[0]
	var acc_c: Color = pal[1]
	var w := copy.get_width()
	var h := copy.get_height()
	for y in h:
		for x in w:
			var col := copy.get_pixel(x, y)
			if col.a < 0.12:
				continue
			var lum := 0.299 * col.r + 0.587 * col.g + 0.114 * col.b
			var is_cyan := (col.b > col.r + 0.08) and (col.g > col.r + 0.06)
			var is_coral := (col.r > 0.51) and (col.r - col.b > 0.15) and (col.g < col.r * 0.85)
			if is_coral:
				var f := 0.50 + lum * 0.75
				copy.set_pixel(x, y, Color(clampf(acc_c.r * f, 0.0, 1.0), clampf(acc_c.g * f, 0.0, 1.0), clampf(acc_c.b * f, 0.0, 1.0), col.a))
			elif not is_cyan and lum > 0.36:
				var f2 := 0.45 + lum * 0.72
				copy.set_pixel(x, y, Color(clampf(body_c.r * f2, 0.0, 1.0), clampf(body_c.g * f2, 0.0, 1.0), clampf(body_c.b * f2, 0.0, 1.0), col.a))
	var out_tex := ImageTexture.create_from_image(copy)
	_coat_cache[cache_id] = out_tex
	return out_tex

# A review checkout can contain an old imported texture and the new rig.
# Recover from the raw master once in a development tree. Exported games
# rely on the same dimension check in the build's robot regression.
static func resolve_sheet(imported:Texture2D) -> Texture2D:
	if Vector2i(imported.get_size()) == Atlas.SIZE:
		return imported
	var source := Image.new()
	if source.load("res://game/art/robot/components.png")==OK and source.get_size()==Atlas.SIZE:
		push_warning("Robot texture import is stale. Using the source atlas until the next Godot import.")
		return ImageTexture.create_from_image(source)
	push_error("The robot atlas does not match its motion table. Reimport the project.")
	return imported

const LOOKS := 96
const WALK_CYCLE_PX := 20.0
const CLIPS := ["stand", "walk", "jump", "climb", "cook", "serve", "empty", "aim", "hurt", "wave", "walk_free", "jump_free", "swim", "jet", "fall", "land"]
const FPS := [15, 36, 24, 33, 27, 21, 15, 24, 30, 18, 36, 24, 34, 29, 25, 120]
const INK := Color("22192d")
const STEEL := Color("555973")
const COPPER := Color("cb723e")
const MINT := Color("75ffdc")


static func current_look(canvas: CanvasItem) -> int:
	# Standalone galleries also use Cast, without requiring autoloads.
	var game := canvas.get_tree().root.get_node_or_null("Game")
	if game != null:
		var state: Dictionary = game.get("s")
		return clampi(int(state.get("look", 0)), 0, LOOKS - 1)
	return 0


static func _pose(action: String, gear: String) -> String:
	match action:
		"dig", "shoot", "aim", "reload":
			return "aim"
		"jump", "walk":
			return action + "_free" if gear == "none" else action
		"climb", "cook", "serve", "hurt", "wave", "jet", "swim", "fall", "land":
			return action
	if gear == "none":
		return "empty"
	return "stand" if gear == "drill" else "aim"


static func _part(canvas: CanvasItem, index: int, tint := Color.WHITE) -> void:
	if index == 0:
		return
	var v: Array = Atlas.PARTS[index]
	if not _resolved_sheet:_resolved_sheet=resolve_sheet(SHEET)
	canvas.draw_texture_rect_region(_resolved_sheet, Rect2(v[4], v[5], v[2], v[3]), Rect2(v[0], v[1], v[2], v[3]), tint)


static func _landing(c: CanvasItem, t: float) -> void:
	for i in 6:
		var u := clampf((t - 0.013 * (i % 3)) / 0.165, 0.0, 1.0)
		if u <= 0.0 or u >= 1.0:
			continue
		var side := 1 if i < 3 else -1
		var q := Vector2(side * (4 + (5 + i % 3 * 3) * u), -1 - 2 * u * (1 - u) * (2 + i % 3)).round()
		c.draw_rect(Rect2(q, Vector2(2, 1)), Color("98abb2", 0.65 * (1 - u)))
		c.draw_rect(Rect2(q, Vector2(1, 1)), Color("ffe6ae", 1 - u))


static func draw(canvas: CanvasItem, p: Vector2, t: float, facing: int, action: String, gear: String, size: float, aim: float, look: int, swing: float=-1.0, clip_phase: float=-1.0) -> void:
	look = clampi(look, 0, LOOKS - 1)
	var coat := look / 16
	var hat := look / 4 % 4
	var eye := look % 4
	var pose := _pose(action, gear)
	var dir := -1.0 if facing < 0 else 1.0
	var base_p := (p * 3.0).round() / 3.0
	var cell_h := 35.5 * size
	var cell_w := cell_h
	var foot_ratio := 249.0 / 280.0
	var squash := Vector2.ONE
	var tint := Color.WHITE
	var tex: Texture2D = V23_IDLE
	var strip_key := "idle"
	var frames := 4
	var frame := 0
	var is_cook := false
	var show_hat_overlay := hat > 0
	var draw_aim_tilt := 0.0

	if pose == "cook":
		is_cook = true
		var cook_f := posmod(floori(t * 4.2), 2)
		tex = V23_COOK_0 if cook_f == 0 else V23_COOK_1
		strip_key = "cook0" if cook_f == 0 else "cook1"
		frames = 1
		frame = 0
		show_hat_overlay = false
	elif action == "shoot" and gear == "blade" and swing >= 0.0:
		tex = V23_CLEAVER
		strip_key = "cleaver"
		frames = 6
		frame = clampi(floori(clampf(swing, 0.0, 0.999) * 6.0), 0, 5)
		cell_w = cell_h * 1.12
		# Subtle lunge forward on active slash frames
		base_p.x += dir * sin(clampf(swing, 0.0, 1.0) * PI) * 2.5 * size
	elif pose in ["jet", "jump", "jump_free", "fall", "swim"]:
		tex = V23_JETPACK
		strip_key = "jet"
		frames = 6
		var rate := 11.0 if pose in ["jet", "swim"] else 6.5
		frame = posmod(floori(t * rate), 6)
		if pose == "fall":
			frame = 4 + (posmod(floori(t * 4.0), 2))
		# ZERO jump shrinkage: strictly constant body height across ground & airborne states!
	elif pose == "walk":
		tex = V23_RUN_DRILL
		strip_key = "run_drill"
		frames = 6
		var u_walk := fposmod(clip_phase, 1.0) if clip_phase >= 0.0 else fposmod(t * 1.5, 1.0)
		frame = clampi(floori(u_walk * 6.0), 0, 5)
	elif pose == "walk_free":
		tex = V23_WALK_FREE
		strip_key = "walk_free"
		frames = 6
		var u_free := fposmod(clip_phase, 1.0) if clip_phase >= 0.0 else fposmod(t * 1.45, 1.0)
		frame = clampi(floori(u_free * 6.0), 0, 5)
	elif pose == "climb":
		tex = V23_CLIMB
		strip_key = "climb"
		frames = 2
		var u_climb := fposmod(clip_phase, 1.0) if clip_phase >= 0.0 else fposmod(t * 1.6, 1.0)
		frame = clampi(floori(u_climb * 2.0), 0, 1)
	elif pose == "hurt":
		tex = V23_HURT
		strip_key = "hurt"
		frames = 2
		frame = 1
		tint = Color(2.0, 1.85, 1.85, 1.0)
		squash = Vector2(1.06, 0.94)
	elif pose == "land":
		tex = V23_HURT
		strip_key = "hurt"
		frames = 2
		frame = 0
		var ul := clampf(clip_phase, 0.0, 1.0) if clip_phase >= 0.0 else 0.35
		var sq := sin(ul * PI) * 0.14
		squash = Vector2(1.0 + sq, 1.0 - sq)
		_landing(canvas, ul * 0.18)
	elif action == "dig":
		tex = V23_RUN_DRILL
		strip_key = "run_drill"
		frames = 6
		frame = 2 + (posmod(floori(t * 14.0), 2))
		base_p.x += sin(t * 42.0) * 0.65 * size
		draw_aim_tilt = clampf(aim, -0.55, 0.55) * 0.18
	elif action in ["shoot", "aim", "reload"] and gear != "none" and gear != "drill":
		tex = V23_AIM
		strip_key = "aim"
		frames = 2
		frame = 1 if action == "shoot" and swing >= 0.0 and swing < 0.48 else 0
		draw_aim_tilt = clampf(aim, -0.55, 0.55) * 0.18
		if action == "shoot" and swing >= 0.0:
			var kick := (1.0 - smoothstep(0.0, 0.45, swing)) * 2.2 * size
			base_p.x -= dir * kick
	else:
		# Idle / stand / empty / serve / wave
		tex = V23_IDLE
		strip_key = "idle"
		frames = 4
		frame = posmod(floori(t * 2.8), 4)
		var breath := sin(t * 3.1) * 0.018
		squash = Vector2(1.0 - breath, 1.0 + breath)

	var draw_tex := _coat_tex(tex, coat, strip_key)
	var xf := Transform2D(draw_aim_tilt * dir, Vector2(dir * squash.x, squash.y), 0.0, base_p)
	canvas.draw_set_transform_matrix(xf)

	if is_cook:
		var aspect := float(draw_tex.get_width()) / maxf(1.0, float(draw_tex.get_height()))
		var ch := 30.0 * size
		var cw := ch * aspect
		canvas.draw_texture_rect(draw_tex, Rect2(-cw * 0.5, -ch * 0.94, cw, ch), false, tint)
		canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
		return

	var src_w := 280.0
	var src_h := 280.0
	var src := Rect2(float(frame) * src_w, 0.0, src_w, src_h)
	var dst := Rect2(-cell_w * 0.5, -cell_h * foot_ratio, cell_w, cell_h)
	# Subtle grounded glow under boots when jetting
	if pose == "jet":
		var pulse := 0.55 + 0.35 * sin(t * 28.0)
		canvas.draw_circle(Vector2(-3.0 * size, -1.5 * size), 5.5 * size, Color("ff9e42", pulse * 0.45))
		canvas.draw_circle(Vector2(-3.0 * size, 1.5 * size), 3.6 * size, Color("72f2ff", pulse * 0.60))
	canvas.draw_texture_rect_region(draw_tex, dst, src, tint)

	# Hat customization overlay (hats 1..3 replace the top silhouette cleanly!)
	if show_hat_overlay:
		var h_src := Rect2(float(hat) * 128.0, 0.0, 128.0, 128.0)
		var h_sz := 11.4 * size
		var h_dst := Rect2(-h_sz * 0.50, -cell_h * 0.90, h_sz, h_sz)
		canvas.draw_texture_rect_region(V23_HATS, h_dst, h_src, tint)

	# Subtle visor twinkle glint on happy/star expressions
	if pose != "hurt" and eye == 3 and sin(t * 5.0) > 0.35:
		var gx := 2.6 * size
		var gy := -18.5 * size
		canvas.draw_line(Vector2(gx - 1.5 * size, gy), Vector2(gx + 1.5 * size, gy), Color("d6fffc"), 0.7 * size)
		canvas.draw_line(Vector2(gx, gy - 1.5 * size), Vector2(gx, gy + 1.5 * size), Color("d6fffc"), 0.7 * size)

	# Active drill contact muzzle glint while mining
	if action == "dig":
		_glint(canvas, Vector2(14.5 * size, -10.5 * size), Color("6cf2ff" if posmod(floori(t * 20.0), 2) == 0 else "ffd86b"), maxi(1, roundi(2.2 * size)))
	elif action == "shoot" and gear in Weapons.TOOLS and gear != "blade" and swing >= 0.0 and swing < 0.38:
		var gcol: Color = Weapons.FLASH.get(gear, MINT)
		_glint(canvas, Vector2(16.0 * size, -11.5 * size), gcol, maxi(1, roundi(3.2 * size * (1.0 - swing / 0.38))))

	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _joint(canvas: CanvasItem, a: Vector2, b: Vector2, thickness: float) -> void:
	var dir := (b - a).normalized()
	var n := Vector2(-dir.y, dir.x)
	if n.y > 0.0:
		n = -n
	canvas.draw_line(a, b, INK, thickness + 3.5)
	canvas.draw_line(a - n * 0.8, b - n * 0.8, Color("373c56"), thickness)
	canvas.draw_line(a, b, STEEL, maxf(2.0, thickness - 1.5))
	canvas.draw_line(a + n * (thickness * 0.28), b + n * (thickness * 0.28), Color("93b1c4"), 2.0)
	canvas.draw_line(a + n * (thickness * 0.36), b + n * (thickness * 0.36), Color("d6edf0"), 1.0)


static func _glint(canvas: CanvasItem, tip: Vector2, color: Color, radius: int) -> void:
	canvas.draw_rect(Rect2(tip.x-radius,tip.y-1,radius*2+1,3),color)
	canvas.draw_rect(Rect2(tip.x-1,tip.y-radius,3,radius*2+1),color)
	canvas.draw_rect(Rect2(tip-Vector2.ONE,Vector2(3,3)),Color("ffffeb"))


static func _armed(canvas: CanvasItem, root: Transform2D, t: float, action: String, gear: String, aim: float, tools: Array, swing:float) -> void:
	# The wrist reaches forward on upstrokes to keep equipment clear of the
	# visor. Its low position lets the drill follow a vertical shaft.
	var shooting := action == "shoot"
	var u := clampf(swing,0.0,1.0) if swing>=0.0 else fposmod(t*4.0,1.0)
	var cutting := shooting and gear == "blade"
	var mining := action == "dig"
	var tool := 5 if gear == "blade" else 4
	var angle := clampf(aim,-PI/2,PI/2)
	var recoil := 0.0
	if mining:
		tool = posmod(floori(t*26.0),4)
		angle += sin(t*36.0)*0.023
		recoil = sin(t*36.0)*1.8
	elif cutting:
		angle += lerpf(-1.15,1.15,1-pow(1.0-u,2.0))
	elif shooting:
		var kick:float={"pulse":3.2,"scatter":7.0,"lance":6.0,"arc":2.4}.get(gear,3.2)
		recoil=kick*maxf(0.0,1.0-u*2.3)
		angle -= recoil*(.029 if gear=="scatter" else .012)
		if gear=="arc":angle+=sin(u*16.0)*.046
	elif action in ["aim","reload"]:
		# Display a tool following the pointer without attacking or flashing.
		if gear == "drill":
			tool = 0
	else:
		angle = (-0.53 if gear == "blade" else 0.18) + 0.03*sin(t*5.0)
	var up := smoothstep(-0.15,1.10,-angle)
	var down := smoothstep(0.25,1.57,angle)
	var shoulder := Vector2(-7,-40)
	var elbow := Vector2(-5+up*4-recoil*.88,-31+down*4-up*5+recoil*.35).round()
	var hand := Vector2(14+up*11-down*down*18,-31+down*9-up*8)
	hand = (hand-Vector2.RIGHT.rotated(angle)*recoil).round()
	var braced:=not cutting and gear in ["pulse","scatter","lance","arc"] and absf(angle)<.91
	var hold:=Vector2(14 if gear!="lance" else 21,-1)
	if braced:
		var brace:=hand+hold.rotated(angle)
		var crook:=(Vector2(13,-20)+brace)*.5+Vector2(-4,5)
		_joint(canvas,Vector2(9,-40),crook,6)
		_joint(canvas,crook,brace,5)
	_joint(canvas,shoulder,elbow,7.0)
	_joint(canvas,elbow,hand,6.0)
	canvas.draw_rect(Rect2(elbow - Vector2(5, 5), Vector2(10, 10)), INK)
	canvas.draw_rect(Rect2(elbow - Vector2(4, 4), Vector2(8, 8)), Color("8f492a"))
	canvas.draw_rect(Rect2(elbow - Vector2(4, 4), Vector2(7, 5)), COPPER)
	canvas.draw_rect(Rect2(elbow - Vector2(3, 4), Vector2(4, 2)), Color("f6c276"))
	canvas.draw_rect(Rect2(elbow - Vector2(2, 2), Vector2(4, 4)), STEEL)
	canvas.draw_rect(Rect2(elbow - Vector2(1, 1), Vector2(2, 2)), MINT)
	canvas.draw_set_transform_matrix(root*Transform2D(0.0,shoulder))
	_part(canvas,tools[6])
	canvas.draw_rect(Rect2(-4,-6,7,2),Color("fff4b8"))
	canvas.draw_rect(Rect2(-6,-4,3,3),Color("ffc673"))
	canvas.draw_rect(Rect2(-6,4,5,2),Color("78c9cf"))
	canvas.draw_set_transform_matrix(root*Transform2D(angle,hand))
	if gear in Weapons.TOOLS:
		Weapons.hand(canvas,gear,u if shooting else -1.0)
		if action=="reload":Weapons.cycle(canvas,gear,u)
	else:
		_part(canvas,tools[tool])
	if braced:
		canvas.draw_rect(Rect2(hold-Vector2(6,2),Vector2(12,7)),INK)
		canvas.draw_rect(Rect2(hold-Vector2(5,2),Vector2(10,5)),Color("cb8f66"))
		for i in 3:
			canvas.draw_rect(Rect2(hold+Vector2(-4+i*3,-3),Vector2(2,5)),Color("fff2bd"))
	_part(canvas,tools[7])
	if mining:
		_glint(canvas,Vector2(40,-6),Color("ffbc45"),2+tool)
	elif cutting:
		_glint(canvas,Vector2(48,-13),Color("ff762b"),3)
		for j in 6:
			var pixel := Vector2(54,-18).rotated(-j*0.085*signf(cos(t*17.5)))
			canvas.draw_rect(Rect2(pixel.round(),Vector2(2,2)),Color("ffbc45"))
	elif shooting and u<.42:
		_glint(canvas,Weapons.MUZZLE.get(gear,Vector2(40,-6)),Weapons.FLASH.get(gear,MINT),3+roundi(recoil*.65))
