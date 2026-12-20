extends RefCounted
## One wrist socket, portrait, belt and workbench icon per piece.
const SHEET=preload("res://game/art/robot/arsenal.png")
const TOOLS:={"scatter":0,"lance":1,"arc":2}
const MODULES:={"overdrive":0,"focus":1,"siphon":2,"ward":3}
const AREA:=[Rect2(3,7,59,25),Rect2(83,2,77,31),Rect2(165,3,59,34)]
const MUZZLE:={"scatter":Vector2(43,-6),"lance":Vector2(59,-7),"arc":Vector2(43,-6)}
const FLASH:={"scatter":Color("ffc580"),"lance":Color("bdff97"),"arc":Color("e8afff")}


static func icon(c:CanvasItem, center:Vector2, id:String, width:float) -> void:
	if id in TOOLS:
		var crop:Rect2=AREA[TOOLS[id]]
		var span:=crop.size*(width*1.11/crop.size.x)
		c.draw_set_transform(center.round(),-.58)
		c.draw_texture_rect_region(SHEET,Rect2(-span*.5,span),crop)
		c.draw_set_transform(Vector2.ZERO)
	elif id in MODULES:
		var span:=Vector2.ONE*roundf(width*1.13)
		var src:=Rect2(48*MODULES[id],44,48,48)
		c.draw_texture_rect_region(SHEET,Rect2((center-span*.5).round(),span),src)


static func hand(c:CanvasItem, id:String, phase:float) -> void:
	var src:=Rect2(80*TOOLS[id],0,80,44)
	c.draw_texture_rect_region(SHEET,Rect2(-18,-25,80,44),src)
	if phase<0.0:return
	match id:
		"scatter":
			# Two shot ports cool independently as the rotary gate indexes.
			for i in 2:
				var y:=-10+i*7
				var length:=roundi(11*maxf(0,1-phase*3-i*.2))
				if length>0:
					c.draw_rect(Rect2(41,y-1,length,3),Color("ffa768"))
					c.draw_rect(Rect2(41,y,length-1,1),Color("fffcbb"))
			var phi:=phase*PI*.66
			for i in 3:
				var v:=(Vector2.from_angle(phi+i*TAU/3)*5.4).round()
				c.draw_rect(Rect2(Vector2(9,-7)+v,Vector2(2,2)),Color("fff1a0"))
		"lance":
			var energy:=clampf(phase*1.1,0,1)
			c.draw_rect(Rect2(19,-7,roundi(36*energy),2),Color("e1ffab"))
			c.draw_rect(Rect2(19+roundi(35*energy),-8,2,5),Color("ffffff"))
		"arc":
			for s in [-1,1]:
				var pulse:=roundf(sin(phase*17+s)*2)
				var path:=PackedVector2Array([Vector2(39,-6+s*11),Vector2(32+pulse,-6+s*9),
					Vector2(36,-6+s*6),Vector2(29+pulse,-6+s*3),Vector2(33,-6)])
				c.draw_polyline(path,Color("b882ff"),2.7)
				c.draw_polyline(path,Color("ffefff"),1.1)


## Mechanical cues in the wrist socket, indexed by the actual recharge
## fraction. They still work when motion is reduced or gameplay is paused.
static func cycle(c:CanvasItem,id:String,progress:float)->void:
	var light:Color=FLASH[id]
	var ink:=Color("241832")
	match id:
		"scatter":
			# The brass drum catches the lock at the end of each sixth turn.
			for i in 6:
				var point:=(Vector2(10,-6)+Vector2.from_angle(i*TAU/6-PI*.5)*6).round()
				c.draw_rect(Rect2(point-Vector2.ONE*2,Vector2(4,4)),ink)
				if (i+.5)/6<=progress:c.draw_rect(Rect2(point-Vector2.ONE,Vector2(2,2)),light)
		"lance":
			# Three bright nail heads advance beneath the top rail.
			for i in 3:
				var x:=19+i*7
				c.draw_rect(Rect2(x,-12,6,5),ink)
				if (i+.5)/3<=progress:
					c.draw_rect(Rect2(x+1,-11,4,2),light)
					c.draw_rect(Rect2(x+1,-11,1,3),Color.WHITE)
		"arc":
			# Capacitor windings fill towards the forks.
			for i in 4:
				var x:=5+i*4
				c.draw_rect(Rect2(x,-11,3,10),ink)
				if (i+.5)/4<=progress:
					c.draw_rect(Rect2(x,-10,2,8),Color("cf83ff"))
					c.draw_rect(Rect2(x,-10,2,3),light)
