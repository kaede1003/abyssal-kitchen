extends RefCounted
## Surveyed pieces only. The apparatus stays behind actors. A thin, raised
## pair of dials and the route telltales can be read even at arm's length.
const Ink=preload("res://game/world/depth_event_art.gd")
const GOLD:=Color("faca72")
const CYAN:=Color("86f7f2")
const FIRE:=Color("ff8c64")
const DARK:=Color("151727")
const IRON:=Color("38405c")
const BLUE:=Color("204365")
const BRASS:=Color("b16c45")
const RUST:=Color("774044")
const WHITE:=Color("fff4d2")


static func _bar(c:CanvasItem,p:Vector2,x:float,y:float,w:float,h:float,tint:Color)->void:
	c.draw_rect(Rect2(p+Vector2(x,y),Vector2(w,h)),tint)


static func _bolt(c:CanvasItem,p:Vector2,tint:=GOLD)->void:
	c.draw_circle(p,2.4,DARK)
	c.draw_circle(p,1.7,BRASS)
	Ink._dot(c,p,Vector2(2,2),tint)
	Ink._dot(c,p,Vector2.ONE,WHITE)


static func _dormant(c:CanvasItem,p:Vector2,t:float,moon:bool)->void:
	var tint:=CYAN if moon else FIRE
	Ink._halo(c,p,tint,21.+2.*sin(t*2.))
	for side:int in [-1,1]:
		_bar(c,p,side*7-3,4,6,5,DARK)
		_bar(c,p,side*7-2,5,4,2,BRASS)
		_bar(c,p,side*7-1,4,3,1,GOLD)
	c.draw_circle(p,10,DARK)
	c.draw_circle(p,9,BRASS)
	c.draw_arc(p,8.3,PI,PI*2.,14,GOLD,1.3)
	c.draw_circle(p,7,BLUE)
	if moon:
		c.draw_circle(p,5,CYAN)
		c.draw_circle(p-Vector2(2,2),4.2,BLUE)
		Ink._spark(c,p-Vector2(2,2),GOLD)
	else:
		Ink._icon(c,"A001",p,13.)
	for i in 4:_bolt(c,p+Vector2.from_angle(i*PI*.5)*9.,tint)
	Ink._spark(c,p-Vector2(0,16+roundf(1.4*sin(3.4*t))),GOLD)


static func _dial(c:CanvasItem,p:Vector2,face:int,goal:int,turn:float,t:float)->void:
	var solved:=face==goal and turn<=0
	var hand:=Vector2.UP.rotated((face-turn)*PI*.5)
	var star:=Vector2.UP.rotated(goal*PI*.5)
	Ink._halo(c,p,CYAN if solved else GOLD,15.)
	c.draw_circle(p,11.2,DARK)
	c.draw_circle(p,10.3,BRASS)
	c.draw_arc(p,9.8,PI,2.*PI,16,GOLD,1.3)
	c.draw_circle(p,8.7,DARK)
	c.draw_circle(p,7.5,BLUE if solved else IRON)
	for i in 4:
		var pos:=p+Vector2.from_angle(PI*.5*(i+.5))*8.8
		Ink._dot(c,pos,Vector2(2,2),BRASS)
		Ink._dot(c,pos,Vector2.ONE,WHITE)
	c.draw_line(p,p+hand*6.,CYAN,1.5)
	c.draw_circle(p+hand*5.7,3,CYAN)
	c.draw_circle(p+hand*4.3,2.,BLUE)
	_bolt(c,p,CYAN)
	var point:=p+star*11.
	c.draw_circle(point,3.6,DARK)
	c.draw_circle(point,2.2,BRASS)
	Ink._dot(c,point,Vector2(7,1),GOLD)
	Ink._dot(c,point,Vector2(1,7),GOLD)
	Ink._dot(c,point,Vector2(3,3),GOLD)
	Ink._dot(c,point,Vector2.ONE,WHITE)
	if solved:
		c.draw_arc(p,11.,0.,TAU,26,Color(CYAN,.73+.21*sin(5*t)),1.3)
		Ink._spark(c,p+Vector2.from_angle(t*2.)*11.,CYAN)


static func _hub(c:CanvasItem,p:Vector2,t:float,complete:bool)->void:
	var glow:=CYAN if complete else GOLD
	Ink._halo(c,p,glow,27.)
	for side:int in [-1,1]:
		var a:=PI*.5*(side-1)
		c.draw_arc(p,16.,a+.2,a+PI-.2,15,DARK,4.)
		c.draw_arc(p,16.,a+.2,a+PI-.2,15,BRASS,2.)
		c.draw_arc(p,16.6,a+.2,a+PI-.2,15,GOLD,.7)
		for j in range(-1,2):
			_bolt(c,p+Vector2.from_angle(a+PI*.5+j*.52)*16.,glow)
		var start:=p+Vector2(side*16,0)
		c.draw_line(start,start+Vector2(0,9),RUST,3)
		Ink._dot(c,start+Vector2(0,8),Vector2(8,3),BRASS)
		Ink._dot(c,start+Vector2(0,7),Vector2(6,1),GOLD)
	c.draw_circle(p,12,DARK)
	c.draw_circle(p,10,BLUE)
	for i in 4:
		var a:=PI*.5*i+t*.21
		c.draw_arc(p,9.,a+.14,a+1.4,8,CYAN,1.)
		Ink._dot(c,p+Vector2.from_angle(a)*8.,Vector2(2,2),WHITE)
	Ink._icon(c,"O010",p,13.)


static func _pair(v,c:CanvasItem,p:Vector2,t:float)->void:
	_bar(c,p,-17,-2,34,5,DARK)
	_bar(c,p,-17,-1,34,2,BRASS)
	_bolt(c,p,CYAN if v.aligned() else GOLD)
	for i in 2:
		var f:float=v.flare/.36
		_dial(c,p+Vector2(i*34-17,0),v.task.face[i],v.task.goal[i],f*f*(1. if v.struck==i else 2.),t)


static func _moons(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var raised:bool=v.task.has("lift")
	var center:Vector2=v.top() if raised else v.anchor
	if raised:
		for j in range(v.task.lift+1):
			var cell:Vector2=v.anchor-Vector2(0,j*20)
			if not v.visible(d,cell):continue
			var at:Vector2=(cell-cam).round()
			var half:=10 if j in [0,v.task.lift] else 20
			var offset:=0 if j==v.task.lift else -10
			_bar(c,at,-2,offset,4,half,DARK)
			_bar(c,at,-1,offset,2,half,CYAN)
			if j==v.task.lift:
				_track(c,at,true,1,t)
				_bolt(c,at,CYAN)
			if j==0:_track(c,at,false,1,t)
	for side:int in [-1,1]:
		var k:=int(side>0)
		var live:bool=v.channel(d,side)
		for i in range(1,v.task.arms[k]+1):
			var world:Vector2=center+Vector2(side*20*i,0)
			if not v.visible(d,world,true):continue
			var p:Vector2=(world-cam).round()
			if not v.visible(d,world):
				Ink._dot(c,p,Vector2(4,1),BRASS)
				if sin(3.*t-i)>.35:Ink._spark(c,p,CYAN)
				continue
			if raised:_track(c,p,i<=v.task.conduit[k],side,t)
			_bar(c,p,-10,-2,20,4,Color(DARK,.79))
			_bar(c,p,-10,-2,20,1,BRASS)
			_bar(c,p,-10,0,20,1,CYAN if live else RUST)
			if live:Ink._dot(c,p+Vector2(side*(int(t*46)%20-10),0),Vector2(4,2),WHITE)
			if i==v.task.arms[k]:
				for sign_x:int in [-1,1]:
					_bar(c,p,sign_x*8-2,4,4,5,RUST)
					_bar(c,p,sign_x*8-3,7,6,2,BRASS)
				var f:float=v.flare/.36
				_dial(c,p,v.task.face[k],v.task.goal[k],f*f*(1. if v.struck==k else 2.),t)
			elif i%2==0:
				_bolt(c,p,CYAN if live else GOLD)
	if v.visible(d,v.anchor):_hub(c,(v.anchor-cam).round(),t,v.aligned())


static func _track(c:CanvasItem,p:Vector2,live:bool,dir:int,t:float)->void:
	# The bright top edge sits at exactly the boots' one-way collision.
	_bar(c,p,-10,10,20,4,DARK)
	_bar(c,p,-10,10,20,1,BRASS if live else IRON)
	_bar(c,p,-10,11,20,1,RUST)
	_bar(c,p,-10,13,20,1,IRON)
	for side:int in [-1,1]:
		_bar(c,p,side*5-1,11,3,4,DARK)
		_bar(c,p,side*5-1,11,2,2,BRASS)
		_bar(c,p,side*5-1,11,1,1,GOLD)
	if live:_bar(c,p,dir*(int(t*47)%20-10)-1,10,3,1,GOLD)


static func _signals(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	for side:int in [-1,1]:
		if v.task.stage==v.SIGNAL and side==v.task.way:continue
		var world:Vector2=v.lamp_at(side)
		if not v.visible(d,world,true):continue
		var p:Vector2=(world-cam).round()
		if not v.visible(d,world):
			Ink._spark(c,p,FIRE)
			continue
		var tint:=FIRE if (v.task.stage==v.CHOOSE)==(side<0) else CYAN
		_bar(c,p,-2,1,4,9,DARK)
		_bar(c,p,-1,2,1,7,BRASS)
		_bar(c,p,-4,8,8,2,IRON)
		Ink._halo(c,p,tint,11.+1.5*sin(t*5.))
		c.draw_circle(p,5.5,DARK)
		c.draw_circle(p,4.3,BRASS)
		c.draw_circle(p,3.3,tint)
		Ink._spark(c,p,WHITE)


static func _engine(v,c:CanvasItem,p:Vector2,t:float)->void:
	var loaded:bool=v.task.stage>=v.RETURN
	var dir:int=-v.task.way if loaded else v.task.way
	var tint:=CYAN if v.task.returning else FIRE
	Ink._halo(c,p,tint,18.+2.*sin(t*4.))
	_bar(c,p,-12,-6,24,13,DARK)
	_bar(c,p,-11,-5,22,9,RUST)
	_bar(c,p,-9,-5,18,7,IRON)
	_bar(c,p,-8,-4,16,6,DARK)
	_bar(c,p,-11,-7,22,3,DARK)
	_bar(c,p,-10,-6,20,2,BRASS)
	_bar(c,p,-9,-6,18,1,GOLD)
	_bar(c,p,-12,4,24,1,BRASS)
	_bar(c,p,-9,5,18,1,RUST)
	for side:int in [-1,1]:
		_bar(c,p,side*9-1,-4,2,7,BRASS)
		_bar(c,p,side*9-1,-4,1,4,GOLD)
		var hub:=p+Vector2(7*side,7)
		c.draw_circle(hub,3.7,DARK)
		c.draw_circle(hub,2.8,IRON)
		_bolt(c,hub)
		Ink._dot(c,hub+Vector2.from_angle(v.task.travel*dir*.31)*2.,Vector2.ONE,WHITE)
	_bar(c,p,dir*8-2,-10,4,4,RUST)
	_bar(c,p,dir*8-3,-11,6,2,BRASS)
	_bar(c,p,dir*8-2,-11,4,1,GOLD)
	_bolt(c,p+Vector2(dir*11,0),tint)
	if loaded:
		Ink._icon(c,"O044",p-Vector2(0,2),14.)
	else:
		for x in range(-5,6,3):_bar(c,p,x,-3,2,5,FIRE if (x&1)==0 else BRASS)
	for i in 4:
		var f:=fposmod(t*1.3+i*.25,1.)
		var at:=p+Vector2(dir*(8-8*f)+sin((i+f)*2),-11-f*9)
		Ink._dot(c,at,Vector2(2,2),Color(tint,1.-f))


static func _reverse(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var side:int=v.retained()
	if not side:return
	var key:Vector2=v.reroute()
	if not v.visible(d,key,true):return
	var p:Vector2=(key-cam).round()
	if not v.visible(d,key):
		Ink._spark(c,p,FIRE)
		return
	Ink._halo(c,p,FIRE,13.+sin(3.*t))
	_bar(c,p,-7,5,14,5,DARK)
	_bar(c,p,-5,6,10,2,BRASS)
	_bar(c,p,-5,6,10,1,GOLD)
	var top:=p+Vector2(side*4,-4)
	c.draw_line(p+Vector2.DOWN*5,top,DARK,4.)
	c.draw_line(p+Vector2.DOWN*5,top,GOLD,1.5)
	_bolt(c,p+Vector2.DOWN*5)
	_bar(c,top,-5,-3,10,6,DARK)
	_bar(c,top,-4,-2,8,4,Color("d34246"))
	_bar(c,top,-3,-2,5,1,Color("ffae7f"))
	Ink._spark(c,top-Vector2(0,6.+sin(t*3.)),FIRE)


static func _train(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	for n in 2:
		var focus:Vector2=v.top() if n else v.anchor
		var lit:bool=(v.task.stage>=v.RISE)==bool(n)
		var dir:int=v.task.way if v.task.stage<v.RETURN else -v.task.way
		for k in range(-v.task.arms[0],v.task.arms[1]+1):
			var world:=focus+Vector2(k*20,0)
			if not v.visible(d,world,true):continue
			var p:Vector2=(world-cam).round()
			if v.visible(d,world):
				_track(c,p,lit,dir,t)
				if k in [-v.task.arms[0],v.task.arms[1]]:
					_bar(c,p,-7,5,14,5,DARK)
					_bar(c,p,-6,6,12,3,RUST)
					_bar(c,p,-6,6,12,1,GOLD)
					for j in [-4,0,4]:_bar(c,p,j,7,2,2,BRASS)
			elif lit:
				_bar(c,p,-4,6,8,1,BRASS)
				_bar(c,p,-1,6,3,1,FIRE)
	for i in range(v.task.lift+1):
		var world:Vector2=v.anchor-Vector2(0,20*i)
		if not v.visible(d,world):continue
		var p:Vector2=(world-cam).round()
		for side:int in [-1,1]:
			var x:=side*11
			_bar(c,p,x-1,-10,3,20,DARK)
			_bar(c,p,x,-10,1,20,BRASS)
			_bolt(c,p+Vector2(x,0))
		if i==v.task.lift:
			var position:=p+Vector2(6 if v.task.stage>v.LIFT else -6,-7)
			c.draw_line(p,position,DARK,5.)
			c.draw_line(p,position,BRASS,2.)
			_bolt(c,p)
			_bolt(c,position,CYAN)
	_reverse(v,d,c,cam,t)
	if v.task.stage in [v.CHOOSE,v.SIGNAL]:_signals(v,d,c,cam,t)
	if v.visible(d,v.cart()):_engine(v,c,(v.cart()-cam).round(),t)


static func paint(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if v.task.is_empty():
		if not v.visible(d,v.anchor,true):return
		var p:Vector2=(v.anchor-cam).round()
		if v.visible(d,v.anchor):_dormant(c,p,t,v.moons())
		else:
			for x in [-4,0,4]:Ink._spark(c,p+Vector2(x,2*sin(t+x)),GOLD)
	elif v.moons():_moons(v,d,c,cam,t)
	else:_train(v,d,c,cam,t)


static func foreground(v,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if Game.s.world.atlas.get("crosscut",false):
		v.Paths.display(c,d.actor-cam,v.signal_view(d),t,CYAN if v.moons() else FIRE)
	if v.moons():
		for point:Vector2 in [v.anchor,v.wing(-1),v.wing(1)]:
			if v.near(d,point,35.):
				var pos:Vector2=Vector2(point.x,minf(point.y,d.actor.y))-cam
				_pair(v,c,pos.round()-Vector2(0,32),t)
				break
		return
	var phase:int=v.task.stage
	if phase in [v.CHOOSE,v.SIGNAL]:
		_signals(v,d,c,cam,t)
		return
	var goal:Vector2=v.top() if phase==v.LIFT else v.cart()
	if not v.visible(d,goal):return
	var p:Vector2=(goal-cam).round()-Vector2(0,18)
	if phase==v.BRAKE:
		c.draw_circle(p,7.,DARK)
		c.draw_arc(p,6.,-PI*.5,-PI*.5+TAU*maxf(v.task.charge,.02),15,FIRE,1.8)
		var dir:int=v.task.way
		for i in 4:_bar(c,p,dir*(i*2-3)-1,i-4,2,8-2*i,GOLD if i%2==0 else FIRE)
	elif phase in [v.ARRIVED,v.LIFT]:
		Ink._spark(c,p+Vector2(0,sin(5*t)*2),CYAN)
		Ink._halo(c,p,CYAN,8.)
	elif v.travelling() and not v.can_roll(d,3.):
		var aim:Vector2=v.axis()
		var q:Vector2=p+Vector2(0,18)+aim*(10.+sin(t*5))
		Ink._spark(c,q,FIRE)
