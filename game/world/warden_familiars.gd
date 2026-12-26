extends RefCounted
## All the moving marks below use the same origin and end as the attack.
## Small wardens inherit their parent's crests, but hinge separate wings,
## legs and eyes around their own eight-pixel target.
const Art = preload("res://game/world/warden_stage.gd")
const Crest = preload("res://game/world/warden_plumes.gd")
const BLAST := 17.
const RUSH := [2,3,6,9,14]
const SEED := [4,7,11,15,16]
const INK := Color("170d2d")
const LIGHT := Color("fff5c5")
const WARN := Color("ff714c")
const JADE := Color("6bffdb")
const TEX_LANTERN := "res://game/art/v38/vfx/familiar_lantern.png"
const TEX_CARAPACE := "res://game/art/v38/vfx/familiar_carapace.png"
const TEX_SIPHON := "res://game/art/v38/vfx/familiar_siphon.png"
const TEX_SHARD := "res://game/art/v38/vfx/familiar_shard.png"
static var _cache := {}


static func tint(no: int) -> Color:
	return Art.tint(no)


static func _body(no: int) -> Texture2D:
	if _cache.has(no): return _cache[no]
	var path := TEX_LANTERN
	if no in RUSH: path = TEX_CARAPACE
	elif no in [7,12,15]: path = TEX_SIPHON
	elif no in [5,8,11]: path = TEX_SHARD
	_cache[no] = Art.tex(path)
	return _cache[no]


static func _part(c: CanvasItem, no: int, p: Vector2, scale: float, angle: float, face := 1., opacity := 1.) -> void:
	var plate := Crest.texture(no)
	c.draw_set_transform(p, angle, Vector2(face,1)*scale)
	c.draw_texture(plate, -.5*plate.get_size(), Color(Color.WHITE, opacity))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _wing(c: CanvasItem, p: Vector2, tip: Vector2, r: float, tone: Color) -> void:
	var mid := p.lerp(tip, .47)
	var n := p.direction_to(tip).orthogonal()*r
	c.draw_colored_polygon(PackedVector2Array([p,mid+n,tip,mid-n]), INK)
	c.draw_colored_polygon(PackedVector2Array([p,mid+n*.68,mid.lerp(tip,.82),mid-n*.68]), tone)
	c.draw_line(mid+n*.47,mid.lerp(tip,.64),LIGHT,.75)


static func _feather(c: CanvasItem, no: int, root: Vector2, side: float, beat: float, glow: float) -> void:
	var shade := tint(no)
	var accent := Color("f55dc5") if no==10 else Color("65daff") if no==13 else Color("ffb051")
	var lean := -(.32+.41*beat-glow*.27)
	var span := 12.+1.8*beat
	var leaf := Vector2.from_angle(lean)*Vector2(side,1.)
	var edge := leaf.orthogonal()*side
	var tip := root+leaf*span
	var heel := root+leaf*5.-edge*1.2
	if no==1 or no==4:
		# Buds at the ends of raised stems echo the lantern and fruit crowns.
		var node := root.lerp(tip,.6)+edge*1.4
		var stem := PackedVector2Array([root,root.lerp(node,.5)+edge*2.,node])
		c.draw_polyline(stem,INK,1.8)
		c.draw_polyline(stem,Color("9dc450"),.78)
		Art.halo(c,node,8.+glow*4.,shade,.61)
		_part(c,no,node,.61,side*(.31+.21*beat),side)
		Art.glint(c,node-Vector2(1.,1.),1.7,LIGHT)
		_wing(c,root+Vector2.DOWN*2.,tip-edge*3.,2.45,shade)
		return
	for j in 3:
		var end := tip+edge*(4.-j*3.5)-leaf*j*1.65
		var axis := heel.direction_to(end)
		var ridge := axis.orthogonal()*side
		var mid := root.lerp(end,.6)
		var wing := PackedVector2Array([root,mid+ridge*3.2,end,mid-ridge*2.])
		c.draw_colored_polygon(wing,INK)
		_wing(c,root,end,2.9,shade.darkened(.13*j))
		c.draw_line(mid+ridge*1.68,end-axis*.9,accent,.79)
		Art.dot(c,end-axis*1.5,.56,LIGHT)
		if j==0:
			Art.gem(c,mid,1.53,accent,axis.angle())
	if no==16:
		_part(c,no,root+leaf*5.7,.57,lean*side,side)


static func _birth(c: CanvasItem, no: int, a: Vector2, b: Vector2, u: float, t: float) -> void:
	var tone := tint(no)
	var unfold := smoothstep(.32, .97, u)
	var crest := b + Vector2.UP*(4*unfold)
	var power := .5 + .5*sin(PI*u)
	if Game.settings.motion:
		# Dots peel from the boss in two braids and condense into wings.
		var up := a.direction_to(crest).orthogonal()
		for j in 26:
			var step := 1.23*u - .027*j
			if step < 0. or step > 1.: continue
			var p := a.lerp(crest,step) + Vector2.UP*sin(step*PI)*13.
			var curl := up*sin(PI*step)*sin(t*14.+step*TAU)*5.
			for s: float in [-1., 1.]:
				Art.dot(c,p+curl*s,.5+(26.-j)*.024,Color(LIGHT if j < 4 else tone, 1.-j*.032))
	Art.halo(c,b,14.+13.*u,tone,power*.55)
	for s: float in [-1.,1.]:
		var drift := s*(1.-u)*(1.-u)*8.
		_part(c,no,crest + Vector2(s*(2.+6.*unfold)+drift, 1.),.23+.43*u,s*(1.-.39*unfold),s,.31+.65*u)
	for j in 4:
		var dir := Vector2.from_angle(TAU*j*.25+PI*.25+u*1.1)
		var p := b + dir*(21.-11.*u)
		Art.gem(c,p,1.1+u*.45,tone,dir.angle())
	Art.glint(c,b,3.+3.*unfold,LIGHT)


static func cast(c: CanvasItem, b: Dictionary, no: int, cam: Vector2, t: float, lead: float) -> void:
	var p: Vector2 = b.p - cam
	if b.has("hatch"):
		var u := clampf(1.-b.hatch.left/lead, 0., 1.)
		for row in b.hatch.nests: _birth(c,no,p,Vector2(row[0],row[1])-cam,u,t)
	if b.has("retort"):
		var origin := Vector2(b.retort.x,b.retort.y)-cam
		var u := clampf(1.-b.retort.left/.46,0.,1.)
		for j in (15 if Game.settings.motion else 4):
			var z := clampf(1.32*u-j*.024,0.,1.)
			var q := origin.lerp(p,z) + Vector2.UP*(sin(PI*z)*23.)
			if j == 0:
				Art.halo(c,q,16,JADE,.48)
				Art.glint(c,q,5,JADE)
			elif z > 0. and z < 1.: Art.dot(c,q,1.-j*.036,Color(JADE,1.-j*.061))


static func _release(c: CanvasItem, m: Dictionary, cam: Vector2, t: float, u: float) -> void:
	var no := int(m.familiar)
	var a := Vector2(m.cast_x,m.cast_y)-cam
	var tip := Vector2(m.track_x,m.track_y)-cam if no not in RUSH else Vector2(m.p)-cam
	var fade := 1.-smoothstep(.72,1.,u)
	var n := a.direction_to(tip)
	var tone := tint(no)
	if no in SEED and u >= .72:
		var z := (u-.72)/.28
		for i in 8:
			var side := Vector2.from_angle(i*TAU/8. + z*.19)
			var start := tip+side*BLAST*z*.8
			var end := tip+side*BLAST*(.73+z*.31)
			_wing(c,start,end,1.85,tone)
		Art.halo(c,tip,BLAST*1.35,tone,fade*.64)
		return
	if a.distance_squared_to(tip) < .1: return
	var tail := tip.move_toward(a, 29.)
	if no == 13:
		Art.spark(c,a,tip,t,tone)
	elif no in RUSH:
		for s: float in [-1.,1.]:
			_wing(c,tip+n.orthogonal()*s*3.,tail+n.orthogonal()*s*7.,1.8,tone)
	else:
		c.draw_line(tail,tip,Color(tone,.5*fade),2.1)
		c.draw_line(tail.lerp(tip,.57),tip,Color(LIGHT,fade),.95)
		_part(c,no,tip,.54,n.angle()+PI*.5,1.,fade)
		if no in [8,10]:
			for j in 3:
				Art.dot(c,tip.lerp(tail,.3+j*.27)+n.orthogonal()*sin(j+t*11.)*3.,1.,tone)
	Art.halo(c,tip,13.,tone,.47*fade)
	if no not in RUSH: Art.glint(c,tip,3.*fade,LIGHT)


static func _creature(c: CanvasItem, m: Dictionary, p: Vector2, t: float) -> void:
	var no := int(m.familiar)
	var s: float = m.facing
	var tone := tint(no)
	var beat := sin(t*16.+m.flank*.75)
	var strike: bool = m.state == "strike"
	var prep: bool = m.state == "charge"
	var glow: float = (1.-m.timer/m.duration) if prep else 0.
	var flare := LIGHT if m.hurt > .02 else tone
	Art.halo(c,p,14.+8.*glow,flare,.35+.24*glow)
	if no in [1,4,10,13,16]:
		# Light-bearing insects flap broad independent upper and lower wings.
		for side: float in [-1.,1.]:
			_feather(c,no,p+Vector2(side*3.,-2.),side,beat,glow)
			_wing(c,p,p+Vector2(10.*side,4.+2.*beat),2.5,flare)
			var antenna := p+Vector2(3.*side,-8.-cos(t*6.))
			c.draw_line(p,antenna,INK,1.5)
			Art.dot(c,antenna,.85,LIGHT)
	elif no in RUSH:
		# Rolling armour, dorsal spines or a living auger.
		for j in 3:
			var fin := Vector2(-s*(1.+j*3.2), -4.+j*1.5+sin(9.*t+j)*1.1)
			_part(c,no,p+fin,.86-j*.13,(-.7-j*.24)*s,s)
		if no == 14 or no == 3: _wing(c,p,p+Vector2(s*13.,0.),3.,LIGHT)
		if no == 2 or no == 6:
			for j in 3:
				var foot := p + Vector2(-6.+j*5.,4.)
				_wing(c,foot,foot + Vector2(2.*beat,4.),1.8,tone)
		else:
			for side: float in [-1.,1.]:
				_wing(c,p-Vector2(s*6.,0),p+Vector2(-12.*s,4.*side+2.*beat),2.,tone)
	elif no in [7,12,15]:
		for j in 3:
			var stem := p + Vector2(j*4.-4.,3.)
			var tail := stem + Vector2(2.*sin(t*7.+j),3.+j%2*3.)
			c.draw_line(stem,tail,INK,2.)
			c.draw_line(stem,tail,tone,.72)
			Art.dot(c,tail,.87,LIGHT)
		_part(c,no,p+Vector2.UP*4.,1.04,.1*beat)
	else:
		for side: float in [-1.,1.]:
			_part(c,no,p+Vector2(6.*side,-2.),.88,side*(.52+.24*beat),side)
		_part(c,no,p+Vector2.UP*4.,.83,.15*beat)
	# The same bright, aimable eye remains visible through wing closure.
	var body_tex := _body(no)
	if body_tex != null:
		var body_tint := LIGHT if m.hurt > .02 else tone.lerp(Color.WHITE, .42)
		c.draw_set_transform(p, .09 * beat * s, Vector2(s, 1.0))
		c.draw_texture_rect(body_tex, Rect2(-10.5, -8.0, 21.0, 16.0), false, body_tint)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var eye := p + Vector2(s*2.,0.)
	if prep or strike:
		Art.halo(c,eye,6.+5.*glow,WARN,.68)
		Art.glint(c,eye,2.+glow*3.,LIGHT)


static func paint(c: CanvasItem, m: Dictionary, cam: Vector2, t: float, life: float) -> void:
	var p: Vector2 = m.p - cam
	if m.state == "strike":
		_release(c,m,cam,t,clampf(1.-m.timer/m.duration,0.,1.))
	if m.maneuver > life-.36:
		var age: float = (life-m.maneuver)/.36
		for i in 3:
			var shift := Vector2.from_angle(i*TAU/3.)*(1.-age)*9.
			_part(c,m.familiar,p+shift,.58*age,i*TAU/3.,1.,age)
	else:
		_creature(c,m,p,t)
