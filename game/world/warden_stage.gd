extends RefCounted
## Everything on this stage is in the same twenty-pixel tile space as
## terrain and collision. The player's silhouette is drawn over this pass.
const Rig = preload("res://game/world/warden_rig.gd")
const Lanes = preload("res://game/world/warden_lanes.gd")
const INK := Color("100e26")
const LIGHT := Color("fff4ca")
const ICE := Color("9cffff")
const SEA := Color("3ccdf6")
const EMBER := Color("ff6940")
const TONES := ["ffffff","e2ff72","ff9866","ffc675","fc8871","77eaff","64ffdf","ec9aff",
	"9adfff","4ebdff","cd9aff","f086d8","7af6b7","70d8ff","ffb056","ff772d","ffba61"]
static var _glare: GradientTexture2D
var _lanes = Lanes.new()


static func tint(no: int) -> Color:
	return Color(TONES[no])


static func halo(c: CanvasItem, p: Vector2, radius: float, color: Color, amount: float) -> void:
	if _glare == null:
		_glare = GradientTexture2D.new()
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0,0.2,0.55,1])
		ramp.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.81),Color(1,1,1,0.21),Color.TRANSPARENT])
		_glare.gradient = ramp
		_glare.fill = GradientTexture2D.FILL_RADIAL
		_glare.fill_from = Vector2(0.5,0.5)
		_glare.fill_to = Vector2(1,0.5)
		_glare.width = 64
		_glare.height = 64
	c.draw_texture_rect(_glare, Rect2(p-Vector2.ONE*radius, Vector2.ONE*radius*2), false, Color(color,amount))


static func dot(c: CanvasItem, p: Vector2, radius: float, color: Color) -> void:
	p = (p*2).round()*0.5
	c.draw_rect(Rect2(p - Vector2.ONE*radius, Vector2.ONE*radius*2), color)


static func glint(c: CanvasItem, p: Vector2, r: float, color: Color) -> void:
	p = p.round()
	c.draw_line(p + Vector2.UP*r, p + Vector2.DOWN*r, color, 1.0)
	c.draw_line(p + Vector2.LEFT*r*0.7, p + Vector2.RIGHT*r*0.7, color, 1.0)
	dot(c,p,minf(1.6,r*0.33),LIGHT)


static func gem(c: CanvasItem, p: Vector2, r: float, color: Color, angle := 0.0) -> void:
	var axis := Vector2.from_angle(angle)*r
	var up := axis.orthogonal()*1.55
	var a := p-axis
	var b := p+axis
	var d := p-up
	var e := p+up
	c.draw_colored_polygon(PackedVector2Array([a,d,b,e]),color.darkened(0.4))
	c.draw_colored_polygon(PackedVector2Array([a,d,p,e]),color)
	c.draw_line(a,d,LIGHT,0.9)
	c.draw_line(p,d,Color("fff2cebd"),0.65)
	dot(c,p,0.75,LIGHT)


static func spark(c: CanvasItem, a: Vector2, b: Vector2, t: float, shade: Color) -> void:
	var points := PackedVector2Array([a])
	var v := (b-a).normalized().orthogonal()
	for i in range(1,6):
		var amp := sin(floor(t*16.0)+i*2.3)*3.8
		points.append((a.lerp(b,i/6.0)+v*amp).round())
	points.append(b)
	c.draw_polyline(points,Color(shade,0.34),3.5)
	c.draw_polyline(points,shade,1.35)
	c.draw_polyline(points,LIGHT,0.52)


func _haze(c: CanvasItem, body: Vector2, floor_y: float, t: float, color: Color, heat: float, no: int) -> void:
	# Particles do not reveal the other side of the gate. The fog layer
	# and the player's tether are drawn after the guardian.
	var center := Vector2(body.x,floor_y-2)
	c.draw_set_transform_matrix(Transform2D(0,Vector2(1,0.12),0,center))
	c.draw_circle(Vector2.ZERO,57,Color("0a061b99"))
	c.draw_circle(Vector2.ZERO,42,Color("06051998"))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	halo(c,body,92,color,0.14+0.16*heat)
	for i in 12:
		var k := fposmod(t*0.35+i*0.381,1.0)
		var p := body + Vector2(sin(i*2.4+t*0.92)*(65+9*cos(i*4.6)), 42-105*k)
		var strength := sin(k*PI)
		dot(c,p,0.6+0.8*strength,Color(color,strength*0.75))
		if i % 4 == 1 and no in [1,4,8,10,11,16]:
			glint(c,p,1.5+2*strength,Color(color,strength))


func _orbits(c: CanvasItem, p: Vector2, time: float, heat: float, front: bool) -> void:
	for k in 5:
		var speed := 0.18 + k*0.047
		var axis := Vector2.from_angle(k*1.23 + time*speed + heat*0.17)
		var across := axis.orthogonal()
		var r := 46.0+5.9*k
		var color := Color("ffc662") if k%2 else Color("c997ff")
		var pts := PackedVector2Array()
		for i in 37:
			var ang := i*PI/36 + (0.0 if front else PI)
			pts.append((p+axis*cos(ang)*r+across*sin(ang)*r*0.42).round())
		c.draw_polyline(pts, Color(INK,0.45),2)
		c.draw_polyline(pts, Color(color,0.33+0.37*heat),0.8)
		var s := time*(0.4+k*0.19)+k*2.9
		if (sin(s)>0) == front:
			var tick := p+axis*cos(s)*r+across*sin(s)*r*0.42
			halo(c,tick,9,color,0.64)
			gem(c,tick,2.8,color,s)


func _back(c: CanvasItem, b, m: Dictionary, p: Vector2, t: float, q: float, floor_y: float) -> void:
	var no: int = b.no
	var band := tint(no)
	var face: float = b.face
	match no:
		1:
			for j in [-1,1]:
				var root := p+Vector2(j*41,21)
				for k in 3:
					var bulb := root+Vector2(j*(14+k*6),-22-k*14+5*sin(t*2+k))
					c.draw_line(root,bulb,Color("459056"),2)
					halo(c,bulb,10,band,0.47)
					c.draw_circle(bulb,3.6,Color("749b41"))
					c.draw_circle(bulb+Vector2.UP,2.4,band)
		2:
			var shades := ["f27d47","59e5e0","a199ff"]
			for j in 3:
				var a := p+Vector2(-42,-17-j*9-q*(j+1)*3)
				var u := Vector2(28+6*j,-16)
				var v := Vector2(33+4*j,-16)
				var poly := PackedVector2Array([a,a+u,a+v+Vector2(29,0),a+Vector2(78,4)])
				c.draw_polyline(poly,Color("1f2345"),6)
				c.draw_polyline(poly,Color(shades[j]),2.5)
				c.draw_polyline(poly,Color("ffeea3ce"),0.7)
		3:
			for i in 32:
				var s := fposmod(i*0.325+t*0.59,1)
				var angle := i*0.88 + t*2.1
				var grain := p+Vector2(sin(angle)*(42+s*27),45-76*s+cos(angle)*8)
				dot(c,grain,1+fposmod(i*0.29,1),Color(band,1-s*0.66))
		4:
			for side in [-1,1]:
				var top := p+Vector2(side*38,-30)
				var fruit := top+Vector2(side*(16+9*sin(t*3)),51-22*q)
				var points := PackedVector2Array()
				for i in 10:
					var s := i/9.0
					points.append(top.lerp(fruit,s)+Vector2(sin(s*PI)*side*10,0))
				c.draw_polyline(points,INK,4)
				c.draw_polyline(points,Color("6fa842"),2)
				c.draw_circle(fruit,8.5,INK)
				c.draw_circle(fruit,7,Color("b83c64"))
				c.draw_circle(fruit-Vector2(2,2),4.5,band)
				dot(c,fruit-Vector2(3,3),1.5,LIGHT)
		5:
			for j in 9:
				var u := Vector2.from_angle(-2.53+j*0.248)
				var a := p+u*(45+7*sin(j*2.33))
				gem(c,a,3.3+(j%3),Color("81dadd"),u.angle()+PI/2)
				dot(c,a+Vector2(0,fposmod(t*42+j*3.7,18)),1.0,SEA)
		6:
			for i in 7:
				var ray := Vector2.from_angle(-2.91+i*0.42+sin(t*1.8)*0.12)
				var fin := p+ray*(53+q*14)
				var shell := PackedVector2Array([p,fin-ray.orthogonal()*7,fin+ray*9,fin+ray.orthogonal()*7])
				c.draw_colored_polygon(shell,Color("267f9299"))
				c.draw_polyline(shell,Color("8ef6dcaa"),1.6)
				c.draw_line(p,fin,Color("7ef1e5aa"),1.1)
		7:
			for i in 5:
				var at := p+Vector2((i-2)*29,32+sin(i+t*2.1)*7)
				c.draw_line(at-Vector2(0,34),at,Color("8976c7"),0.7)
				c.draw_colored_polygon(PackedVector2Array([at-Vector2(7,0),at+Vector2(7,0),at+Vector2(0,9)]),Color("674b90"))
				c.draw_line(at-Vector2(7,0),at+Vector2(7,0),Color("91f9ee"),2)
			if q>0:
				var crest := fposmod(q*3,1)
				c.draw_arc(p,53+13*crest,PI*1.03,PI*1.97,28,Color(band,1-crest),2.3)
		8:
			for j in 8:
				var u := j*(TAU/8)+t*0.22
				var at := p+Vector2(cos(u)*66,sin(u)*51)
				halo(c,at,17,ICE,0.3)
				gem(c,at,5,band,0.24*sin(u*2+t))
		9:
			for k in 6:
				var s := fposmod(t*0.46+k*0.325,1)
				var at := p+Vector2(sin(t*2+k)*63,41-101*s)
				c.draw_arc(at,1.7+k%4,0,TAU,10,Color("94e8ff8f"),0.65)
				dot(c,at+Vector2(-1,-1),0.65,LIGHT)
		10:
			for j in 6:
				var s := -PI + j*PI/5
				var axis := Vector2.from_angle(s+sin(t)*0.054)
				var at: Vector2 = p+axis*(57+(q*13 if j<int(q*6+1) else 0))
				gem(c,at,4+2*(j%2),ICE if j%2 else band,s+PI/2)
		11:
			var shadow := p+Vector2(face*103,-12+8*sin(t*2.2))
			halo(c,shadow,46,Color("a578ff"),0.27)
			c.draw_set_transform_matrix(Transform2D(-0.1,Vector2(face,1),0,shadow))
			c.draw_texture(Rig.Art.texture(b.id),-Rig.CENTER,Color("ac92ff6a"))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
			c.draw_circle(p+Vector2(0,-14),49,Color("230d38"))
			c.draw_arc(p+Vector2(0,-14),50,-2.9,0.24,47,Color("ff9db7"),1.4)
			c.draw_arc(p+Vector2(0,-14),52,-3.1,0.44,48,Color("ed88ff76"),1.1)
		12:
			for i in 9:
				var loc := p + Vector2(16*(i-4),-38+sin(i*1.7+t*1.9)*7)
				var bright := i<=q*9 or q<=0
				c.draw_line(loc,loc+Vector2((4-i)*6,23),Color("c2ac7a"),1.2)
				halo(c,loc,10,band,0.44 if bright else 0.06)
				gem(c,loc,2.1,band if bright else Color("627078"))
		13:
			for j in [-1,1]:
				var end := p+Vector2(j*64,12+12*cos(t*1.8))
				var bolt := EMBER if j==m.flow else SEA
				spark(c,p+Vector2(26*j,-25),end,t,bolt)
				c.draw_arc(end,8,0.4,TAU-0.52,17,bolt,3)
				halo(c,end,13,bolt,0.44)
		15:
			for i in 13:
				var chim := (i%3-1)*23
				var age := fposmod(t*(0.65+0.48*q)+i*0.287,1)
				var smoke := p+Vector2(chim+sin(i*4+t)*6,-29-age*39)
				dot(c,smoke,2+age*4,Color("ffe5be",0.62*(1-age)))
				dot(c,smoke-Vector2(0,7),1.4,Color(EMBER,1-age))
		16: _orbits(c,p,t,q,false)


func _front(c: CanvasItem, b, m: Dictionary, p: Vector2, time: float, q: float, hit: float) -> void:
	var no: int = b.no
	var band := tint(no)
	var tone := LIGHT.lerp(EMBER, q)
	match no:
		1:
			for i in 5:
				var lit := absf(i-2.0) <= (1.05-q)*2.7
				var lamp := p+Vector2((i-2)*11.8,-40+absf(i-2)*3.7)
				if lit:
					halo(c,lamp,11.0+q*2.4,band,0.65)
					glint(c,lamp,3,LIGHT)
				else:
					c.draw_circle(lamp,3.4,Color("422538"))
		4:
			for j in 5:
				var loc := p+Vector2((j-2)*19,-33+cos(j*3)*5)
				for k in 4:
					c.draw_circle(loc+Vector2.from_angle(k*PI/2+time)*2.8,1.7,tone)
				dot(c,loc,1.15,Color("ffff90"))
		8:
			for j in 4:
				var trail := fposmod(time*1.1+j*0.21,1)
				dot(c,p+Vector2(b.face*28*trail,24-9*trail),1.3+2*trail,Color(ICE,1.0-trail))
		9:
			for j in 5:
				var lit := j/5.0 > q or q == 0
				dot(c,p+Vector2(b.face*(9+j*3),10),1,Color("ffcd6c") if lit else Color("162437"))
		10:
			for j in 3:
				if q * 3.0 < j: continue
				for i in [-1,1]: glint(c,p+Vector2(i*(21+j*9),7-j*9),4.8,ICE)
		15:
			halo(c,p+Vector2(0,21),23+11*q,EMBER,0.47)
			c.draw_arc(p+Vector2(0,21),13,time*4,time*4+4.3,18,LIGHT,1.1)
		16: _orbits(c,p,time,q,true)
	if m.state == "charge" or m.counter > 0.0:
		var phase := maxf(q,0.35) if m.state=="charge" else 1.0
		var mark := p+Vector2(b.face*14,3)
		halo(c,mark,17+10*phase,ICE,0.42*phase)
		for i in 4:
			var angle := i*PI/2+time*1.6
			c.draw_arc(mark,11,angle,angle+0.62,6,ICE,1.3)
		glint(c,mark,3.5,ICE)


func draw(b, f, c: CanvasItem, t: float, m: Dictionary) -> void:
	var cam: Vector2 = f.dive.view.cam
	var p: Vector2 = (m.p - cam).round()
	var y: float = b.origin.y-cam.y
	var q: float = b.fraction if m.state=="charge" else 0.0
	var hit: float = clampf(1.0-(m.window-m.timer)/0.30,0.0,1.0) if m.state=="strike" else 0.0
	var shade := tint(b.no)
	_haze(c,p,y,t,shade,q,b.no)
	_back(c,b,m,p,t,q,y)
	var ink := Color.WHITE
	if m.hurt > 0: ink = Color(1.35,1.16,1.25,1)
	if m.counter > 0: ink = Color(0.87,1.08,1.15,1)
	var spin := 0.0
	if b.no == 2 and m.state == "strike":
		spin = b.face * TAU * sin(PI * clampf(1.0-m.timer/maxf(m.window,0.01),0,1))
	Rig.paint(c,b,p,t,q,hit,ink,spin)
	_front(c,b,m,p,t,q,hit)
	if m.state == "charge" or m.state == "strike":
		_lashing(c,b,p,b.origin-cam,m,t)
		_lanes.paint(self,b,f,c,m,cam,t)


func _lashing(c: CanvasItem, b, p: Vector2, floor_pos: Vector2, m: Dictionary, time: float) -> void:
	# Reachable, articulated forelimb. Its tip is also the blade collider.
	var start := p+Vector2(b.face*33,23)
	var mark := floor_pos+Vector2(-b.face*26,-24)
	var align := 1.0 if m.state=="charge" else clampf(m.timer/m.window,0,1)
	var end := start.lerp(mark,align)
	var ink := tint(b.no)
	for i in range(5,-1,-1):
		var s := i/5.0
		var joint := start.lerp(end,s)+Vector2(0,4.0*sin(s*PI)*sin(time*6))
		if i==5:
			halo(c,joint,12,ink,0.37)
			gem(c,joint,4.8,ICE if m.brace else ink,time*2)
		else:
			dot(c,joint,2.9,INK)
			dot(c,joint,2,ink.darkened(0.26))
			dot(c,joint-Vector2.ONE,0.65,LIGHT)
