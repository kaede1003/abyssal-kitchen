extends RefCounted
## Light touch targets. Text, numbers and symbols are drawn at display
## resolution over soft scene falloff instead of separate tiled panels.
const UI = preload("res://game/ui/ui.gd")
const Ins=preload("res://game/ui/instruments.gd")
const Ink:=Color("09101e")
const White:=Color("fff8e9")
const Gold:=Color("ffd488")
const Aqua:=Color("8ae8df")
const Pink:=Color("ff8582")
const Fog:=Color("c0d4df")

static func label(at:Control,value:String,r:Rect2,fs:=24,col:=White,align:=HORIZONTAL_ALIGNMENT_LEFT)->Label:
	var l:=UI.label(at,value,r,fs,col,align)
	l.add_theme_color_override("font_shadow_color",Color("090d20ed"))
	l.add_theme_constant_override("shadow_offset_x",1)
	l.add_theme_constant_override("shadow_offset_y",2)
	l.add_theme_color_override("font_outline_color",Color("070b1a77"))
	l.add_theme_constant_override("outline_size",3)
	return l

static func tint(host:Control,r:Rect2,start:Color,flip:bool=false,horizontal:bool=false)->TextureRect:
	var grad:=Gradient.new()
	grad.offsets=PackedFloat32Array([0.0,0.29,0.64,1.0])
	grad.colors=PackedColorArray([start,Color(start,start.a*.79),Color(start,start.a*.29),Color(start,0)])
	var tex:=GradientTexture2D.new()
	tex.width=64
	tex.height=64
	tex.gradient=grad
	var axis:=Vector2.RIGHT if horizontal else Vector2.DOWN
	tex.fill_from=axis if flip else Vector2.ZERO
	tex.fill_to=Vector2.ZERO if flip else axis
	var node:=TextureRect.new()
	node.texture=tex
	node.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	UI.place(host,node,r)
	return node

class BreezeButton extends Button:
	var enabled:=false
	var draw_hot:Callable
	var mark:=false
	func _draw()->void:
		draw_hot.call(self)
		if mark:
			draw_circle(Vector2(size.x-11,9),6,Color("0a172a"))
			draw_circle(Vector2(size.x-11,9),4,Color("ff9786"))

static func text(c:CanvasItem,pos:Vector2,words:String,sz:int,col:Color,width:float,align:int=HORIZONTAL_ALIGNMENT_LEFT,outline:bool=true)->void:
	words=L10n.t(words)
	sz=L10n.fit(UI.FONT,words,width,sz)
	if outline:
		c.draw_string_outline(UI.FONT,pos.round()+Vector2(0,1),words,align,width,sz,4,Color("080d1fa8"))
	c.draw_string(UI.FONT,pos.round(),words,align,width,sz,col)

static func key(host:Control,r:Rect2,click:Callable,tip:String,draw_button:Callable)->BreezeButton:
	var b:=BreezeButton.new()
	b.draw_hot=draw_button
	b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.focus_mode=Control.FOCUS_NONE
	b.accessibility_name=tip.get_slice("\n",0)
	for id in ["normal","hover","focus","pressed","disabled"]:
		b.add_theme_stylebox_override(id,StyleBoxEmpty.new())
	if click.is_valid():b.pressed.connect(UI._click.bind(click))
	UI.place(host,b,r,Control.MOUSE_FILTER_STOP)
	if not tip.is_empty():UI.tip(b,tip)
	return b

static func tile(host:Control,r:Rect2,symbol:String,legend:String,click:Callable,tip:String,sz:=21)->BreezeButton:
	return key(host,r,click,tip,func(b):
		var hot:bool=b.is_hovered() and not b.disabled
		var cx:float=b.size.x*.5
		var delta:=1 if b.button_pressed else (-3 if hot else 0)
		var y:float=cy(b.size.y,legend)+delta
		UI.Cast.item(b,Vector2(cx,y+2),symbol,3.6 if hot else 3.34)
		if not legend.is_empty():
			text(b,Vector2(0,b.size.y-8),legend,sz,Gold if hot else White,b.size.x,UI.CENTER)
		if hot:
			b.draw_line(Vector2(cx-17,b.size.y-1),Vector2(cx+17,b.size.y-1),Gold,3,true)
	)

static func cy(height:float,legend:String)->float:
	return (height if legend.is_empty() else height-32)*.5

static func link(host:Control,r:Rect2,symbol:String,legend:String,click:Callable,tip:String,col:=White,sz:=22)->BreezeButton:
	return key(host,r,click,tip,func(b):
		var hot:bool=b.is_hovered() and not b.disabled
		var mid:=Vector2(19,b.size.y*.5+float(b.button_pressed))
		if not symbol.is_empty():UI.Cast.item(b,mid,symbol,2.7)
		var start:=0 if symbol.is_empty() else 44
		text(b,Vector2(start,mid.y+sz*.35),legend,sz,Gold if hot else col,b.size.x-start)
	)

static func main(host:Control,r:Rect2,symbol:String,word:String,click:Callable,tip:String)->BreezeButton:
	return key(host,r,click,tip,func(b):
		var pressed:bool=b.button_pressed
		var hot:bool=b.is_hovered() and not b.disabled
		var y:=5.0+float(pressed)*2.0
		var w:float=b.size.x
		# A single hand-shaped ribbon. There is no separate icon border.
		var points:=PackedVector2Array([Vector2(0,14+y),Vector2(19,y+3),Vector2(w-12,y),Vector2(w,y+8),Vector2(w-12,y+30),Vector2(w-3,y+55),Vector2(23,y+59),Vector2(1,y+51),Vector2(10,y+33)])
		var shadow:=Transform2D(0,Vector2(0,3.5))*points
		b.draw_colored_polygon(shadow,Color("5c2b22e8"))
		b.draw_colored_polygon(points,Color("ffe7a8") if hot else Color("ffcb72"))
		var rim:=PackedVector2Array([Vector2(20,y+4.5),Vector2(w-14,y+1.8)])
		b.draw_polyline(rim,Color("fff9decc"),2.2,true)
		var border:=points.duplicate()
		border.append(points[0])
		b.draw_polyline(border,Color("3d1f2668"),1.6,true)
		UI.Cast.item(b,Vector2(49,y+30),symbol,3.2)
		text(b,Vector2(81,y+40),word,26,Color("2e1d2b"),w-101,UI.CENTER,false)
	)


static func backplate(parent:Control,r:Rect2,alpha:float=.80)->Panel:
	var panel:=Panel.new()
	var style:=UI.box(Color(Color("091727"),alpha),Color("a0cddc9c"),18,2)
	style.anti_aliasing=true
	style.corner_detail=8
	style.shadow_color=Color("030a1868")
	style.shadow_offset=Vector2(0,4)
	style.shadow_size=6
	panel.add_theme_stylebox_override("panel",style)
	UI.place(parent,panel,r)
	return panel
