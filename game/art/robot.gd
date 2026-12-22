extends RefCounted
## One actor renderer for the lander, dining room, field and portraits.
## Poses use the original 128 × 112 rig with its feet at (61,101). Each
## gameplay art unit corresponds to four pixels in the painted master.
const Weapons=preload("res://game/art/weapon_art.gd")
const Atlas = preload("res://game/art/robot/layout.gd")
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


# Key light reaches the bent glass and copper cheek, leaving the lower
# half in shadow. The moving highlight never crosses a pupil.
static func _visor(c:CanvasItem, t:float, action:String, eye:int, flash:Color, power:float)->void:
	var glint:=roundi(2.5*sin(t*2.6))
	c.draw_rect(Rect2(-5,-7,7,1),Color("a8faf4",0.82))
	c.draw_rect(Rect2(-4,-6,5,1),Color("f2fffe",0.92))
	c.draw_rect(Rect2(-6,-5,2,2),Color("eafffa",0.88))
	c.draw_rect(Rect2(3+glint,-8,6,1),Color("6ad0e0",0.76))
	c.draw_rect(Rect2(4+glint,-7,3,1),Color("d6fdfa",0.58))
	c.draw_rect(Rect2(-16,-4,4,2),Color("fff6ce"))
	c.draw_rect(Rect2(-17,-2,2,5),Color("a0e3e8"))
	c.draw_rect(Rect2(-14,0,3,3),Color("60f1ea"))
	c.draw_rect(Rect2(-7,12,4,2),Color("90c6d0"))
	c.draw_rect(Rect2(-3,13,3,1),Color("bee4ee"))
	if eye==0:
		for x in [4,14]:
			c.draw_rect(Rect2(x-3,-2,6,7),Color("3de0cc",0.26))
			c.draw_rect(Rect2(x-2,-1,4,5),MINT)
			c.draw_rect(Rect2(x-1,-2,3,3),Color("edfff9"))
			c.draw_rect(Rect2(x-1,-2,2,1),Color("ffffff"))
			if action in ["shoot","dig"]:
				var side:=1 if x==4 else -1
				c.draw_rect(Rect2(x-2,-5,5,3),Color("0b1b2c"))
				c.draw_rect(Rect2(x-2-side,-5,3,2),MINT)
				c.draw_rect(Rect2(x-1+side,-4,2,2),MINT)
	var bounce:=Color("308ca3").lerp(flash,power)
	c.draw_rect(Rect2(16,6,3,2),bounce)
	c.draw_rect(Rect2(18,2,2,4),bounce)
	if power>0.0:
		c.draw_rect(Rect2(11,8,6,2),Color(flash,power))
		c.draw_rect(Rect2(18,-3,2,5),Color("fffcda",power))


# The scarf has a stitched underside. Its free end trails the neck a few
# beats later than the knot, staying behind the pack and the tether.
static func _scarf(c:CanvasItem, t:float, pose:String, neck:Vector2)->void:
	var running:=pose in ["walk","walk_free","swim","jet"]
	var lift:=9.0 if pose=="fall" else -12.0 if pose=="jet" else 0.0
	var speed:=12.5 if running else 5.4
	var base:=neck+Vector2(-7,18)
	for pass_id in 2:
		for i in range(18,-1,-1):
			var u:=i/18.0
			var wave:=sin(t*speed-5.6*u)*(5.0 if running else 2.8)
			var q:=(base+Vector2(-i*(2.35 if running else 1.91),u*(wave-lift)-sin(u*PI)*3.0)).round()
			var h:=4 if i>16 else 7 if i>14 else 9
			if pass_id==0:
				c.draw_rect(Rect2(q-Vector2(1,4),Vector2(5,h+3)),INK)
				continue
			c.draw_rect(Rect2(q-Vector2(0,3),Vector2(4,h)),Color("8d1c3c"))
			c.draw_rect(Rect2(q-Vector2(0,3),Vector2(4,h-2)),Color("d8343f"))
			c.draw_rect(Rect2(q-Vector2(0,3),Vector2(4,maxi(2,h-4))),Color("fa5a3b"))
			c.draw_rect(Rect2(q-Vector2(0,3),Vector2(4,2)),Color("ffc46b" if i<13 else "fff5b4"))
			c.draw_rect(Rect2(q-Vector2(0,3),Vector2(4,1)),Color("fff6c9",0.55))
			if i==14:c.draw_rect(Rect2(q-Vector2(0,2),Vector2(2,h-1)),Color("ffd47e"))


static func _landing(c:CanvasItem,t:float)->void:
	for i in 6:
		var u:=clampf((t-.013*(i%3))/.165,0.0,1.0)
		if u<=0 or u>=1:continue
		var side:=1 if i<3 else -1
		var q:=Vector2(side*(15+(16+i%3*11)*u),-3-4*u*(1-u)*(6+i%3*5)).round()
		c.draw_rect(Rect2(q,Vector2(6,3)),Color("98abb2",.65*(1-u)))
		c.draw_rect(Rect2(q,Vector2(3,2)),Color("ffe6ae",1-u))


static func draw(canvas: CanvasItem, p: Vector2, t: float, facing: int, action: String, gear: String, size: float, aim: float, look: int, swing: float=-1.0, clip_phase: float=-1.0) -> void:
	look = clampi(look, 0, LOOKS - 1)
	var coat := look / 16
	var hat := look / 4 % 4
	var eye := look % 4
	var pose := _pose(action,gear)
	var clip := CLIPS.find(pose)
	var clock: float
	if clip_phase >= 0.0:
		if pose == "land":
			clock = clampf(clip_phase, 0.0, 0.999) * float(Atlas.STEPS - 1)
		else:
			clock = fposmod(clip_phase, 1.0) * float(Atlas.STEPS)
	else:
		clock = t * FPS[clip]
	var frame := clampi(floori(clock), 0, Atlas.STEPS - 1) if pose == "land" and clip_phase >= 0.0 else posmod(floori(clock), Atlas.STEPS)
	var next_frame := mini(frame + 1, Atlas.STEPS - 1) if pose == "land" and clip_phase >= 0.0 else (frame + 1) % Atlas.STEPS
	var row:Array=Atlas.FRAMES[clip*6+coat]
	var body:Array=row[frame]
	var future:Array=row[next_frame]
	var u:=fposmod(clock,1.0)
	var tint := Color("ff9693") if pose == "hurt" else Color.WHITE
	if pose == "hurt" or (eye == 0 and fposmod(t,3.83) > 3.69):
		eye = 4
	var root := Transform2D(0.0, Vector2(-1 if facing < 0 else 1,1) * (size * 0.25), 0.0, (p*3.0).round()/3.0)
	var shot:=action=="shoot" and swing>=0
	var phase:=clampf(swing,0,1)
	var blade:=gear=="blade"
	var kick:=0.0
	if shot:
		# Shear about the soles so the heel remains planted under recoil.
		var force:float={"pulse":.075,"scatter":.155,"lance":.119,"arc":.06}.get(gear,.085)
		kick=force*(1.0-smoothstep(.05,.66,phase))-.021*sin(phase*PI)
		if blade:kick=.067*cos(phase*PI)-.061*sin(phase*PI)
		root.y+=root.x*kick
	var glint:Color=Weapons.FLASH.get(gear,Color("ffad51") if blade else MINT)
	var power:float=1.0-smoothstep(.0,.51,phase) if shot else 0.0
	var neck:=Vector2(body[2],body[3]).lerp(Vector2(future[2],future[3]),u)
	var pitch:=lerpf(body[4],future[4],u)*.001
	if pose == "aim":
		pitch += clampf(aim, -PI/2, PI/2)*0.12
	canvas.draw_set_transform_matrix(root)
	if body[5]==1 and gear!="none" and pose not in ["cook","serve","wave","climb"]:
		_scarf(canvas,t,pose,neck)
	_part(canvas,body[0],tint)
	# Blue rim on the back-facing inlet and a rotating notch in the
	# compressor cap. Follow the rigid pack in local torso coordinates.
	if gear!="none" and pose in ["stand","walk","aim","fall","swim","jet"]:
		var tilt:=0.0
		var socket:=Vector2(-16,25)
		match pose:
			"aim":
				tilt=.045
				socket=Vector2(-15,24)
			"jet","fall","swim":
				var axis:=.30 if pose=="swim" else (.06 if pose=="jet" else -.09)
				tilt=axis+.04*cos(frame*TAU/Atlas.STEPS)
				socket=Vector2(-16,23)
		canvas.draw_set_transform_matrix(root*Transform2D(tilt,neck+socket.rotated(tilt)))
		canvas.draw_rect(Rect2(-12,-5,2,9),Color("85cfdc"))
		canvas.draw_rect(Rect2(-11,-6,4,2),Color("d2f7f3"))
		canvas.draw_rect(Rect2(-9,-3,2,6),Color("285568"))
		canvas.draw_rect(Rect2(-9,-3,2,3),Color("69edfc"))
		canvas.draw_rect(Rect2(-9,6,3,2),Color("6587b8"))
		canvas.draw_rect(Rect2(-6,9,5,2),Color("76d2e5"))
		var spin:=t*(7.0 if pose=="jet" else 3.0)
		var valve:=(Vector2(-2,2)+Vector2.from_angle(spin)*6.5).round()
		canvas.draw_rect(Rect2(valve-Vector2.ONE,Vector2(3,2)),Color("fff1bf"))
		canvas.draw_rect(Rect2(-4,0,4,4),Color("54eaff"))
		canvas.draw_rect(Rect2(-3,0,2,2),Color("e6ffff"))
	canvas.draw_set_transform_matrix(root * Transform2D(pitch-kick*.46,neck))
	_part(canvas,Atlas.HEADS[body[5]*5 + eye][coat*4 + hat],tint)
	if body[5]==1 and gear!="none" and pose!="hurt":
		_visor(canvas,t,action,eye,glint,power)
	canvas.draw_set_transform_matrix(root)
	_part(canvas,body[1],tint)
	if pose=="land":_landing(canvas, clip_phase * 0.18 if clip_phase >= 0.0 else t)
	if pose == "aim":
		_armed(canvas,root,t,action,gear,aim,Atlas.TOOLS[coat],swing)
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
