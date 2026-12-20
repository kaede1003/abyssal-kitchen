extends RefCounted
const Ink=preload("res://game/world/depth_event_art.gd")
const GOLD:=Color("ffcf74")
const JADE:=Color("70f6cf")
const CORAL:=Color("fa9179")
const DARK:=Color("16192b")
const SEA:=Color("265575")
const VERDIGRIS:=Color("307e85")
const COPPER:=Color("b56243")
const WINE:=Color("793c49")
const WHITE:=Color("fff7df")
const Glow=preload("res://game/world/abyss_trials_art.gd")
const LILAC:=Color("e9aeff")


static func _bar(c:CanvasItem,p:Vector2,x:float,y:float,w:float,h:float,tint:Color)->void:
	c.draw_rect(Rect2((p+Vector2(x,y)).round(),Vector2(w,h)),tint)


static func _stud(c:CanvasItem,p:Vector2,shine:=GOLD)->void:
	Ink._dot(c,p,Vector2(4,4),DARK)
	Ink._dot(c,p,Vector2(3,3),COPPER)
	Ink._dot(c,p,Vector2(2,2),shine)
	Ink._dot(c,p,Vector2.ONE,WHITE)


static func _bridge(c:CanvasItem,p:Vector2)->void:
	_bar(c,p,-10,10,20,4,DARK)
	_bar(c,p,-10,10,20,1,VERDIGRIS)
	_bar(c,p,-10,11,20,1,SEA)
	_bar(c,p,-4,10,8,1,JADE)
	for side:int in [-1,1]:
		var tip:=p+Vector2(6*side,12)
		c.draw_line(tip,p+Vector2(side,16),DARK,3.)
		c.draw_line(tip,p+Vector2(side,16),VERDIGRIS,1.)
		_bar(c,p,6*side-1,10,2,4,WINE)
		_bar(c,p,6*side-1,10,2,2,COPPER)
		_bar(c,p,6*side-1,10,1,1,GOLD)
	_bar(c,p,-2,14,4,3,DARK)
	_bar(c,p,-1,14,2,2,COPPER)


static func _shell(c:CanvasItem,p:Vector2,t:float,col:Color,open:bool)->void:
	# Stepped nacre panels, a warm copper frame and a dark glass window.
	Ink._halo(c,p,col,22.+2.*sin(3.*t))
	for side:int in [-1,1]:
		for n in 3:
			var rim:=p+Vector2(side*(7+n*3),2-n*3)
			var tip:=rim+Vector2(side*2,-6+n)
			c.draw_line(rim,tip,DARK,5.)
			c.draw_line(rim,tip,SEA,3.)
			c.draw_line(rim+Vector2(0,1),tip,JADE if open else VERDIGRIS,1.)
			_stud(c,tip,col if n==2 else GOLD)
		_bar(c,p,side*8-3,5,6,5,DARK)
		_bar(c,p,side*8-2,6,4,2,WINE)
		_bar(c,p,side*8-2,6,4,1,GOLD)
	_bar(c,p,-10,-7,20,15,DARK)
	_bar(c,p,-8,-9,16,19,DARK)
	_bar(c,p,-7,-8,14,17,COPPER)
	_bar(c,p,-6,-7,12,15,SEA)
	_bar(c,p,-8,6,16,3,WINE)
	_bar(c,p,-8,6,16,1,GOLD)
	for k in 3:
		var width:=8-2*k
		_bar(c,p,-width,-9-2*k,width*2,2,DARK)
		_bar(c,p,1-width,-10-2*k,width*2-2,2,COPPER)
		_bar(c,p,2-width,-10-2*k,width*2-4,1,GOLD)
	if open:
		Ink._icon(c,"A001",p+Vector2(0,-1),15.)
	else:
		_bar(c,p,-4,-6,8,12,VERDIGRIS)
		_bar(c,p,-3,-6,5,10,col)
		_bar(c,p,-2,-4,2,7,WHITE)
	_stud(c,p-Vector2(0,14),col)
	if not open:Ink._spark(c,p-Vector2(0,19+1.6*sin(3.*t)),col)


static func _mirror(c:CanvasItem,p:Vector2,t:float,hands:int,live:bool,lock:bool,empty:bool)->void:
	var tint:=JADE if live else (CORAL if lock else GOLD)
	Ink._halo(c,p,tint,14.+sin(4.*t))
	c.draw_circle(p,10.5,DARK)
	c.draw_circle(p,9.1,SEA)
	c.draw_circle(p,7.5,DARK)
	for i in 4:
		var arc:=i*PI*.5
		c.draw_arc(p,9.2,arc+.21,arc+1.38,6,COPPER,2.)
		c.draw_arc(p,9.7,arc+.22,arc+1.37,6,GOLD,.7)
		_stud(c,p+Vector2.from_angle(arc)*10.,tint)
	if lock and not live:
		_bar(c,p,-5,-4,10,10,WINE)
		_bar(c,p,-4,-4,8,8,COPPER)
		_bar(c,p,-4,-4,8,2,GOLD)
		_bar(c,p,-2,-2,4,3,DARK)
		_bar(c,p,-1,0,2,3,DARK)
		Ink._spark(c,p-Vector2(0,1),CORAL)
		return
	if empty:
		for i in 4:
			var a:=PI*.5*i
			c.draw_arc(p,5.,a+.18,a+1.36,5,GOLD,.95)
		return
	var v:=Vector2(5,hands*5)
	var off:=Vector2(-hands,1)
	c.draw_line(p-v,p+v,VERDIGRIS,5.)
	c.draw_line(p-v+off,p+v+off,tint,2.)
	c.draw_line(p-v,p+v,WHITE,1.)
	Ink._spark(c,p+v*sin(2.7*t),WHITE)


static func _guide(b,d,c:CanvasItem,cam:Vector2,t:float,a:Vector2,z:Vector2,lit:bool)->bool:
	var dir:=a.direction_to(z)
	var count:=roundi(a.distance_to(z)*.05)
	var up:=absf(dir.y)>.5
	# Use a clipped, tile-sized ray so a cave wall or fog can hide even
	# the far half of a single lens span.
	for i in range(count+1):
		var world:=a+dir*(20*i)
		var p:Vector2=(world-cam).round()
		var cell:Vector2i=d.tile_at(world)
		var rock:bool=d.cave.solid(cell.x,cell.y)
		var bright:=lit
		if rock:lit=false
		if not Ink.WINDOW.has_point(p) or not b.visible(d,world,true):continue
		if rock:
			if bright:
				Ink._spark(c,p-dir*8.,GOLD)
				for j in 3:
					var offset:=dir.orthogonal()*(j-1)*3.
					Ink._dot(c,p-dir*6.+offset,Vector2(2,1),COPPER)
			continue
		if not up:_bridge(c,p)
		var enter:=p-dir*(10 if i>0 else 0)
		var out:=p+dir*(10 if i<count else 0)
		if lit:
			c.draw_line(enter,out,Color(JADE,.16),5.)
			c.draw_line(enter,out,Color(JADE,.56),2.)
			c.draw_line(enter,out,Color(WHITE,.86),.9)
			if i>0 and i<count:
				var glow:=p+dir*float(int(t*44)%20-10)
				Ink._dot(c,glow,Vector2.ONE*2,WHITE)
				if i%2:Ink._dot(c,p+dir.orthogonal()*sin(4.*t+i)*3.,Vector2.ONE,JADE)
		else:
			c.draw_dashed_line(enter,out,Color(GOLD,.49),.9,2.)
	return lit


static func paint(b,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if b.task.is_empty():
		if not b.visible(d,b.anchor,true):return
		var p:Vector2=(b.anchor-cam).round()
		if b.visible(d,b.anchor):_shell(c,p,t,JADE,false)
		else:Ink._spark(c,p+Vector2(sin(2.7*t)*2,0),JADE)
		return
	var legs:Array[Vector2]=b.path()
	var live:=true
	for i in 3:
		if i==1 and not b.task.bend:live=false
		if i==2 and not b.task.lock:live=false
		live=_guide(b,d,c,cam,t,legs[i],legs[i+1],live)
	for upper:bool in [false,true]:
		var gate:Vector2=b.shaft(upper)
		if b.visible(d,gate):
			_shell(c,(gate-cam).round(),t,JADE if upper else GOLD,live)
		var at:Vector2=b.pivot(upper)
		if not b.visible(d,at):continue
		var lock:bool=upper!=b.chart()
		var turned:bool=b.task.lock if lock else b.task.bend
		var sign_x:=signi(b.task.arm)*(1 if upper else -1)
		_mirror(c,(at-cam).round(),t,sign_x if turned else -sign_x,turned,lock,not b.chart() and not lock and not turned)


static func foreground(b,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not b.running():return
	var wave:=sin(t*5.)
	if b.ripple>0 and b.visible(d,b.flash):
		var blink:Vector2=(b.flash-cam).round()
		for n in 6:
			var angle:float=n*TAU/6.+b.ripple
			Ink._dot(c,blink+Vector2.from_angle(angle)*(22.-b.ripple*34.),Vector2.ONE*2.,Color(JADE,b.ripple*2.))
	if b.ready(d):
		for upper:bool in [false,true]:
			var station:Vector2=b.shaft(upper)
			if not b.visible(d,station):continue
			var p:Vector2=(station-cam).round()+Vector2(0,-29+wave)
			var col:=LILAC if upper else GOLD
			Ink._halo(c,p,col,16.)
			Glow._rim(c,p,t*.65,col,12.)
			c.draw_circle(p,10.,Color(DARK,.93))
			Ink._icon(c,"C070" if upper else "O013",p,21.,.06*wave)
		return
	var active:Vector2=b.pivot(not b.chart() if b.task.bend else b.chart())
	if b.task.lock or not b.visible(d,active):return
	var p:Vector2=(active-cam).round()
	if b.task.bend:
		var vector:=Vector2.LEFT*signi(b.task.arm) if b.chart() else Vector2.DOWN
		Glow._arrow(c,p+vector*(19+wave),vector,GOLD)
		Glow._arrow(c,p+vector*(25+wave),vector,WHITE)
		if b.task.charge>0:
			var angle:float=TAU*b.task.charge-PI*.5
			c.draw_arc(p,13.,-PI*.5,angle,20,DARK,3.)
			c.draw_arc(p,13.,-PI*.5,angle,20,GOLD,1.7)
	else:
		Glow._rim(c,p,t,GOLD)
		Ink._spark(c,p-Vector2(0,17+wave),WHITE)
