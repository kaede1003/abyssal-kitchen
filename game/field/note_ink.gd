extends RefCounted
## Pencil lines, small labels and the specimens on the two pages.
const Art = preload("res://game/field/artwork.gd")
const Shapes = preload("res://game/field/life_shapes.gd")
const UI = preload("res://game/ui/ui.gd")
const Cast = preload("res://game/art/cast.gd")
const Data = preload("res://game/field/records.gd")
const ROCK = preload("res://game/field/pieces/seams.png")
const RELIEF = preload("res://game/field/pieces/relief.png")
const FACE = preload("res://game/art/robot/wardrobe.png")
const ChefLive2D = preload("res://game/art/chef_live2d.gd")
const INK := Color("392830")
const BODY := Color("594034")
const FADED := Color("855d44")
const GREEN := Color("10645a")
const TEAL := Color("185864")
const CORAL := Color("b33c25")
const AMBER := Color("fbbb38")
const PAPER := Color("fff0cc")
const TABS := ["15765b","ad4e29","116785","875039","7b456b","306279"]
const WASHES := ["67a944","ed922f","4b9cae","c7794a","95789c","388b83"]
const CULTURES := ["古代机械","石雕文明","遗忘部落","不死埋骨地"]


static func text(c: CanvasItem, p: Vector2, value: String, width: float, size: int, color := INK,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	value=L10n.t(value)
	var fs := size
	while fs>12 and UI.FONT.get_string_size(value,0,-1,fs).x>width:
		fs -= 1
	c.draw_string(UI.FONT,p.round(),value,align,width,fs,color)


static func label(c: Control, value: String, r: Rect2, size: int, tone := INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var fs := size
	while fs>13 and UI.FONT.get_string_size(value,0,-1,fs).x>r.size.x:
		fs -= 1
	return UI.label(c,value,r,fs,tone,align)


static func paragraph(c: Control, value: String, r: Rect2, size := 19, tone := BODY) -> Label:
	var p := UI.paragraph(c,value,r,size,tone)
	p.add_theme_constant_override("line_spacing",-2)
	p.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return p


static func _color(id: int) -> Color:
	return Color(TABS[posmod(id,TABS.size())])


static func line(c: CanvasItem, start: Vector2, end: Vector2, tint := BODY, width := 1.8) -> void:
	var vec := end-start
	var n := maxi(2,ceili(vec.length()/14))
	var pts := PackedVector2Array()
	var axis := vec.orthogonal().normalized()
	for i in n+1:
		var o := .43*sin(i*2.171+start.y)+.59*sin(i*1.013+start.x)
		pts.append(start+vec*float(i)/n+axis*o)
	c.draw_polyline(pts,tint,width,true)


static func arc(c: CanvasItem, center: Vector2, radii: Vector2, color := CORAL, stroke := 2.0) -> void:
	var path := PackedVector2Array()
	for i in 50:
		var a := -1.08+i*.135
		var p := Vector2.from_angle(a)*radii*(1.0+.023*cos(a*3)+.012*sin(a*11))
		path.append(center+p+Vector2(2.7*sin(a),.8*cos(a)))
	c.draw_polyline(path,color,stroke,true)


static func arrow(c: CanvasItem, a: Vector2, b: Vector2, bow: float, tone := BODY) -> void:
	var tangent := (b-a).normalized()
	var knee := a.lerp(b,.5)+tangent.orthogonal()*bow
	var path := PackedVector2Array()
	for i in 21:
		var u := i/20.0
		path.append(a.lerp(knee,u).lerp(knee.lerp(b,u),u)+Vector2(0,.5*sin(i*1.7)))
	c.draw_polyline(path,tone,2.3,true)
	var direction := (knee-b).normalized()*11.5
	line(c,b,b+direction.rotated(.52),tone,2.3)
	line(c,b,b+direction.rotated(-.49),tone,2.3)


static func brush(c: CanvasItem, box: Rect2, tone: Color) -> void:
	var p := box.position
	var w := box.size.x
	var h := box.size.y
	var shape := PackedVector2Array([Vector2(4,h*.22),Vector2(w*.36,h*.12),Vector2(w-4,0),
		Vector2(w-7,h*.13),Vector2(w+2,h*.16),Vector2(w-3,h*.29),Vector2(w,h*.68),
		Vector2(w-6,h*.67),Vector2(w-2,h*.90),Vector2(w*.48,h*.92),Vector2(0,h),
		Vector2(4,h*.78),Vector2(-2,h*.74),Vector2(3,h*.46),Vector2(-1,h*.28)])
	c.draw_colored_polygon(Transform2D(0,p)*shape,tone)


static func splash(c: CanvasItem, p: Vector2, radius: Vector2, tint: Color, salt := 0) -> void:
	for j in 6:
		var pts := PackedVector2Array()
		for k in 36:
			var a := TAU*k/36.0
			var r := 1.0-.06*j+.055*sin(2.7*k+j+salt)+.046*sin(k*1.2+j*.41)
			pts.append(p+Vector2.from_angle(a)*radius*r)
		c.draw_colored_polygon(pts,Color(tint,tint.a*.16))
	for i in 14:
		var a := i*2.45+salt
		var mid := p+Vector2.from_angle(a)*radius*(.9+.2*absf(cos(6.6*i)))
		c.draw_circle(mid,1.2+(i%4)*.74,Color(tint,tint.a*.67))


static func star(c: CanvasItem, p: Vector2, r: float, selected: bool, edge := BODY) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var a := TAU*i/10.0-1.61
		points.append(p+Vector2.from_angle(a)*r*(1.0 if i%2==0 else .52))
	c.draw_colored_polygon(points,AMBER if selected else Color("fff7d777"))
	points.append(points[0])
	c.draw_polyline(points,edge,maxf(1.4,r*.121),true)


static func leaf(c: CanvasItem, p: Vector2, v: Vector2, color: Color) -> void:
	var side := v.orthogonal()*.25
	var points := PackedVector2Array([p,p+v*.32+side*.68,p+v*.69+side*.63,p+v,
		p+v*.73-side*.57,p+v*.34-side*.76])
	c.draw_colored_polygon(points,color)
	line(c,p,p+v*.81,Color("fff2cc85"),1.2)


static func sprig(c: CanvasItem, p: Vector2, factor: float, shade := GREEN) -> void:
	var branch := Vector2(-43,-52)*factor
	line(c,p,p+branch,shade,1.6)
	for j in 4:
		var v := Vector2(-22,2) if j%2 else Vector2(6,-24)
		leaf(c,p+branch*((.5+j)/4.0),v*factor,Color(shade,.74+.23*(j%2)))
	leaf(c,p+.82*branch,branch*.47,shade)


static func stamp(c: CanvasItem, p: Vector2, word: String, truth: bool) -> void:
	var color := CORAL if truth else FADED
	c.draw_set_transform(p.round(),-.114)
	var edges := PackedVector2Array([Vector2(-44,-14),Vector2(-40,-19),Vector2(40,-19),
		Vector2(44,-15),Vector2(44,15),Vector2(40,19),Vector2(-40,19),Vector2(-44,15),Vector2(-44,-14)])
	c.draw_polyline(edges,Color(color,.77),2.35,true)
	line(c,Vector2(-38,15),Vector2(37,15),Color(color,.60),1.1)
	text(c,Vector2(-40,7),word,80,18,color,UI.CENTER)
	c.draw_set_transform(Vector2.ZERO)


static func icon(c: CanvasItem, symbol: String, center: Vector2, size: Vector2, tint := Color.WHITE, rim := false) -> void:
	if symbol.length()==4 and symbol[0]=="B":
		var boss_tex := Art.portrait(symbol)
		if boss_tex:
			_expand_tex(c,boss_tex,center,size,tint,rim)
		return
	var raw := Art.texture(symbol)
	if not raw: return
	if raw is AtlasTexture:
		var tile := raw as AtlasTexture
		var region := tile.region
		if symbol[0]=="C":
			region = Shapes.AREAS[int(symbol.substr(1))-1]
		_expand(c,tile.atlas,region,center,size,tint,rim)
	else:
		_expand_tex(c,raw,center,size,tint,rim)


static func _expand_tex(c: CanvasItem, source: Texture2D, center: Vector2, size: Vector2, tint: Color, rim := false) -> void:
	var src := source.get_size()
	if src.x<=0 or src.y<=0: return
	var scale := minf(size.x/src.x,size.y/src.y)
	var span := (src*scale).round()
	var box := Rect2((center-span*.5).round(),span)
	if rim:
		c.draw_texture_rect(source,Rect2(box.position+Vector2(3,5),span),false,Color("6e3f2152"))
		for j in 8:
			var bias := (Vector2.from_angle(TAU*j/8.0)*2.0).round()
			c.draw_texture_rect(source,Rect2(box.position+bias,span),false,Color("fff4d855"))
	c.draw_texture_rect(source,box,false,tint)


static func _expand(c: CanvasItem, source: Texture2D, src: Rect2, center: Vector2, size: Vector2, tint: Color, rim := false) -> void:
	var scale := minf(size.x/src.size.x,size.y/src.size.y)
	var span := (src.size*scale).round()
	var box := Rect2((center-span*.5).round(),span)
	if rim:
		c.draw_texture_rect_region(source,Rect2(box.position+Vector2(3,6),span),src,Color("71402161"))
		for j in 8:
			var bias := (Vector2.from_angle(TAU*j/8.0)*2.5).round()
			c.draw_texture_rect_region(source,Rect2(box.position+bias,span),src,Color("fff4d897"))
	c.draw_texture_rect_region(source,box,src,tint)


static func specimen(c: CanvasItem, e: Dictionary, center: Vector2, size: Vector2, tint := Color.WHITE, large := false) -> void:
	var id: String = e.id
	match id[0]:
		"T":
			var index := int(id.substr(1))-1
			var substrate := Rect2(160*(index%4),128*(index/4%3),160,128)
			var stone := tint*Color(["b4cead","d4b9aa","acbed6"][index%3])
			_expand(c,ROCK,substrate,center+size*Vector2(.0,.13),size*Vector2(.98,.70),stone)
			if Game.s.book.seen.has(e.oreId):
				icon(c,e.oreId,center+Vector2(0,-size.y*.15),size*.64,tint)
		"R":
			var culture := maxi(0,CULTURES.find(e.culture))
			_expand(c,RELIEF,Rect2(0,culture*128,128,128),center-size*Vector2(.07,.02),size*.92,tint,large)
			if Game.s.book.seen.has(e.artifactId):
				icon(c,e.artifactId,center+size*Vector2(.28,.25),size*.48,tint)
		"Q":
			specimen(c,Data.row(e.target),center,size,tint,large)
		_:
			icon(c,id,center,size,tint,large)


static func pin(c: CanvasItem, mid: Vector2, tone := GREEN) -> void:
	var contour := PackedVector2Array()
	for i in 16:
		contour.append(mid+Vector2.from_angle(PI*(.8+1.4*i/15))*8)
	contour.append(mid+Vector2(0,14))
	c.draw_colored_polygon(contour,tone)
	c.draw_circle(mid,3.5,PAPER)


static func bookmark(b: Button, index: int, title: String, active: bool) -> void:
	var color := _color(index)
	if b.is_hovered(): color = color.lightened(.12)
	var w := b.size.x
	var h := b.size.y
	var points := PackedVector2Array([Vector2(8,0),Vector2(w,0),Vector2(w,h),Vector2(8,h),
		Vector2(2,h-6),Vector2(2,6)])
	b.draw_colored_polygon(Transform2D(0,Vector2(0,5))*points,Color("160c19a4"))
	b.draw_colored_polygon(points,color.darkened(.37))
	var front := PackedVector2Array([Vector2(9,2),Vector2(w,2),Vector2(w,h-5),Vector2(9,h-5),Vector2(4,h-10),Vector2(4,8)])
	b.draw_colored_polygon(front,color)
	b.draw_line(Vector2(11,3),Vector2(w,3),color.lightened(.35),2)
	for j in range(11,roundi(w),7):
		for y in [8,h-11]:
			b.draw_rect(Rect2(j,y,4,1),Color("ffeaaf8a"))
	var x := 48 if active else 38
	if active:
		b.draw_rect(Rect2(10,h*.5-2,6,5),AMBER)
	text(b,Vector2(x-29,h*.5+6),title,58,23 if active else 21,Color("fff4c4") if active else PAPER,UI.CENTER)


static func draw_portrait(c: CanvasItem, center: Vector2, radius: float, look: int) -> void:
	ChefLive2D.draw_portrait(c, center, radius, look, Color("a76d3a"), 1.8)
