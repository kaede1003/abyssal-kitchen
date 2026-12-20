extends RefCounted
## Inks shared by the six opening shots. Shapes are in panel-local space.
const FONT = preload("res://game/assets/fonts/NotoSC-Bold.otf")
const KEY := Color("160f23")
const PAPER := Color("fff5d9")
const GOLD := Color("ffc045")
const RED := Color("f75030")
const BLUE := Color("a8ffff")
const WHITE := Color("fffdf1")
static var _rocks: Array[Texture2D] = []


static func polygon(c: CanvasItem, vertices: PackedVector2Array, color: Color, edge := 0.0) -> void:
	c.draw_colored_polygon(vertices,color)
	if edge > 0:
		var line := vertices.duplicate()
		line.append(vertices[0])
		c.draw_polyline(line,KEY,edge,true)


static func star(c: CanvasItem, p: Vector2, radius: float, color: Color) -> void:
	if radius < 1:
		return
	var points := PackedVector2Array()
	for j in 8:
		points.append(p + Vector2(radius if j%2==0 else radius*.20,0).rotated(PI*j/4))
	c.draw_colored_polygon(points,color)
	c.draw_circle(p,radius*.17,WHITE)


static func rays(c: CanvasItem, p: Vector2, reach: float, gap: float, t: float, color: Color, count := 65) -> void:
	for i in count:
		var length := gap * (.86 + .15*sin(i*33.41) + .09*sin(14*t+i*32.81))
		var angle := i*TAU/count + sin(i*32.1)*.044
		var start := p+Vector2(length,0).rotated(angle)
		var end := p+Vector2(reach,0).rotated(angle)
		var width := Vector2(0,1.6+(i%4)*1.1).rotated(angle)
		c.draw_colored_polygon(PackedVector2Array([start,end+width,end-width]),color)


static func speed(c: CanvasItem, box: Vector2, t: float, slope: float, color: Color, count := 32) -> void:
	for i in count:
		var run := 60 + (i*141)%220
		var x := (box.x+run*2)*fposmod(i*.43917-(.157+i%8*.041)*t,1.0)-run
		var y := box.y*fposmod(i*.52139+.135,1.0)
		var p := Vector2(x,y).round()
		var v := Vector2(run,run*slope)
		var alpha := color.a*(.42+.13*(i%5))
		c.draw_colored_polygon(PackedVector2Array([p,p+v,p+Vector2.UP*(1+i%4)]),Color(color,alpha))


static func burst(c: CanvasItem, point: Vector2, radius: float, corners: int, time: float, tone: Color, lift := 1.0) -> void:
	var shape := PackedVector2Array()
	for j in corners*2:
		var r := (.61 if j%2==0 else 1.0) + .14*sin(j*24.2+time)
		var direction := Vector2.from_angle(PI*j/corners)
		shape.append(point+direction*Vector2(1,lift)*r*radius)
	c.draw_colored_polygon(shape,tone)


static func _outline(c: CanvasItem, shape: PackedVector2Array, tint: Color, thickness: float) -> void:
	var line := shape.duplicate()
	line.append(shape[0])
	c.draw_polyline(line,tint,thickness,true)


static func _balloon(c: CanvasItem, radii: Vector2, tail: Vector2, alarm: bool) -> void:
	var shell := PackedVector2Array()
	var n := 40 if alarm else 28
	for i in n:
		var angle := TAU*i/n
		var u := Vector2.from_angle(angle)
		var jitter := .035*sin(i*17.67) if alarm else .013*sin(i*4.31)
		var r := .92 + (.15 if i%2 else 0.0) if alarm else 1.0
		var oval := Vector2(signf(u.x)*pow(absf(u.x),.77),signf(u.y)*pow(absf(u.y),.76))
		shell.append(oval*radii*(r+jitter))
	var vec := (tail/radii).normalized()
	var elbow := radii*vec*.66
	var spread := vec.orthogonal()*Vector2(23,18)
	var tip := PackedVector2Array([elbow+spread,tail,elbow-spread])
	var fill := WHITE if alarm else PAPER
	var shade := Transform2D(0,Vector2(5,7))*shell
	polygon(c,shade,KEY)
	polygon(c,tip,fill)
	_outline(c,tip,KEY,8)
	_outline(c,shell,KEY,9)
	polygon(c,shell,fill)
	polygon(c,tip,fill)


static func dialogue(c: CanvasItem, p: Vector2, tail: Vector2, lines: Array, clock: float, zoom: float, reduced: bool, alarm := false) -> void:
	if clock < 0.0:
		return
	# The bubble has to fit the narrowest pose of the moving panel.
	# Measure on the fallback font too. A long translation should shrink
	# inside the bubble instead of covering the pilot or the next panel.
	var printed:=PackedStringArray()
	var width_limit:=0.
	var widest:=0.
	var size:=36
	for line:String in lines:
		var translated:=L10n.t(line)
		printed.append(translated)
		width_limit=maxf(width_limit,line.length()*36.)
		widest=maxf(widest,FONT.get_string_size(translated,0,-1,size).x)
	var available:=width_limit if L10n.current in ["zh_CN","zh_TW"] else maxf(width_limit,223.)
	if widest>available:size=maxi(16,floori(size*available/widest))
	var radius:=Vector2(maxf(width_limit,minf(available,widest))*.5+39,lines.size()*22+27)
	var pop := 1.0
	if not reduced:
		pop = .58+.42*smoothstep(0,.108,clock) + .10*sin(clampf(clock/.23,0,1)*PI)
	var scale := pop*zoom
	var skew := 0.0 if reduced else (-.044 if alarm else -.017)*(1.0-smoothstep(.12,.46,clock))
	c.draw_set_transform(p.round(),skew,Vector2.ONE*scale)
	_balloon(c,radius,(tail-p)/zoom,alarm)
	var visible := 99
	if not reduced:
		# Word reveals follow the voiced beats, including the gasp,
		# the relieved pause before noticing the pot and the final laugh.
		var beats:Array=[]
		match lines[0]:
			"最后一单，": beats=[.03,.27,.61,.86,1.12,1.33,1.54,1.79,2.08,2.24]
			"糟了！": beats=[.03,.21,.42,1.05,1.28,1.51,1.73,2.04,2.22]
			"咦？锅还热着。": beats=[0,.20,1.34,1.67,1.95,2.23,2.43]
			"那就，": beats=[.43,.83,1.08,1.47,1.73,2.06,2.25]
		visible=0
		for beat in beats:
			if clock>=beat:visible+=1
		if beats.is_empty():visible=1+floori(clock/.15)
	var y := 14.0-(lines.size()-1)*22.0
	for index in lines.size():
		var line:String=lines[index]
		var localized:=printed[index]
		# A translated phrase finishes on the last voiced beat of the
		# original line even when its character count differs.
		var count:=ceili(localized.length()*clampf(float(visible)/line.length(),0.,1.))
		var text:=localized.left(count)
		var width:=FONT.get_string_size(localized,0,-1,size).x
		var tint:=Color("b33221") if index>0 and (alarm or line.contains("开张")) else KEY
		var inset:=7 if L10n.current in ["zh_CN","zh_TW","ja"] else 0
		var at:=Vector2(-width*.5+inset,y+(size-36)*.35)
		c.draw_string(FONT,at.round(),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)
		visible-=line.length()
		y += 44
	c.draw_set_transform(Vector2.ZERO)


static func lettering(c: CanvasItem, p: Vector2, text: String, size: int, angle: float, clock: float, reduced: bool, warm := true) -> void:
	if clock < 0:
		return
	var scale := 1.0 if reduced else .62+.38*smoothstep(0,.12,clock)+.18*sin(PI*clampf(clock/.27,0,1))
	var original_width:=FONT.get_string_size(text,0,-1,size).x
	text=L10n.t(text)
	var width:=FONT.get_string_size(text,0,-1,size).x
	if width>original_width and width>0.:
		size=maxi(16,roundi(size*original_width/width))
		width=FONT.get_string_size(text,0,-1,size).x
	var position := Vector2(-width*.5+size*.15,size*.35)
	var back := RED if warm else Color("16b4cc")
	var front := GOLD if warm else BLUE
	c.draw_set_transform_matrix(Transform2D(angle, Vector2.ONE*scale, .14, p.round()))
	c.draw_string_outline(FONT,position+Vector2(5,10),text,0,-1,size,15,KEY)
	c.draw_string_outline(FONT,position,text,0,-1,size,12,WHITE)
	c.draw_string_outline(FONT,position,text,0,-1,size,8,KEY)
	c.draw_string(FONT,position,text,0,-1,size,back)
	c.draw_string(FONT,position-Vector2(0,5),text,0,-1,size,front)
	c.draw_set_transform(Vector2.ZERO)


## Two small deterministic sprites, shaded in discrete bands with a chipped
## outer rim and three crater rings. Reused in the distant asteroid belt.
static func _meteor(index: int) -> Texture2D:
	if not _rocks.is_empty():
		return _rocks[index]
	var palette := [KEY,Color("2d213e"),Color("49394f"),Color("695163"),Color("917071"),Color("c98c74"),Color("ffcc8c")]
	for variant in 2:
		var image := Image.create(88,88,false,Image.FORMAT_RGBA8)
		var noise := FastNoiseLite.new()
		noise.seed = 42737+variant*64
		noise.frequency = .067
		for y in range(2,86):
			for x in range(2,86):
				var u := Vector2(x-44,y-44)/37.0
				var angle := u.angle()
				var scale := .93+.058*cos(5*angle+variant*4.1)+.047*sin(8*angle-variant)+.018*sin(angle*19)
				var cracks := noise.get_noise_2d(x,y)
				var d := u.length()/scale + cracks*.068
				if d > 1.0:
					continue
				var light := u.dot(Vector2(.63,-.78)) + sqrt(maxf(0,1.0-d*d))*.39
				light += cracks*.42 + .19*noise.get_noise_2d(x*2.4,y*2.4)
				for hole: Vector3 in [Vector3(-.35,-.24,.25),Vector3(.25,.42,.20),Vector3(.46,-.23,.14)]:
					var k := u-Vector2(hole.x,hole.y)
					var depth := k.length()/hole.z + cracks*.17
					if depth < 1.19:
						light += .25 if depth>.94 else -.43-k.normalized().dot(Vector2(.36,-.61))*.65
				var id := clampi(2+roundi(light*2.45),1,6)
				if d > .89 and light > .19:
					id = maxi(id,5)
				if d > .96:
					id = 0
				image.set_pixel(x,y,palette[id])
		_rocks.append(ImageTexture.create_from_image(image))
	return _rocks[index]


static func rock(c: CanvasItem, p: Vector2, diameter: float, angle: float, variant: int, ink := Color.WHITE) -> void:
	c.draw_set_transform(p.round(),angle)
	c.draw_texture_rect(_meteor(variant%2),Rect2(Vector2.ONE*(-diameter*.5),Vector2.ONE*diameter),false,ink)
	c.draw_set_transform(Vector2.ZERO)
