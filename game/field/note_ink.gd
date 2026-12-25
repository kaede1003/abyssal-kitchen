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
const MonsterLive2D = preload("res://game/art/monster_live2d.gd")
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
const TIER_COLORS := {
	"small": Color("2a7a6a"),
	"medium": Color("1e6378"),
	"large": Color("b05a28"),
	"midboss": Color("863d7a"),
	"boss": Color("a62b26"),
}
const CHEF_REF_PX := 52.0
const CHEF_WORLD_PX := 35.0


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


static func draw_live_monster(c: CanvasItem, symbol: String, foot_pos: Vector2, height: float,
		tint := Color.WHITE, t := 0.0, silhouette := false) -> bool:
	var rig := Art.live_rig_kind(symbol)
	if rig.is_empty():
		return false
	var draw_tint := Color.WHITE if silhouette else (tint * Art.rig_tint(symbol))
	var seed := float(int(symbol.substr(1))) * 0.37 if symbol.length() >= 2 else 0.0
	MonsterLive2D.draw_monster(c, rig, foot_pos, height, 1, "idle", t, seed, 0.0, 0.0, draw_tint, false)
	return true


static func icon(c: CanvasItem, symbol: String, center: Vector2, size: Vector2,
		tint := Color.WHITE, rim := false, t := 0.0, silhouette := false) -> void:
	var rig := Art.live_rig_kind(symbol)
	if not rig.is_empty():
		var row := Data.row(symbol)
		var prof := Art.size_profile(row if not row.is_empty() else {"id": symbol})
		var w_ratio := float(prof.get("width_ratio", 1.15))
		var fit_h := minf(size.y * 0.94, size.x * 0.92 / maxf(0.65, w_ratio))
		var foot_bias := 0.52 if rig in ["bat", "jelly", "chronomoth"] else 0.47
		var foot := Vector2(center.x, center.y + fit_h * foot_bias)
		if rim and not silhouette:
			_shadow_oval(c, Vector2(center.x, foot.y - 2.0), fit_h * 0.34, 5.0, Color("6e3f2144"))
		draw_live_monster(c, symbol, foot, fit_h, tint, t, silhouette)
		return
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


static func _shadow_oval(c: CanvasItem, center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	c.draw_colored_polygon(pts, col)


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


static func specimen(c: CanvasItem, e: Dictionary, center: Vector2, size: Vector2,
		tint := Color.WHITE, large := false, t := 0.0, silhouette := false) -> void:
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
			specimen(c,Data.row(e.target),center,size,tint,large,t,silhouette)
		_:
			icon(c,id,center,size,tint,large,t,silhouette)


static func scale_stage(c: CanvasItem, e: Dictionary, baseline_y: float, ruler_x: float,
		chef_x: float, specimen_x: float, stage_right: float) -> void:
	var prof := Art.size_profile(e)
	var tier := str(prof.get("tier", "small"))
	var label_txt := str(prof.get("label", "小型"))
	var world_h := float(prof.get("world_h", 28.0))
	var ratio := world_h / CHEF_WORLD_PX
	var tier_col: Color = TIER_COLORS.get(tier, GREEN)
	var top_y := baseline_y - 196.0
	# Subtle parchment surveyor vertical ruler on the left
	line(c, Vector2(ruler_x, baseline_y), Vector2(ruler_x, top_y), Color(FADED, 0.56), 1.4)
	for step in range(0, 4):
		var gy := baseline_y - float(step) * CHEF_REF_PX
		if gy < top_y - 4.0:
			continue
		var tick_len := 7.0 if step > 0 else 5.0
		c.draw_line(Vector2(ruler_x - 2.0, gy), Vector2(ruler_x + tick_len, gy), Color(FADED, 0.70), 1.3, true)
		if step > 0:
			# Faint dashed parchment surveyor horizontal height reference line
			c.draw_dashed_line(Vector2(ruler_x + 10.0, gy), Vector2(stage_right, gy), Color(FADED, 0.22), 1.0, 5.0)
			text(c, Vector2(ruler_x - 16.0, gy + 4.0), "%d×" % step, 22.0, 12, Color(FADED, 0.80), HORIZONTAL_ALIGNMENT_RIGHT)
	# Minor half-step ticks along the surveyor ruler
	for half in range(1, 7, 2):
		var my := baseline_y - float(half) * CHEF_REF_PX * 0.5
		if my >= top_y:
			c.draw_line(Vector2(ruler_x, my), Vector2(ruler_x + 4.0, my), Color(FADED, 0.42), 1.0, true)
	# Shared parchment baseline ground line + subtle earth hatch marks
	line(c, Vector2(ruler_x - 3.0, baseline_y), Vector2(stage_right, baseline_y), Color(BODY, 0.72), 1.8)
	for hx in range(int(ruler_x) + 8, int(stage_right) - 4, 16):
		c.draw_line(Vector2(hx, baseline_y + 1.0), Vector2(hx - 4.0, baseline_y + 5.0), Color(FADED, 0.30), 1.0, true)
	# Grounded contact shadows for both the 52px Chef reference and the specimen
	_shadow_oval(c, Vector2(chef_x, baseline_y + 1.0), 14.0, 3.2, Color("6e3f2136"))
	var spec_rx := clampf(float(prof.get("height", 70.0)) * 0.34, 20.0, 66.0)
	_shadow_oval(c, Vector2(specimen_x, baseline_y + 1.0), spec_rx, 5.5, Color("6e3f2134"))
	# Tiny caption under the Chef scale silhouette
	text(c, Vector2(chef_x - 24.0, baseline_y + 16.0), "厨师 1×", 48.0, 12, Color(FADED, 0.88), UI.CENTER)
	# Concise size-tier parchment badge at top-left of the specimen stage
	var badge_text := "%s  ·  %.1f×" % [label_txt, ratio]
	var badge_w := maxf(104.0, float(badge_text.length()) * 11.5 + 18.0)
	var badge_rect := Rect2(ruler_x + 8.0, top_y - 12.0, minf(badge_w, 162.0), 23.0)
	brush(c, badge_rect, Color(tier_col.r, tier_col.g, tier_col.b, 0.22))
	line(c, Vector2(badge_rect.position.x + 4.0, badge_rect.end.y - 1.0), Vector2(badge_rect.end.x - 4.0, badge_rect.end.y - 1.0), Color(tier_col, 0.62), 1.3)
	text(c, Vector2(badge_rect.position.x + 6.0, badge_rect.position.y + 17.0), badge_text, badge_rect.size.x - 12.0, 15, tier_col.darkened(0.15), UI.CENTER)


static func draw_chef_scale_ref(c: CanvasItem, foot_pos: Vector2, look: int) -> void:
	ChefLive2D.draw(c, foot_pos, 0.0, 1, "idle", "", CHEF_REF_PX / CHEF_WORLD_PX, 0.0, look)


static func specimen_scaled(c: CanvasItem, e: Dictionary, baseline_y: float, specimen_x: float,
		max_w: float, tint := Color.WHITE, t := 0.0, silhouette := false) -> void:
	var id := str(e.get("id", ""))
	var prof := Art.size_profile(e)
	var target_h := float(prof.get("height", 74.0))
	var hover := float(prof.get("hover", 0.0))
	var foot_off := float(prof.get("foot_off", 0.0))
	var w_ratio := float(prof.get("width_ratio", 1.15))
	var foot := Vector2(specimen_x, baseline_y - hover + foot_off)
	var rig := Art.live_rig_kind(id)
	if not rig.is_empty():
		var draw_h := minf(target_h, max_w / maxf(0.65, w_ratio))
		draw_live_monster(c, id, foot, draw_h, tint, t, silhouette)
		return
	if id.length() == 4 and id[0] == "B":
		var boss_tex := Art.portrait(id)
		if boss_tex == null:
			return
		var src_sz := boss_tex.get_size()
		if src_sz.x <= 0.0 or src_sz.y <= 0.0:
			return
		var sc := minf(target_h / src_sz.y, max_w / src_sz.x)
		var span := (src_sz * sc).round()
		var box := Rect2(Vector2(foot.x - span.x * 0.5, foot.y - span.y).round(), span)
		if not silhouette:
			c.draw_texture_rect(boss_tex, Rect2(box.position + Vector2(3, 5), span), false, Color("6e3f2152"))
		c.draw_texture_rect(boss_tex, box, false, tint)
		return
	var raw := Art.texture(id)
	if raw == null:
		return
	if raw is AtlasTexture:
		var tile := raw as AtlasTexture
		var region := tile.region
		if id[0] == "C":
			region = Shapes.AREAS[int(id.substr(1)) - 1]
		var sc := minf(target_h / maxf(1.0, region.size.y), max_w / maxf(1.0, region.size.x))
		var span := (region.size * sc).round()
		var box := Rect2(Vector2(foot.x - span.x * 0.5, foot.y - span.y).round(), span)
		if not silhouette:
			c.draw_texture_rect_region(tile.atlas, Rect2(box.position + Vector2(3, 5), span), region, Color("71402155"))
		c.draw_texture_rect_region(tile.atlas, box, region, tint)
	else:
		var src_sz := raw.get_size()
		var sc := minf(target_h / maxf(1.0, src_sz.y), max_w / maxf(1.0, src_sz.x))
		var span := (src_sz * sc).round()
		var box := Rect2(Vector2(foot.x - span.x * 0.5, foot.y - span.y).round(), span)
		c.draw_texture_rect(raw, box, false, tint)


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
