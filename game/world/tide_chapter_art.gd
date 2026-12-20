extends RefCounted
## The orchard and the kiln use the cave's half-resolution world canvas.
## Embedded clues stay under rock, and only the active target is lit.
const Ink=preload("res://game/world/depth_event_art.gd")
const GOLD:=Color("ffbd59")
const PEARL:=Color("fff5da")
const JADE:=Color("6cf3b2")
const SKY:=Color("7be6fa")
const PINK:=Color("fc8883")
const EDGE:=Color("142139")
const IRON:=Color("496982")
const BRASS:=Color("b76b44")


static func _plate(c:CanvasItem,p:Vector2,w:float,h:float,shade:Color)->void:
	Ink._dot(c,p,Vector2(w+2,h+2),EDGE)
	Ink._dot(c,p,Vector2(w,h),shade)
	Ink._dot(c,p+Vector2(0,(1-h)*.5),Vector2(w-1,1),shade.lightened(.43))


static func _visible(rig,d,c:CanvasItem,point:Vector2,cam:Vector2,color:Color)->bool:
	var p:Vector2=(point-cam).round()
	if not Ink.WINDOW.has_point(p):return false
	if rig.seen(d,point):return true
	var cell:Vector2i=d.tile_at(point)
	if d.surveyed(cell) and d.cave.solid(cell.x,cell.y):
		for offset in [Vector2(-3,1),Vector2(-1,0),Vector2(0,2),Vector2(2,-2),Vector2(3,-3)]:
			Ink._dot(c,p+offset,Vector2(1.8,1.3),color.darkened(.2))
	return false


static func _vine(c:CanvasItem,p:Vector2,t:float,s:int)->void:
	var a:=p
	for i in 6:
		var b:=a+Vector2(s*(1.+.6*cos(t*2.-i*.85)),2.25)
		c.draw_line(a,b,EDGE,2.1)
		c.draw_line(a.round(),b.round(),Color("4c956c"),1.)
		if i in [2,4]:
			var axis:=Vector2(1 if i==2 else -1,-.6)
			Ink._dot(c,b+axis*2.5,Vector2(5,2),Color("388d65"))
			Ink._dot(c,b+axis*4.,Vector2(3,1),Color("a7de7d"))
		a=b
	Ink._dot(c,a,Vector2(1.3,1.8),GOLD)


static func _nest(c:CanvasItem,p:Vector2,t:float,finished:bool)->void:
	Ink._halo(c,p,GOLD,26.+2.*sin(t*3.))
	# Wax combs hang below two flexible leaf sails. The wings, rope and
	# drips each follow a different phase instead of pivoting the hive.
	for s:int in [-1,1]:
		_vine(c,p+Vector2(7*s,-5),t,s)
		for j in 9:
			var x:float=2+s*(j*1.55+1.)
			var q:=p+Vector2(x-2,-9.-sin(j*.32)*3.-j*(.27+.28*sin(t*4.)))
			var w:float=[2,3,5,6,6,5,4,3,1][j]
			Ink._dot(c,q,Vector2(2.6,w+2),EDGE)
			Ink._dot(c,q,Vector2(2,w),Color("479774"))
			Ink._dot(c,q-Vector2(0,w*.5),Vector2(1.8,1),Color("caea82"))
			if j in [3,7]:
				c.draw_line(q,p+Vector2(s*8,-1),BRASS,1.)
	for j in 6:
		var r:float=[9.,14.,18.,19.,15.,8.][j]
		var d:=p+Vector2(0,-7+j*3)
		Ink._dot(c,d,Vector2(r+2,4.),EDGE)
		Ink._dot(c,d,Vector2(r,3.),Color("b06436"))
		Ink._dot(c,d-Vector2(.6,.5),Vector2(r-1,2.),Color("ffbf42").darkened(.055*j))
		Ink._dot(c,d+Vector2(-r*.25,-.7),Vector2(r*.22,.95),PEARL)
	for i in [2,5,8]:
		Ink._dot(c,p+Vector2(i-4,9+sin(t+i)),Vector2(1.3,2.2),GOLD)
	c.draw_circle(p+Vector2(1,3),3.9,BRASS)
	c.draw_circle(p+Vector2(1,3),3.1,EDGE)
	Ink._dot(c,p+Vector2(1,6),Vector2(8,1),GOLD)
	if finished:Ink._icon(c,"D069",p+Vector2(0,-9),13.)
	else:
		for i in 2:
			var a:float=t*2.5+i*PI
			var q:=p+Vector2(cos(a)*14.,-8.+sin(a*2.)*3)
			Ink._dot(c,q+Vector2(0,-2),Vector2(3,2),SKY if int(a*8)%2 else PEARL)
			Ink._dot(c,q,Vector2(5,2.6),GOLD)
			Ink._dot(c,q,Vector2(1.4,2.6),EDGE)


static func _garden(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var stage:int=rig.task.phase
	if stage<2 and _visible(rig,d,c,rig.bud(),cam,GOLD):
		var p:Vector2=(rig.bud()-cam).round()
		for side:int in [-1,1]:_vine(c,p+Vector2(3*side,-10),t,side)
		Ink._halo(c,p,GOLD,16.)
		Ink._icon(c,"D031",p,19. if stage==0 else 11.,.16*sin(t*2.2))
		if stage==0:
			for i in 4:Ink._dot(c,p+Vector2(sin(t+i*4.)*4,9+fposmod(8.*t+3.*i,13.)),Vector2.ONE,GOLD)
	if stage!=2:return
	for i in 2:
		var color:=GOLD if i==0 else SKY
		var point:Vector2=rig.blossom(i)
		if not _visible(rig,d,c,point,cam,color):continue
		var q:Vector2=(point-cam).round()
		var picked:bool=rig.task.cargo==i
		Ink._halo(c,q,color,11 if picked else 25.)
		var w:=11. if picked else 21.+sin(t*4.)*1.15
		for s:int in [-1,1]:_vine(c,q+Vector2(s*3,1),t,s)
		Ink._icon(c,"C031" if i==0 else "C076",q+Vector2(0,1.5*sin(t*3.3+i)),w,.1*cos(t*3.3+i))
		if not picked and rig.task.cargo<0:
			for j in 7:
				var a:=j*TAU/7.+t
				Ink._dot(c,q+Vector2.from_angle(a)*13.,Vector2(1.,1.),color)


static func _lights(c:CanvasItem,p:Vector2,mask:int,tint:Color)->void:
	_plate(c,p,21,7,Color("222c44"))
	for j in 3:
		var q:=p+Vector2((j-1)*6,0)
		if mask & (1<<j):
			Ink._dot(c,q,Vector2(4,4),tint)
			Ink._dot(c,q+Vector2(0,-1),Vector2(2,1),PEARL)
		else:
			Ink._dot(c,q,Vector2(4,4),IRON)
			Ink._dot(c,q,Vector2(2,2),EDGE)


static func _stove(c:CanvasItem,p:Vector2,t:float,on:bool)->void:
	Ink._halo(c,p,GOLD,21.+1.7*sin(t*6.4))
	_plate(c,p+Vector2(7,-7),5,14,IRON)
	_plate(c,p+Vector2(7,-13),7,2,BRASS)
	_plate(c,p+Vector2(0,2),21,14,BRASS.darkened(.16))
	_plate(c,p+Vector2(0,2),15,10,EDGE)
	_plate(c,p+Vector2(0,9),23,3,IRON)
	_plate(c,p+Vector2(0,-6),23,2,GOLD)
	for side:int in [-1,1]:
		Ink._dot(c,p+Vector2(9*side,1),Vector2(1,10),GOLD)
		Ink._dot(c,p+Vector2(7*side,9),Vector2(4,1),SKY)
	for j in 6:
		var h:=2.+(1.+sin(t*9.+j*4.))*(2.4 if on else .85)
		Ink._dot(c,p+Vector2(2*j-5,6.-h*.5),Vector2(2,h),Color("ff7e39"))
		Ink._dot(c,p+Vector2(2*j-5,5.),Vector2(2,2),GOLD)
	for i in 4:
		var a:=fposmod(.55*t+i*.25,1.)
		Ink._dot(c,p+Vector2(7+sin(t*3.+i)*a*4,-16.-a*12),Vector2.ONE*(2.+a*2.),Color(PEARL,.5*(1.-a)))
	if on:Ink._icon(c,"P136",p,16.)


static func _duct(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var source:Vector2i=d.tile_at(rig.anchor)
	var solid:Vector2i=rig.obstruction(d)
	for j in range(1,rig.task.span+1):
		var cell:Vector2i=source+Vector2i(j*rig.task.side,0)
		var center:Vector2=d.center_of(cell)
		if not _visible(rig,d,c,center,cam,PINK if cell==solid else SKY):continue
		var p:Vector2=(center-cam).round()
		Ink._dot(c,p+Vector2(0,5),Vector2(20.,6.),EDGE)
		Ink._dot(c,p+Vector2(0,5),Vector2(20.,3.),IRON)
		Ink._dot(c,p+Vector2(0,4),Vector2(20.,1.),SKY.darkened(.22))
		_plate(c,p+Vector2(8,5),2,6,BRASS)
		if solid==d.NONE:
			for k in 2:
				var z:=fposmod(t*21.+j*20+k*9.,20.)
				Ink._dot(c,p+Vector2((10.-z)*rig.task.side,1-k*3),Vector2(4.,1.),Color(SKY,.5))
	for i in 3:
		var point:Vector2=rig.valve(i)
		if not _visible(rig,d,c,point,cam,GOLD):continue
		var q:Vector2=(point-cam).round()
		var tint:Color=GOLD if (1<<i)&rig.task.mask else SKY
		Ink._halo(c,q,tint,15.)
		_plate(c,q+Vector2(0,5),18,7,IRON)
		for side:int in [-1,1]:
			_plate(c,q+Vector2(8*side,1),2,10,BRASS)
			Ink._dot(c,q+Vector2(8*side,5),Vector2.ONE*2.,GOLD)
		c.draw_circle(q,9.,EDGE)
		c.draw_circle(q,8.,BRASS)
		c.draw_circle(q-Vector2(0,.5),7.4,GOLD.lightened(.17))
		c.draw_circle(q,6.9,EDGE)
		for blade in 5:
			var v:=Vector2.from_angle((t*4.3 if rig.task.phase>0 else .55)+blade*TAU*.2)
			var bend:=v.orthogonal()
			c.draw_line(q+v,q+v*5.,tint.darkened(.36),2.4)
			c.draw_line(q+v*3.,q+v*4.+bend*1.6,tint,2.3)
			Ink._dot(c,q+v*5.+bend,Vector2.ONE,PEARL)
		c.draw_circle(q,2.,BRASS)
		Ink._dot(c,q,Vector2.ONE*1.4,PEARL)
		if rig.task.phase>0:
			# Engraved pips are the physical linkage of this lever.
			# The separate mobile readout shows the combined result.
			_plate(c,q+Vector2(0,9),13,3,EDGE)
			for k in 3:
				var light:Color=PEARL if rig.TOGGLES[i]&(1<<k) else IRON
				Ink._dot(c,q+Vector2((k-1)*4,9),Vector2.ONE*2.,light)
		elif i==2:Ink._spark(c,q+Vector2(0,-14+sin(t*4.)),GOLD)


static func paint(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Vector2=(rig.anchor-cam).round()
	if _visible(rig,d,c,rig.anchor,cam,GOLD):
		if rig.garden():_nest(c,p,t,rig.task.get("returning",false))
		else:_stove(c,p,t,rig.task.get("phase",0)>=2)
		if rig.task.is_empty():Ink._spark(c,p+Vector2(0,-19.+sin(t*4.)),PEARL)
	if not rig.live():return
	if rig.garden():_garden(rig,d,c,cam,t)
	else:_duct(rig,d,c,cam,t)


static func _arrow(c:CanvasItem,start:Vector2,target:Vector2,col:Color,t:float)->void:
	if start.distance_squared_to(target)<25.*25.:return
	var dir:=start.direction_to(target)
	var q:Vector2=(start+dir*(24.+sin(t*4.)*1.6)).round()
	for s:int in [-1,1]:
		var e:Vector2=(q-dir*4.+dir.orthogonal()*3.*s).round()
		c.draw_line(q,e,EDGE,3.3)
		c.draw_line(q,e,col,1.6)
	Ink._dot(c,q-dir*8.,Vector2(2,2),col)


static func foreground(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not rig.live():return
	var stage:int=rig.task.phase
	var p:Vector2=d.actor-cam
	if not Ink.WINDOW.has_point(p):return
	if rig.garden():
		if stage==0:_arrow(c,p,rig.bud()-cam,GOLD,t)
		elif stage==1:
			var ball:Vector2=rig.pollen()-cam
			if rig.seen(d,rig.pollen()):
				Ink._halo(c,ball,GOLD,15.)
				for n in 4:
					Ink._dot(c,ball+Vector2(0,-n*3),Vector2.ONE*(5.-n),Color(GOLD,1.-n*.2))
				Ink._spark(c,ball,PEARL)
		else:
			if rig.task.cargo<0:
				for i in 2:_arrow(c,p,rig.blossom(i)-cam,GOLD if i==0 else SKY,t)
			else:_arrow(c,p,rig.anchor-cam,JADE,t)
			for side:int in [-1,1]:
				var q:Vector2=d.actor+Vector2(side*13,-12.+3.*sin(5.*t))
				if rig.seen(d,q) and d.fauna._visible(d.actor,q):
					Ink._halo(c,q-cam,GOLD,11.)
					Ink._icon(c,"C069",q-cam,13.,.1*sin(4.*t),float(d.facing))
					if rig.task.cargo>=0:Ink._dot(c,q-cam+Vector2(0,5),Vector2(3.,3.),GOLD if rig.task.cargo==0 else SKY)
					break
	else:
		var block:Vector2i=rig.obstruction(d)
		if block!=d.NONE:_arrow(c,p,d.center_of(block)-cam,PINK,t)
		elif stage==0:_arrow(c,p,rig.valve(2)-cam,SKY,t)
		elif stage==2:_arrow(c,p,rig.anchor-cam,JADE,t)
		if stage>0:
			var offset:Vector2=p+Vector2(0,-23.)
			_lights(c,offset,rig.task.mask,JADE if stage==2 else GOLD)
