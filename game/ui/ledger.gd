extends RefCounted
## Shared type, light falloff, links and selectors for the ship workbench.
## Controls sit to the sides of the ship. The scene itself stays live.
const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Cast = preload("res://game/art/cast.gd")
const Dial = preload("res://game/ui/instruments.gd")
const BLUE := Color("90b8d1")
const SHADOW := Color("071024")
const DARK := Color("091224")
const SOFT := Color("cce3ff2d")


static func number(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value,roundf(value)) else String.num(value,2)


static func label(host: Control, value: String, x: float, y: float, w: float,
		h: float, fs: int, tone := Ink.White, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return Ink.label(host,value,Rect2(x,y,w,h),fs,tone,align)


static func para(host: Control, value: String, rect: Rect2, fs := 21, tone := Ink.Fog) -> Label:
	var node := Ink.label(host,value,rect,fs,tone)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_constant_override("line_spacing",2)
	return node


static func rule(host: Control, x: float, y: float, width: float, tint := SOFT) -> void:
	UI.swatch(host,Rect2(x,y,width,1),tint)


static func _edge(host: Control, width: float, right: bool) -> void:
	if width<=0: return
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0,.26,.43,.54,.66,.77,.88,1])
	ramp.colors = PackedColorArray([
		Color(SHADOW,.985),Color(DARK,.967),Color(DARK,.925),Color(DARK,.835),
		Color(DARK,.56),Color(DARK,.205),Color(DARK,.052),Color(DARK,0)])
	var gradient := GradientTexture2D.new()
	gradient.width = 192
	gradient.height = 2
	gradient.gradient = ramp
	gradient.fill_to = Vector2.RIGHT
	var layer := TextureRect.new()
	layer.texture = gradient
	layer.flip_h = right
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UI.place(host,layer,Rect2(1440-width if right else 0,0,width,810))


static func shade(host: Control, left: float, right: float, cover := .15) -> void:
	UI.swatch(host,UI.RECT,Color(SHADOW,cover))
	_edge(host,left,false)
	_edge(host,right,true)
	Ink.tint(host,Rect2(0,0,1440,240),Color("080d20f2"))
	Ink.tint(host,Rect2(0,569,1440,241),Color("070c20e0"),true)


static func appear(node: Control, offset: Vector2, duration := .18) -> void:
	if not Game.settings.motion:
		return
	var tween := node.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(node,"position",node.position,duration).from(node.position+offset)
	tween.tween_property(node,"modulate:a",1.0,duration).from(.21)


static func enable(button: Button, on: bool) -> Button:
	button.disabled = not on
	if not on:
		button.modulate = Color("abc0d9a0")
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	return button


static func action(host: Control, key: String, rect: Rect2, icon: String, caption: String,
		call: Callable, hint: String, active := true) -> Button:
	var button: Button
	if active:
		button = Ink.main(host,rect,icon,caption,call,hint)
	else:
		button = Ink.key(host,rect,Callable(),hint,func(b):
			var st := UI.box(Color("0d1928c0"),Color("45617866"),11,1)
			st.anti_aliasing = true
			st.corner_detail = 6
			b.draw_style_box(st,Rect2(2,5,b.size.x-4,b.size.y-10))
			var grip := Vector2(28,b.size.y*0.5)
			b.draw_arc(grip-Vector2(0,4),5.5,PI,TAU,13,BLUE,2.6,true)
			b.draw_rect(Rect2(grip-Vector2(7.5,2.5),Vector2(15,13)),BLUE)
			b.draw_circle(grip+Vector2(0,3.5),2,SHADOW)
			Ink.text(b,Vector2(48,b.size.y*0.5+8),caption,21,Ink.Fog,b.size.x-62,UI.CENTER,false)
		)
		button.disabled = true
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	button.name = key
	return button


static func link(host: Control, key: String, rect: Rect2, icon: String, caption: String,
		call: Callable, hint: String, tint := Ink.Aqua, fs := 22, active := true) -> Button:
	var button := Ink.key(host,rect,call,hint,func(b):
		var hot: bool = b.is_hovered() and not b.disabled
		var dy := 1.0 if b.button_pressed else 0.0
		var card := Rect2(0,4,b.size.x,b.size.y-8)
		var bg := Color("1a334cc8") if hot else Color("0d1e3298")
		var rim := Color(tint,0.82) if hot else Color("5c869866")
		var st := UI.box(bg,rim,10,2 if hot else 1)
		st.anti_aliasing = true
		st.corner_detail = 6
		b.draw_style_box(st,card)
		var mid := Vector2(24,b.size.y*.5+dy)
		if not icon.is_empty():
			Cast.item(b,mid,icon,2.75 if hot else 2.55)
		var start := 12 if icon.is_empty() else 48
		Ink.text(b,Vector2(start,mid.y+fs*.35),caption,fs,Ink.Gold if hot else tint,b.size.x-start-10)
	)
	button.name = key
	return enable(button,active)


static func _diamond(c: CanvasItem, p: Vector2, r: float, tone: Color) -> void:
	var chain := PackedVector2Array([p-Vector2(r,0),p-Vector2(0,r),p+Vector2(r,0),p+Vector2(0,r)])
	c.draw_colored_polygon(chain,tone)


static var _halo: GradientTexture2D


static func _glow(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	if not _halo:
		_halo = GradientTexture2D.new()
		_halo.width = 128
		_halo.height = 128
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(.5,.5)
		_halo.fill_to = Vector2(1,.5)
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
		_halo.gradient = gradient
	c.draw_texture_rect(_halo,Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2),false,col)


static func tab(host: Control, rect: Rect2, icon: String, title: String, click: Callable,
		tip: String, chosen: bool, fs := 23) -> Button:
	var button := Ink.key(host,rect,click,tip,func(b):
		var hot: bool = b.is_hovered()
		var dy := 1 if b.button_pressed else (-1 if hot else 0)
		var card := Rect2(2,4,b.size.x-4,b.size.y-8)
		var bg := Color("1d3650f0") if chosen else (Color("152a42d8") if hot else Color("0b1a2dc0"))
		var rim := Ink.Gold if chosen else (Color("8bc7d6b0") if hot else Color("4a6e827a"))
		var st := UI.box(bg,rim,11,2 if chosen else 1)
		st.anti_aliasing = true
		st.corner_detail = 6
		b.draw_style_box(st,card)
		if chosen:
			b.draw_rect(Rect2(14,5,b.size.x-28,2),Color("ffe5a399"))
		var mid: float = b.size.y*.5+dy
		var tone := Ink.Gold if chosen or hot else Ink.Fog
		Cast.item(b,Vector2(27,mid),icon,3.15 if chosen else 2.8)
		Ink.text(b,Vector2(52,mid+.36*fs),title,fs,tone,b.size.x-58)
		if chosen:
			b.draw_line(Vector2(14,b.size.y-6),Vector2(b.size.x-14,b.size.y-6),Ink.Gold,3,true)
			_diamond(b,Vector2(10,b.size.y-6),3.5,Ink.Gold)
	)
	button.accessibility_name = title
	return button


static func row(host: Control, rect: Rect2, id: String, title: String, value: String,
		chosen: bool, affordable: bool, equipped: bool, pick: Callable, tip: String) -> Button:
	var button := Ink.key(host,rect,pick,tip,func(b):
		var hot: bool = b.is_hovered()
		var dy := 1 if b.button_pressed else (-1 if hot else 0)
		var card := Rect2(4,3,b.size.x-8,b.size.y-6)
		var bg := Color("1b344ee8") if chosen else (Color("14283fd4") if hot else Color("0d1c2ea8"))
		var rim := Ink.Gold if chosen else (Color("7ec2d499") if hot else Color("3f607368"))
		var st := UI.box(bg,rim,10,2 if chosen else 1)
		st.anti_aliasing = true
		st.corner_detail = 6
		b.draw_style_box(st,card)
		if chosen:
			b.draw_rect(Rect2(5,10,4,b.size.y-20),Ink.Gold)
		var mid: float = floorf(b.size.y*.5)+dy
		var tone := Ink.Gold if chosen else (Ink.White if hot else Ink.Fog)
		if hot or chosen:
			_glow(b,Vector2(42,mid),34,Color("46e3e83d") if not chosen else Color("ffb85455"))
		Cast.item(b,Vector2(42,mid),id,3.75 if chosen or hot else 3.25)
		Ink.text(b,Vector2(84,mid+8),title,22,tone,149)
		if equipped:
			Ink.pill(b,Rect2(178,mid-12,52,24),"主武",Ink.Aqua,14)
		Ink.text(b,Vector2(226,mid+7),value,19,tone if chosen else BLUE,114,UI.RIGHT)
		if affordable:
			b.draw_circle(Vector2(357,mid),4.5,Ink.Aqua)
	)
	button.name = "Entry_"+id
	return button


static func token(host: Control, box: Rect2, id: String, caption: String, count: int,
		chosen: bool, owned: bool, click: Callable, tip: String) -> Button:
	var button := Ink.key(host,box,click,tip,func(b):
		var hot: bool = b.is_hovered()
		var dy := 1 if b.button_pressed else (-2 if hot else 0)
		var card := Rect2(4,4,b.size.x-8,b.size.y-8)
		var bg := Color("1c354ee8") if chosen else (Color("142940d4") if hot else Color("0d1c2eb8"))
		var rim := Ink.Gold if chosen else (Color("7bc0d299") if hot else Color("3b5c7066"))
		var st := UI.box(bg,rim,11,2 if chosen else 1)
		st.anti_aliasing = true
		st.corner_detail = 6
		b.draw_style_box(st,card)
		var c := Vector2(b.size.x*.5,b.size.y*.40+dy)
		var gear := count>=0
		var p := c-Vector2(18 if gear else 0,0)
		if chosen or hot:
			_glow(b,c,44,Color("f5ab5a44") if chosen else Color("88e5ed38"))
		if owned or hot or chosen:
			Cast.item(b,p,id,4.6 if hot or chosen else 4.1)
		else:
			Cast.item(b,p,id,3.8,Color("90a9c7a8"))
		if gear:
			Ink.text(b,Vector2(c.x+16,c.y+10),str(count),19,Ink.White if owned else BLUE,b.size.x*.5-22)
		var tint := Ink.Gold if chosen or hot else (Ink.White if owned else BLUE)
		Ink.text(b,Vector2(6,b.size.y-16+dy),caption,18 if gear else 17,tint,b.size.x-12,UI.CENTER)
		if chosen:
			b.draw_line(Vector2(c.x-22,b.size.y-7),Vector2(c.x+22,b.size.y-7),Ink.Gold,2.5,true)
	)
	button.name = "Entry_"+id
	return button


## Orbital markings are decorative. The exact units and rank live alongside
## the illustration rather than inside it, leaving room for larger numbers.
class Display extends Control:
	var symbol := ""
	var time := 0.0

	func _process(delta: float) -> void:
		if Game.settings.motion:
			time += delta
			queue_redraw()

	func _draw() -> void:
		var c := size*.5
		var bob := roundf(sin(time*2.56)*2)
		for i in range(20,0,-1):
			draw_circle(c,3.5*i,Color("4ae5e904"))
		for i in 3:
			var angle := time*.16+i*TAU/3
			draw_arc(c,53,angle,angle+1.39,23,Color("70dcde72"),1.7,true)
			var dot := c+Vector2.from_angle(angle)*53
			draw_circle(dot,2,Ink.Aqua)
		Cast.item(self,c+Vector2(0,bob),symbol,6.26)


static func display(host: Control, center: Vector2, symbol: String) -> void:
	var model := Display.new()
	model.symbol = symbol
	UI.place(host,model,Rect2(center-Vector2(60,60),Vector2(120,120)))
