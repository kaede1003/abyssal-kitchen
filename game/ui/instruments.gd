extends RefCounted
## Enamel switches and markings, drawn at the final output resolution.
const UI=preload("res://game/ui/ui.gd")
const TYPE=preload("res://game/assets/fonts/ArkPixel12.ttf")
const Cast=preload("res://game/art/cast.gd")
const INK:=Color("2b1b0e")
const HONEY:=Color("e3a545")
const CREAM:=Color("fff6e2")
const ICE:=Color("16695e")

static func print_at(c:CanvasItem, p:Vector2, txt:String, font_size:int, tint:Color, w:float, align:int=HORIZONTAL_ALIGNMENT_LEFT, line:int=5) -> void:
	txt=L10n.t(txt)
	font_size=L10n.fit(TYPE,txt,w,font_size)
	if line>0 and tint.get_luminance()>=0.45:
		c.draw_string_outline(TYPE,p.round(),txt,align,w,font_size,line,Color("1d1208"))
	c.draw_string(TYPE,p.round(),txt,align,w,font_size,tint)

static func label(parent:Node, text:String, rect:Rect2, fs:int=24, col:Color=CREAM, align:int=HORIZONTAL_ALIGNMENT_LEFT, line:int=5) -> Label:
	var value:=UI.label(parent,text,rect,fs,col,align)
	value.add_theme_font_override("font",TYPE)
	if line>0 and col.get_luminance()>=0.45: UI.outline(value,line,Color("1d1208"))
	return value

static func badge(c:CanvasItem, rect:Rect2, tint: Color, bevel:float=8.) -> void:
	if not rect.has_area():return
	var edges:=_badge_edges(rect,bevel)
	if edges.is_empty():c.draw_rect(rect,tint)
	else:c.draw_colored_polygon(edges,tint)


static func _badge_edges(rect:Rect2,bevel:float)->PackedVector2Array:
	# A light pack can leave only six pixels of fill. Opposing steps
	# need a centre span or the polygon doubles back on itself.
	var v:=rect.size
	var p:=rect.position
	var k:=minf(bevel,floorf((minf(v.x,v.y)-1.)*.5))
	if k<2.:return PackedVector2Array()
	return PackedVector2Array([p+Vector2(k,0),p+Vector2(v.x-k,0),p+Vector2(v.x-k,k*.5),p+Vector2(v.x-k*.5,k*.5),p+Vector2(v.x-k*.5,k),p+Vector2(v.x,k),
		p+Vector2(v.x,v.y-k),p+Vector2(v.x-k*.5,v.y-k),p+Vector2(v.x-k*.5,v.y-k*.5),p+Vector2(v.x-k,v.y-k*.5),p+Vector2(v.x-k,v.y),
		p+Vector2(k,v.y),p+Vector2(k,v.y-k*.5),p+Vector2(k*.5,v.y-k*.5),p+Vector2(k*.5,v.y-k),p+Vector2(0,v.y-k),p+Vector2(0,k),p+Vector2(k*.5,k),p+Vector2(k*.5,k*.5),p+Vector2(k,k*.5)])

static func fuel(c:CanvasItem,p:Vector2,value:int,unit:float=1.0) -> void:
	var capacity:=maxi(1,int(Game.s.get("max_fuel",12)))
	var level:=clampf(float(value)/capacity,0.0,1.0)
	var fill:=Color("c44234") if level<0.2 else Color("d88b28")
	Cast.item(c,p+Vector2(15,15)*unit,"fuel",2.85*unit)
	var left:=p+Vector2(46,15)*unit
	var right:=left+Vector2.RIGHT*132*unit
	var round_end:=6.0*unit
	c.draw_line(left,right,Color("d2bd96"),12*unit,true)
	for endpoint in [left,right]:
		c.draw_circle(endpoint,round_end,Color("d2bd96"),true,-1.0,true)
	if level>0:
		var finish:=left.lerp(right,level)
		c.draw_line(left,finish,fill,12*unit,true)
		for endpoint in [left,finish]:
			c.draw_circle(endpoint,round_end,fill,true,-1.0,true)
		c.draw_line(left-Vector2(0,4)*unit,finish-Vector2(0,4)*unit,Color(1,1,1,.38),unit,true)
	var fs:=roundi(unit*27)
	var number:=str(value)
	var span:=UI.FONT.get_string_size(number,0,-1,fs).x
	var pos:=p+Vector2(202,25)*unit
	for i in 2:
		var txt:=number if i==0 else "/%d"%capacity
		var size:=fs if i==0 else roundi(unit*24)
		var col:=Color("2b1b0e") if i==0 else Color("61482f")
		c.draw_string(UI.FONT,pos.round(),txt,0,-1,size,col)
		pos.x+=span+unit*2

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
	var needs_outline:=tint.get_luminance()>=0.45
	for pass_id in (2 if needs_outline else 1):
		var col:=Color("1d1208") if (needs_outline and pass_id==0) else tint
		var grow_px:=2 if (needs_outline and pass_id==0) else 0
		for y in glyph.size():
			for x in glyph[y].length():
				if glyph[y][x]=="#":
					var a:=p+Vector2(x-5.5,y-5.5)*step
					c.draw_rect(Rect2(a.round(),Vector2.ONE*ceilf(step)).grow(grow_px),col)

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
	var ink_col:=Color("9a520d") if hot else Color("2b1b0e")
	if b.disabled: ink_col=Color("8c765a")
	var at:=Vector2(0,2 if b.button_pressed else (-2 if hot else 0))
	var center:=b.size*.5+at
	var main:=b.mode in ["main","confirm"]
	if main:
		var a:=Rect2(at,b.size-Vector2(0,5))
		badge(b,a.grow(2),Color("6e4210") if not b.disabled else Color("8f7a5e"),11)
		badge(b,a,Color("c98d30") if not b.disabled else Color("cbbca2"),10)
		a.size.y-=4.
		badge(b,a.grow(-1),Color("f0b958") if hot else (Color("e3a545") if not b.disabled else Color("dfd0b3")),9.)
		if not b.disabled:
			b.draw_rect(Rect2(at.x+12,at.y+1,b.size.x-24,2.5),Color("fff6d999"))
		var shift:=0
		if not b.symbol.is_empty():
			mark(b,b.symbol,Vector2(34,center.y-5),Color("241307"),1.09)
			shift=34
		print_at(b,Vector2(shift,center.y+5),b.legend,24,Color("241307") if not b.disabled else Color("7d684f"),b.size.x-shift-7,HORIZONTAL_ALIGNMENT_CENTER,0)
	elif b.mode=="tool":
		var r:=Rect2(at+Vector2(1,0),b.size-Vector2(2,5))
		var st:=UI.box(Color("efe0ba") if hot else Color("f8efd9"),Color("9a520d") if hot else Color("7d5830"),9,2 if hot else 1)
		b.draw_style_box(st,r)
		Cast.item(b,center-Vector2(0,3),b.symbol,b.icon_factor*3.55)
	else:
		var has_text:=not b.legend.is_empty()
		var x:=22.0 if has_text else center.x
		if not has_text and not b.symbol.is_empty():
			var bg:=Color("ebd39bf5") if hot else (Color("e2d4b8c8") if b.disabled else Color("f8efd9f0"))
			var rim:=Color("9a520d") if hot else (Color("9c856688") if b.disabled else Color("7d5830cc"))
			var pad:=Rect2(Vector2(3,3)+Vector2(0,1 if b.button_pressed else 0),b.size-Vector2(6,6))
			b.draw_style_box(UI.box(bg,rim,10,2 if hot else 1),pad)
		if not b.symbol.is_empty():
			mark(b,b.symbol,Vector2(x,center.y),ink_col,b.icon_factor)
		if has_text:
			var left:=0 if b.symbol.is_empty() else 46
			print_at(b,Vector2(left,center.y+9),b.legend,24,ink_col,b.size.x-left,HORIZONTAL_ALIGNMENT_LEFT,0)
	if b.flag:
		b.draw_rect(Rect2(b.size.x-13,1,11,11),Color("4a2a12"))
		b.draw_rect(Rect2(b.size.x-11,3,7,7),Color("c83a2b"))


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
