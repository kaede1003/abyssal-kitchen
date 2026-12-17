extends RefCounted
## One actor renderer for the lander, dining room, field and portraits.
## Poses use the original 128 × 112 rig with its feet at (61,101). Each
## gameplay art unit corresponds to four pixels in the painted master.
const Weapons=preload("res://game/art/weapon_art.gd")
const Atlas = preload("res://game/art/robot/layout.gd")
const SHEET: Texture2D = preload("res://game/art/robot/components.png")
const LOOKS := 96
const CLIPS := ["stand", "walk", "jump", "climb", "cook", "serve", "empty", "aim", "hurt", "wave", "walk_free", "jump_free"]
const FPS := [5, 12, 8, 11, 9, 7, 5, 8, 10, 6, 12, 8]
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
		"dig", "shoot", "aim":
			return "aim"
		"jump", "walk":
			return action + "_free" if gear == "none" else action
		"climb", "cook", "serve", "hurt", "wave":
			return action
	if gear == "none":
		return "empty"
	return "stand" if gear == "drill" else "aim"


static func _part(canvas: CanvasItem, index: int, tint := Color.WHITE) -> void:
	if index == 0:
		return
	var v: Array = Atlas.PARTS[index]
	canvas.draw_texture_rect_region(SHEET, Rect2(v[4], v[5], v[2], v[3]), Rect2(v[0], v[1], v[2], v[3]), tint)


static func draw(canvas: CanvasItem, p: Vector2, t: float, facing: int, action: String, gear: String, size: float, aim: float, look: int, swing: float=-1.0) -> void:
	look = clampi(look, 0, LOOKS - 1)
	var coat := look / 16
	var hat := look / 4 % 4
	var eye := look % 4
	var pose := _pose(action,gear)
	var clip := CLIPS.find(pose)
	var frame := posmod(floori(t * FPS[clip]),8)
	var body: Array = Atlas.FRAMES[clip * 6 + coat][frame]
	var tint := Color("ff9693") if pose == "hurt" else Color.WHITE
	if pose == "hurt" or (eye == 0 and fposmod(t,3.83) > 3.69):
		eye = 4
	var root := Transform2D(0.0, Vector2(-1 if facing < 0 else 1,1) * (size * 0.25), 0.0, p.round())
	var pitch: float = body[4] * 0.001
	if pose == "aim":
		pitch += clampf(aim, -PI/2, PI/2)*0.12
	canvas.draw_set_transform_matrix(root)
	_part(canvas,body[0],tint)
	canvas.draw_set_transform_matrix(root * Transform2D(pitch,Vector2(body[2],body[3])))
	_part(canvas,Atlas.HEADS[body[5]*5 + eye][coat*4 + hat],tint)
	canvas.draw_set_transform_matrix(root)
	_part(canvas,body[1],tint)
	if pose == "aim":
		_armed(canvas,root,t,action,gear,aim,Atlas.TOOLS[coat],swing)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _joint(canvas: CanvasItem, a: Vector2, b: Vector2, thickness: float) -> void:
	canvas.draw_line(a,b,INK,thickness+3)
	canvas.draw_line(a,b,STEEL,thickness)
	canvas.draw_line(a+Vector2.UP*1.5,b+Vector2.UP*1.5,Color("c0d8da"),2)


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
	elif action == "aim":
		# Display a tool following the pointer without attacking or flashing.
		if gear == "drill":
			tool = 0
	else:
		angle = (-0.53 if gear == "blade" else 0.18) + 0.03*sin(t*5.0)
	var up := smoothstep(-0.15,1.10,-angle)
	var down := smoothstep(0.25,1.57,angle)
	var shoulder := Vector2(-7,-40)
	var elbow := Vector2(-5+up*4,-31+down*4-up*5).round()
	var hand := Vector2(14+up*11-down*down*18,-31+down*9-up*8)
	hand = (hand-Vector2.RIGHT.rotated(angle)*recoil).round()
	_joint(canvas,shoulder,elbow,7.0)
	_joint(canvas,elbow,hand,6.0)
	canvas.draw_circle(elbow,5,INK)
	canvas.draw_circle(elbow,4,COPPER)
	canvas.draw_circle(elbow,2,STEEL)
	canvas.draw_rect(Rect2(elbow-Vector2.ONE,Vector2(2,2)),MINT)
	canvas.draw_set_transform_matrix(root*Transform2D(0.0,shoulder))
	_part(canvas,tools[6])
	canvas.draw_set_transform_matrix(root*Transform2D(angle,hand))
	if gear in Weapons.TOOLS:
		Weapons.hand(canvas,gear,u if shooting else -1.0)
	else:
		_part(canvas,tools[tool])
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
