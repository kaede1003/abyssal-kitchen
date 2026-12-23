extends RefCounted
## One actor renderer for the lander, dining room, field and portraits.
## Poses use the original 128 × 112 rig with its feet at (61,101). Each
## gameplay art unit corresponds to four pixels in the painted master.
const Weapons=preload("res://game/art/weapon_art.gd")
const Atlas = preload("res://game/art/robot/layout.gd")
const ChefLive2D = preload("res://game/art/chef_live2d.gd")
const SHEET: Texture2D = preload("res://game/art/robot/components.png")
static var _resolved_sheet: Texture2D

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
const WALK_CYCLE_PX := 14.364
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
	var pose := _pose(action, gear)
	if pose == "land":
		var ul := clampf(clip_phase, 0.0, 1.0) if clip_phase >= 0.0 else 0.35
		canvas.draw_set_transform_matrix(Transform2D(0.0, p))
		_landing(canvas, ul * 0.18)
		canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	ChefLive2D.draw(canvas, p, t, facing, action, gear, size, aim, look, swing, clip_phase)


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
