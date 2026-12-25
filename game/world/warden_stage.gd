extends RefCounted
## Everything on this stage is in the same twenty-pixel tile space as
## terrain and collision. The player's silhouette is drawn over this pass.
const Rig = preload("res://game/world/warden_rig.gd")
const Carapace = preload("res://game/world/warden_shell.gd")
const INK := Color("100e26")
const LIGHT := Color("fff4ca")
const ICE := Color("9cffff")
const SEA := Color("3ccdf6")
const EMBER := Color("ff6940")
const TONES := ["ffffff","e2ff72","ff9866","ffc675","fc8871","77eaff","64ffdf","ec9aff",
	"9adfff","4ebdff","cd9aff","f086d8","7af6b7","70d8ff","ffb056","ff772d","ffba61"]
const VFX_DIR := "res://game/art/v23/vfx/"
const MECH_DIR := "res://game/art/v23/mechanisms/"
static var _glare: GradientTexture2D
static var _tex_cache: Dictionary = {}


static func tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			t = res
	if t == null:
		var img := Image.new()
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path) and img.load(abs_path) == OK and not img.is_empty():
			t = ImageTexture.create_from_image(img)
	_tex_cache[path] = t
	return t


static func draw_sprite(c: CanvasItem, path: String, p: Vector2, size: Vector2,
		angle := 0.0, tint := Color.WHITE, pivot_ratio := Vector2(0.5, 0.5)) -> void:
	var t := tex(path)
	if t == null or tint.a <= 0.005 or size.x <= 0.1 or size.y <= 0.1:
		return
	var off := -size * pivot_ratio
	if absf(angle) <= 0.001:
		c.draw_texture_rect(t, Rect2(p + off, size), false, tint)
	else:
		c.draw_set_transform_matrix(Transform2D(angle, Vector2.ONE, 0.0, p))
		c.draw_texture_rect(t, Rect2(off, size), false, tint)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func draw_seg(c: CanvasItem, a: Vector2, b: Vector2, path: String,
		thickness: float, tint := Color.WHITE) -> void:
	var t := tex(path)
	if t == null or tint.a <= 0.005 or thickness <= 0.1:
		return
	var delta := b - a
	var dist := delta.length()
	var sz := t.get_size()
	if dist < 1.0 or sz.x <= 0.0 or sz.y <= 0.0:
		return
	var mid := (a + b) * 0.5
	c.draw_set_transform_matrix(Transform2D(delta.angle(), Vector2(dist / sz.x, thickness / sz.y), 0.0, mid))
	c.draw_texture_rect(t, Rect2(-sz * 0.5, sz), false, tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func draw_bolt(c: CanvasItem, a: Vector2, b: Vector2, frame: int,
		width: float, tint := Color.WHITE) -> void:
	var t := tex(VFX_DIR + "lightning_strike_bolt_%d.png" % posmod(frame, 3))
	if t == null or tint.a <= 0.005 or width <= 0.1:
		return
	var delta := b - a
	var dist := delta.length()
	var sz := t.get_size()
	if dist < 1.0 or sz.x <= 0.0 or sz.y <= 0.0:
		return
	var mid := (a + b) * 0.5
	c.draw_set_transform_matrix(Transform2D(delta.angle() - PI * 0.5, Vector2(width / sz.x, dist / sz.y), 0.0, mid))
	c.draw_texture_rect(t, Rect2(-sz * 0.5, sz), false, tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func tint(no: int) -> Color:
	return Color(TONES[no])


static func halo(c: CanvasItem, p: Vector2, radius: float, color: Color, amount: float) -> void:
	if amount <= 0.005 or radius <= 0.5:
		return
	var glow := tex(VFX_DIR + "vfx_loot_orb_glow.png")
	if glow != null:
		var sz := Vector2.ONE * radius * 2.0
		c.draw_texture_rect(glow, Rect2(p - sz * 0.5, sz), false, Color(color.r, color.g, color.b, clampf(amount, 0.0, 1.0)))
		return
	if _glare == null:
		_glare = GradientTexture2D.new()
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.14, 0.36, 0.66, 1.0])
		ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.88), Color(1, 1, 1, 0.44), Color(1, 1, 1, 0.12), Color.TRANSPARENT])
		_glare.gradient = ramp
		_glare.fill = GradientTexture2D.FILL_RADIAL
		_glare.fill_from = Vector2(0.5, 0.5)
		_glare.fill_to = Vector2(1, 0.5)
		_glare.width = 128
		_glare.height = 128
	c.draw_texture_rect(_glare, Rect2(p-Vector2.ONE*radius, Vector2.ONE*radius*2), false, Color(color,amount))


static func dot(c: CanvasItem, p: Vector2, radius: float, color: Color) -> void:
	if color.a <= 0.005 or radius <= 0.05:
		return
	var glow := tex(VFX_DIR + "vfx_loot_orb_glow.png")
	if glow != null:
		var d := maxf(2.0, radius * 2.8)
		c.draw_texture_rect(glow, Rect2(p - Vector2.ONE * d * 0.5, Vector2.ONE * d), false, color)
		return
	p = (p*2).round()*0.5
	c.draw_rect(Rect2(p - Vector2.ONE*radius, Vector2.ONE*radius*2), color)


static func glint(c: CanvasItem, p: Vector2, r: float, color: Color) -> void:
	if r <= 0.2 or color.a <= 0.005:
		return
	draw_sprite(c, VFX_DIR + "vfx_impact_starburst.png", p, Vector2.ONE * (r * 3.0), 0.0, color)
	halo(c, p, r * 1.1, LIGHT, color.a * 0.55)


static func gem(c: CanvasItem, p: Vector2, r: float, color: Color, angle := 0.0) -> void:
	if r <= 0.1 or color.a <= 0.005:
		return
	halo(c, p, r * 2.6, color, color.a * 0.45)
	draw_sprite(c, VFX_DIR + "boss_reactor_node_lit.png", p, Vector2.ONE * maxf(4.0, r * 2.8), angle, color.lerp(Color.WHITE, 0.35))


static func spark(c: CanvasItem, a: Vector2, b: Vector2, t: float, shade: Color) -> void:
	var frame := posmod(floori(t * 16.0), 3)
	draw_bolt(c, a, b, frame, clampf(a.distance_to(b) * 0.35, 10.0, 28.0), Color(shade.lerp(Color.WHITE, 0.35), shade.a))
	draw_seg(c, a, b, MECH_DIR + "s4_arc_seg.png", 8.0, Color(LIGHT, shade.a * 0.55))


func _haze(c: CanvasItem, body: Vector2, floor_y: float, _t: float, color: Color, heat: float, no: int, s := {}) -> void:
	var r := Rig.skeleton(no,s)
	var k: float = s.gait.scale if s.has("gait") else 1.
	var foot := (r.size.y-r.center.y*r.unit)
	var altitude := maxf(0., floor_y-body.y-foot*k)
	var strength := 1.-smoothstep(0., 102., altitude)
	if strength > .005:
		var at := Vector2(body.x, floor_y-1.)
		c.draw_set_transform_matrix(Transform2D(0,Vector2(1,.12),0,at))
		halo(c,Vector2.ZERO,r.width*.55*k,Color("050320"),.78*strength)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	halo(c,body,r.width*.72*k,color,.13+.21*heat)


# Light and material cues use bone space. Front feet kick up grains only
# near the ground. Rain starts at the bowed horn, not the boss centre.
func _detail(c: CanvasItem, b, m: Dictionary, p: Vector2, t: float, floor_y: float,
		s: Dictionary, bones: Array[Transform2D]) -> void:
	var no: int = b.no
	var r := Rig.skeleton(no,s)
	if no == 1:
		var lantern:=Rig.Actions.socket(1,"crown",r,bones,s,t)
		var lit: bool = m.get("opening", 0.) <= 0.
		if lit: halo(c, lantern, 22.+4.*sin(t*4.), Color("ffcd37"), .36+.38*s.q)
	elif no == 5:
		for name in ["horn", "drop"]:
			var id := r.bones.find(name)
			var from := bones[id]*r.tip[id]
			var k := fposmod(t*1.34+id*.367,1.)
			var drip := from + Vector2(0.,4.+k*k*32.)
			halo(c, drip, 4., ICE, .42*(1.-k))
			dot(c, drip, 1.+k*.7, Color(SEA, .85*(1.-k)))
			dot(c, drip-Vector2(.3,.9), .78, Color(LIGHT, 1.-k))
	elif no == 7:
		halo(c,Rig.Actions.socket(7,"canopy",r,bones,s,t), 22., ICE, .19+.08*cos(t*4.13)+.28*s.q)
	elif no == 8:
		var id := r.bones.find("face")
		var nose := bones[id]*r.tip[id]
		for j in 4:
			var a := fposmod(t*.84+j*.091,1.)
			var mist := nose + Vector2(b.face*(2.+19.*a),-9.*a*a+sin(7.*a+j)*a)
			halo(c,mist,2.+a*6.,ICE,.49*sin(a*PI))
	if s.has("gait") and not r.feet.is_empty():
		if not s.gait.grounded or absf(s.spin)>.01 or not Game.settings.get("motion",true): return
		var stride: Dictionary = s.gait
		for id in Rig.group(no):
			var skeleton := Rig.skeleton(id,s)
			var contacts := bones if id==Rig.group(no).back() else Rig.solve(id,s,t,p,b.face)
			for limb in skeleton.feet:
				var leg: Array = skeleton.feet[limb]
				var at := contacts[leg[1]]*skeleton.tip[leg[1]]
				var u := Rig.Stride.cycle(id,stride,leg[3])
				if u>.21 or stride.speed<15. or absf(at.y-floor_y)>23.: continue
				var color := Color("e3b477") if no!=8 else ICE
				for j in 3:
					var dust := at+Vector2(-b.face*u*(18.+18.*j),-(3.+j)*sin(u*14.))
					dot(c,dust,.53+.34*j,Color(color,.82*(1.-u/.21)))
		return
	if no not in [2,3,4,8,15] or absf(s.spin) > .01: return
	var speed: float = maxf(s.walk, s.hit)
	if speed < .12: return
	for i in range(1,r.bones.size()):
		if r.bones[i].get_slice("_",0) not in ["foot","paw","knee","shin","heel","spur"]: continue
		var at := bones[i]*r.tip[i]
		if absf(floor_y-at.y) > 8.: continue
		for j in 3:
			var u := fposmod(t*2.11+j*.29+i*.52,1.)
			var dust := Vector2(at.x-b.face*u*(4.+j*4.),floor_y-1.-(4.+j)*sin(PI*u))
			dot(c,dust,.56+.79*(1.-u),Color("d9b8a3",.84*speed*(1.-u)))


func _front(c: CanvasItem, b, m: Dictionary, p: Vector2, time: float, _q: float) -> void:
	if m.get("opening",0.)>0. or m.get("counter",0.)>.15:
		# A stagger remains a physical reaction, with cold sparks leaving
		# the struck armour rather than a prompt on top of the target.
		for i in 4:
			var u:=fposmod(time*1.67+.25*i,1.)
			dot(c,p+Vector2(b.face*(10.+i*4.),9.-u*22.),1.2-u,Color(ICE,1.-u))


func draw(b, f, c: CanvasItem, t: float, m: Dictionary) -> void:
	var cam: Vector2 = f.dive.view.cam
	# Keep the physical root through the last transform. A rounded hip
	# would move planted feet even on frames with exact world anchors.
	var p:Vector2=m.p-cam
	var y: float = b.origin.y-cam.y
	var q: float = b.fraction if m.state=="charge" else 0.0
	var s := Rig.cues(b,m)
	var ink := Color.WHITE
	if m.counter > 0.: ink = Color(.87,1.08,1.15)
	if m.hurt > 0.: ink = ink.lerp(Color(1.68,1.33,1.28), smoothstep(0.,.115,m.hurt))
	var center := p
	if s.has("gait"): y = s.gait.floor-cam.y
	else: center += Vector2.DOWN*Rig.ground_offset(b.no,b.origin.y-m.p.y)
	if b.no==2 and Carapace.active(m):
		Carapace.draw(c,b,m,center,t,s,ink)
		return
	_haze(c,center,y,t,tint(b.no),q,b.no,s)
	var bones := Rig.paint(c,b,center,t,s,ink)
	_detail(c,b,m,center,t,y,s,bones)
	var detail := Rig.skeleton(111 if b.no == 11 else b.no,s)
	preload("res://game/world/warden_element.gd").draw(self,c,b.no,detail,bones,t,s)
	if m.state=="strike" and not m.has("combo"):
		_lashing(c,b,cam,m,t)
	_front(c,b,m,p,t,q)


func _lashing(c: CanvasItem, b, cam: Vector2, m: Dictionary, time: float) -> void:
	# Render the exact same articulated chain used by weapon intersection.
	var ink := tint(b.no)
	if b.lash.size()<2:return
	var seg_path := MECH_DIR + ("s3_beam_seg.png" if b.no == 1 else "s4_arc_seg.png")
	for i in range(b.lash.size() - 1):
		var a: Vector2 = b.lash[i] - cam
		var ep: Vector2 = b.lash[i + 1] - cam
		draw_seg(c, a, ep, seg_path, 9.0, Color(ink, 0.88))
		draw_seg(c, a, ep, MECH_DIR + "s3_beam_seg.png", 4.5, Color(LIGHT, 0.72))
	for i in range(b.lash.size()-1,-1,-1):
		var joint:Vector2=b.lash[i]-cam
		if i==5:
			halo(c,joint,14,ink,0.48)
			draw_sprite(c, VFX_DIR + "vfx_impact_starburst.png", joint, Vector2.ONE * 18.0, time * 2.0, Color(ICE if m.brace else ink, 0.92))
			draw_sprite(c, VFX_DIR + "boss_reactor_node_lit.png", joint, Vector2.ONE * 11.0, time * 2.0, ICE if m.brace else ink.lerp(Color.WHITE, 0.3))
		else:
			draw_sprite(c, VFX_DIR + "boss_reactor_node_lit.png", joint, Vector2.ONE * 6.5, time + i, ink.lerp(Color.WHITE, 0.2))
