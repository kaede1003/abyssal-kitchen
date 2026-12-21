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


class ConsolePlate extends Panel:
	var accent:=Color("74b8c8")
	var brass:=Color("e8b96d")
	var corner_trim:=true
	func _draw()->void:
		var r:=Rect2(Vector2.ZERO,size)
		if r.size.x<24 or r.size.y<24:return
		# Subtle inner top specular sheen & bottom depth glaze
		draw_rect(Rect2(14,2,r.size.x-28,2),Color("d4f6ff40"))
		draw_rect(Rect2(10,r.size.y-4,r.size.x-20,2),Color("02060f88"))
		# Recessed hairline frame
		draw_rect(r.grow(-5),Color(accent,0.16),false,1.0)
		if not corner_trim or r.size.x<90 or r.size.y<54:return
		# Machined brass corner L-brackets & micro-rivets
		var arm:=minf(18.0,minf(r.size.x,r.size.y)*0.22)
		var inset:=6.0
		var col:=Color(brass,0.82)
		# Top-left
		draw_line(Vector2(inset,inset+arm),Vector2(inset,inset),col,2.0,true)
		draw_line(Vector2(inset,inset),Vector2(inset+arm,inset),col,2.0,true)
		# Top-right
		draw_line(Vector2(r.size.x-inset-arm,inset),Vector2(r.size.x-inset,inset),col,2.0,true)
		draw_line(Vector2(r.size.x-inset,inset),Vector2(r.size.x-inset,inset+arm),col,2.0,true)
		# Bottom-left
		draw_line(Vector2(inset,r.size.y-inset-arm),Vector2(inset,r.size.y-inset),col,2.0,true)
		draw_line(Vector2(inset,r.size.y-inset),Vector2(inset+arm,r.size.y-inset),col,2.0,true)
		# Bottom-right
		draw_line(Vector2(r.size.x-inset-arm,r.size.y-inset),Vector2(r.size.x-inset,r.size.y-inset),col,2.0,true)
		draw_line(Vector2(r.size.x-inset,r.size.y-inset),Vector2(r.size.x-inset,r.size.y-inset-arm),col,2.0,true)
		for pt in [Vector2(inset+5,inset+5),Vector2(r.size.x-inset-5,inset+5),Vector2(inset+5,r.size.y-inset-5),Vector2(r.size.x-inset-5,r.size.y-inset-5)]:
			draw_circle(pt,1.7,Color(brass,0.68))


static func console_frame(c:CanvasItem,r:Rect2,alpha:float=0.95,accent:=Color("6eb2c2"),brass:=Color("e8b96d"))->void:
	var st:=UI.box(Color(Color("0a1728"),alpha),Color(accent,0.72),16,2)
	st.anti_aliasing=true
	st.corner_detail=8
	st.shadow_color=Color("02071288")
	st.shadow_offset=Vector2(0,6)
	st.shadow_size=10
	c.draw_style_box(st,r)
	c.draw_rect(Rect2(r.position.x+16,r.position.y+2,r.size.x-32,2),Color("d4f6ff45"))
	c.draw_rect(r.grow(-6),Color(accent,0.20),false,1.0)
	var arm:=22.0
	var ins:=8.0
	var col:=Color(brass,0.88)
	var x0:=r.position.x+ins
	var y0:=r.position.y+ins
	var x1:=r.end.x-ins
	var y1:=r.end.y-ins
	c.draw_line(Vector2(x0,y0+arm),Vector2(x0,y0),col,2.2,true)
	c.draw_line(Vector2(x0,y0),Vector2(x0+arm,y0),col,2.2,true)
	c.draw_line(Vector2(x1-arm,y0),Vector2(x1,y0),col,2.2,true)
	c.draw_line(Vector2(x1,y0),Vector2(x1,y0+arm),col,2.2,true)
	c.draw_line(Vector2(x0,y1-arm),Vector2(x0,y1),col,2.2,true)
	c.draw_line(Vector2(x0,y1),Vector2(x0+arm,y1),col,2.2,true)
	c.draw_line(Vector2(x1-arm,y1),Vector2(x1,y1),col,2.2,true)
	c.draw_line(Vector2(x1,y1),Vector2(x1,y1-arm),col,2.2,true)
	for pt in [Vector2(x0+6,y0+6),Vector2(x1-6,y0+6),Vector2(x0+6,y1-6),Vector2(x1-6,y1-6)]:
		c.draw_circle(pt,2.0,Color(brass,0.75))


static func pill(c:CanvasItem,r:Rect2,caption:String,tint:Color=Aqua,fs:int=16)->void:
	var st:=UI.box(Color(tint,0.16),Color(tint,0.72),8,1)
	st.anti_aliasing=true
	st.corner_detail=6
	c.draw_style_box(st,r)
	text(c,Vector2(r.position.x,r.position.y+r.size.y*0.5+fs*0.34),caption,fs,tint,r.size.x,UI.CENTER,false)


static func backplate(parent:Control,r:Rect2,alpha:float=.86,trim:bool=true)->Panel:
	var panel:=ConsolePlate.new()
	panel.corner_trim=trim
	var style:=UI.box(Color(Color("0a1729"),alpha),Color("7ab2c4a8"),15,2)
	style.anti_aliasing=true
	style.corner_detail=8
	style.shadow_color=Color("02081478")
	style.shadow_offset=Vector2(0,5)
	style.shadow_size=8
	panel.add_theme_stylebox_override("panel",style)
	UI.place(parent,panel,r)
	return panel
