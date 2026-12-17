extends RefCounted
## Enamel switches and markings, drawn at the final output resolution.
const UI=preload("res://game/ui/ui.gd")
const TYPE=preload("res://game/assets/fonts/ArkPixel12.ttf")
const Cast=preload("res://game/art/cast.gd")
const INK:=Color("111528")
const HONEY:=Color("ffcf7e")
const CREAM:=Color("fff0cd")
const ICE:=Color("87f5ec")

static func print_at(c:CanvasItem, p:Vector2, txt:String, font_size:int, tint:Color, w:float, align:int=HORIZONTAL_ALIGNMENT_LEFT, line:int=5) -> void:
	if line>0:
		c.draw_string_outline(TYPE,p.round(),txt,align,w,font_size,line,Color("0a1020"))
	c.draw_string(TYPE,p.round(),txt,align,w,font_size,tint)

static func label(parent:Node, text:String, rect:Rect2, fs:int=24, col:Color=CREAM, align:int=HORIZONTAL_ALIGNMENT_LEFT, line:int=5) -> Label:
	var value:=UI.label(parent,text,rect,fs,col,align)
	value.add_theme_font_override("font",TYPE)
	if line>0: UI.outline(value,line,Color("0a1020"))
	return value

static func badge(c:CanvasItem, rect:Rect2, tint: Color, bevel:float=8.) -> void:
	var v:=rect.size
	var p:=rect.position
	var k:=bevel
	var edges:=PackedVector2Array([p+Vector2(k,0),p+Vector2(v.x-k,0),p+Vector2(v.x-k,k*.5),p+Vector2(v.x-k*.5,k*.5),p+Vector2(v.x-k*.5,k),p+Vector2(v.x,k),
		p+Vector2(v.x,v.y-k),p+Vector2(v.x-k*.5,v.y-k),p+Vector2(v.x-k*.5,v.y-k*.5),p+Vector2(v.x-k,v.y-k*.5),p+Vector2(v.x-k,v.y),
		p+Vector2(k,v.y),p+Vector2(k,v.y-k*.5),p+Vector2(k*.5,v.y-k*.5),p+Vector2(k*.5,v.y-k),p+Vector2(0,v.y-k),p+Vector2(0,k),p+Vector2(k*.5,k),p+Vector2(k*.5,k*.5),p+Vector2(k,k*.5)])
	c.draw_colored_polygon(edges,tint)

static func fuel(c:CanvasItem,p:Vector2,value:int,unit:float=1.0) -> void:
	Cast.item(c,p+Vector2(15,15)*unit,"fuel",2.7*unit)
	for i in 12:
		var x:=p.x+(43+i*11)*unit
		var y:=p.y+6*unit
		var ink:=HONEY if i<value else Color("455773")
		c.draw_rect(Rect2(x-2*unit,y-2*unit,12*unit,23*unit),Color("091121"))
		c.draw_rect(Rect2(x,y,8*unit,18*unit),ink)
		if i<value:
			c.draw_rect(Rect2(x,y,8*unit,4*unit),Color("fff1bd"))
			c.draw_rect(Rect2(x,y+14*unit,8*unit,4*unit),Color("e28b44"))
	print_at(c,p+Vector2(186,24)*unit,"%d/12"%value,24,HONEY,82)

static func mark(c:CanvasItem, id:String, p:Vector2, tint:Color, zoom:float=1.) -> void:
	var patterns:={
		"book":["..#######..",".#########.",".##.....##.",".##.###.##.","....###.##.",".....####..","....###....","....###....","...........","....###....","....###...."],
		"pause":["...........",".###...###.",".###...###.",".###...###.",".###...###.",".###...###.",".###...###.",".###...###.",".###...###.",".###...###.","..........."],
		"focus":["...#####...","..##...##..",".##.....##.","##.......##","#...###...#","#...###...#","#...###...#","##.......##",".##.....##.","..##...##..","...#####..."],
		"back":["....##.....","...##......","..##.......",".##........","#########..","##########.",".##.....###","..##.....##","...##....##","....##..##.",".......##.."],
		"plus":["...........","....###....","....###....","....###....",".#########.",".#########.",".#########.","....###....","....###....","....###....","..........."],
		"minus":["...........","...........","...........","...........",".#########.",".#########.",".#########.","...........","...........","...........","..........."],
		"land":["....###....","....###....","....###....",".#..###..#.",".#########.","..#######..","...#####...","....###....",".....#.....","...........","###########"],
		"right":["..##.......","...##......","....##.....",".....##....","......##...",".......##..","......##...",".....##....","....##.....","...##......","..##......."],
		"left":[".......##..","......##...",".....##....","....##.....","...##......","..##.......","...##......","....##.....",".....##....","......##...",".......##.."],
		"close":["...........",".##.....##.",".###...###.","..###.###..","...#####...","....###....","...#####...","..###.###..",".###...###.",".##.....##.","..........."],
		"star":[".....#.....",".#...#...#.","..#.###.#..","...#####...","..###.###..","####...####","..###.###..","...#####...","..#.###.#..",".#...#...#.",".....#....."]
	}
	if not id in patterns:
		Cast.item(c,p,id,3.0*zoom)
		return
	var step:=2.0*zoom
	var glyph:Array=patterns[id]
	for pass_id in 2:
		for y in glyph.size():
			for x in glyph[y].length():
				if glyph[y][x]=="#":
					var a:=p+Vector2(x-5.5,y-5.5)*step
					c.draw_rect(Rect2(a.round(),Vector2.ONE*ceilf(step)).grow(2 if pass_id==0 else 0),INK if pass_id==0 else tint)

class Switch extends Button:
	var symbol:String
	var legend:String
	var mode:String
	var icon_factor:=1.0
	var flag:=false
	var render: Callable
	func _draw() -> void:
		render.call(self)

static func _paint(b:Switch) -> void:
	var hot:=b.is_hovered() and not b.disabled
	var tint:=HONEY if hot else CREAM
	if b.disabled: tint=Color("7e8796")
	var at:=Vector2(0,2 if b.button_pressed else (-2 if hot else 0))
	var center:=b.size*.5+at
	var main:=b.mode in ["main","confirm"]
	if main:
		var a:=Rect2(at,b.size-Vector2(0,5))
		badge(b,a.grow(3),INK,12)
		badge(b,a,Color("ac5037") if not b.disabled else Color("354660"),11)
		a.size.y-=5.
		badge(b,a.grow(-1),Color("ffcb71") if not hot else Color("ffe49b"),10.)
		b.draw_rect(Rect2(at.x+12,at.y+1,b.size.x-24,3),Color("fff3bc"))
		var shift:=0
		if not b.symbol.is_empty():
			mark(b,b.symbol,Vector2(34,center.y-5),tint,1.09)
			shift=34
		print_at(b,Vector2(shift,center.y+5),b.legend,24,Color("281a25"),b.size.x-shift-7,HORIZONTAL_ALIGNMENT_CENTER,0)
	elif b.mode=="tool":
		var r:=Rect2(at+Vector2(1,0),b.size-Vector2(2,5))
		badge(b,r,Color("111625"),9)
		badge(b,r.grow(-3),HONEY if hot else Color("8e7165"),7)
		badge(b,r.grow(-5),Color("42546b") if hot else Color("253041"),6)
		b.draw_rect(Rect2(r.position+Vector2(10,6),Vector2(r.size.x-20,2)),Color("657584"))
		Cast.item(b,center-Vector2(0,4),b.symbol,b.icon_factor*3.55)
	else:
		var has_text:=not b.legend.is_empty()
		var x:=22.0 if has_text else center.x
		if hot and not has_text:
			b.draw_circle(center,20,Color("162334db"))
		if not b.symbol.is_empty():
			mark(b,b.symbol,Vector2(x,center.y),tint,b.icon_factor)
		if has_text:
			var left:=0 if b.symbol.is_empty() else 46
			print_at(b,Vector2(left,center.y+9),b.legend,24,tint,b.size.x-left,HORIZONTAL_ALIGNMENT_LEFT,5)
	if b.flag:
		b.draw_rect(Rect2(b.size.x-13,1,11,11),Color("130f20"))
		b.draw_rect(Rect2(b.size.x-11,3,7,7),Color("ff784c"))


static func key(parent:Control,symbol:String,rect:Rect2,call:Callable,hint:String="",legend:String="",mode:String="plain",factor:float=1.0) -> Button:
	var node:=Switch.new()
	node.render=_paint
	node.symbol=symbol
	node.legend=legend
	node.mode=mode
	node.icon_factor=factor
	node.name="Key_"+(symbol if not symbol.is_empty() else "Text")
	node.accessibility_name=legend if not legend.is_empty() else hint
	node.focus_mode=Control.FOCUS_NONE
	node.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus"]:
		node.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	if call.is_valid(): node.pressed.connect(UI._click.bind(call))
	UI.place(parent,node,rect,Control.MOUSE_FILTER_STOP)
	if not hint.is_empty(): UI.tip(node,hint)
	return node
