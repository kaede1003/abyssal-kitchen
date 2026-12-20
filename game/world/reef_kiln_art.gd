extends RefCounted
## Pottery flues, wheel and pyrometer. The flow edge, clamp and firing
## colours all sample live state. A wall hides each section independently.
const Ink=preload("res://game/world/depth_event_art.gd")
const INK:=Color("151830")
const IRON:=Color("3d4362")
const BRONZE:=Color("9e5347")
const BRASS:=Color("e4954c")
const GOLD:=Color("ffd788")
const WHITE:=Color("fffadb")
const FROST:=Color("79e9fa")
const HEAT:=Color("ff853a")
const GLAZE:=Color("87ffd2")
const CREAM:=Color("ffebc0")


static func _stud(c:CanvasItem,p:Vector2,hue:Color)->void:
	Ink._dot(c,p,Vector2(5,5),INK)
	Ink._dot(c,p,Vector2(3,3),BRONZE)
	Ink._dot(c,p,Vector2(2,2),hue)
	Ink._dot(c,p-Vector2.ONE,Vector2.ONE,WHITE)


static func _segment(c:CanvasItem,a:Vector2,b:Vector2,hue:Color,fill:float,t:float)->void:
	var axis:=a.direction_to(b)
	var offset:=Vector2.UP if axis.y==0. else Vector2.LEFT
	c.draw_line(a,b,INK,5.)
	c.draw_line(a,b,BRONZE if hue==HEAT else IRON,3.4)
	c.draw_line(a+offset,b+offset,hue.darkened(.28),.65)
	var length:=clampf(fill,0.,a.distance_to(b))
	if length>0.:
		var end:=a+axis*length
		c.draw_line(a,end,hue,2.)
		var shine:=fposmod(t*35.,20.)
		if shine<length:
			var tip:=a+axis*shine
			c.draw_line(tip,a+axis*minf(shine+3.,length),WHITE,1.)
		if fill<a.distance_to(b):
			Ink._halo(c,end,hue,8.)
			Ink._spark(c,end,WHITE)
	elif cos(t*4.)>.3:
		Ink._dot(c,a.lerp(b,.5),Vector2.ONE,hue)


static func _supply(rig,d,c:CanvasItem,cam:Vector2,t:float,i:int)->void:
	var s:=signi(rig.span(i))
	var count:=absi(rig.span(i))
	var hue:=HEAT if i==rig.HOT else FROST
	var front:float=rig.level(i)
	var turn:Vector2=rig.elbow(i)
	var side:=Vector2.RIGHT*s
	for j in range(count+1):
		var point:Vector2=turn+side*(j*20)
		var p:Vector2=(point-cam).round()+Vector2(0,7)
		if not Ink.WINDOW.has_point(p) or not rig.visible(d,point):continue
		var right:=0 if j==count else 10
		var left:=6 if j==0 else -10
		var before:=20*(count-j)-right
		_segment(c,p+side*right,p+side*left,hue,front-before,t)
		if j>0:
			var ferrule:=p-side*8.
			Ink._dot(c,ferrule,Vector2(3.5,6),INK)
			Ink._dot(c,ferrule,Vector2(2.,5),BRASS)
			Ink._dot(c,ferrule-Vector2.DOWN*2,Vector2(2.,1),CREAM)
			if j%3==0:
				for sign_x:int in [-1,1]:
					var end:=p+Vector2(sign_x*6,2)
					var joint:=p+Vector2(0,5)
					c.draw_line(end,joint,INK,2.9)
					c.draw_line(end,joint,BRONZE,1.3)
				Ink._dot(c,p+Vector2(0,5),Vector2(3,1),BRASS)
		else:_stud(c,p+side*6,hue)
	for j:int in rig.rise(i):
		var point:Vector2=turn+Vector2.DOWN*(20*j)
		var p:Vector2=(point-cam).round()+side*6.
		if not Ink.WINDOW.has_point(p) or not rig.visible(d,point):continue
		var begin:=7 if j==0 else -10
		_segment(c,p+Vector2.DOWN*begin,p+Vector2.DOWN*10,hue,front-20*(count+j)-begin,t)
		if j>0:
			Ink._dot(c,p,Vector2(6,3),INK)
			Ink._dot(c,p,Vector2(6,1),BRASS)
	var head:Vector2=rig.head(i)
	var lens:Vector2=(head-cam).round()
	if not Ink.WINDOW.has_point(lens):return
	if not rig.visible(d,head):
		var cell:Vector2i=d.tile_at(head)
		if d.cave.solid(cell.x,cell.y) and d.surveyed(cell):
			for k in 4:Ink._dot(c,lens+Vector2(k*2-4,k%2-k),Vector2(2,1),hue.darkened(k*.1))
		return
	var lit:bool=rig.opened(i)
	Ink._halo(c,lens,hue,19.+1.5*sin(t*4.))
	c.draw_circle(lens,9.3,INK)
	c.draw_circle(lens,8.2,BRONZE)
	c.draw_arc(lens,7.6,-PI,.2,19,GOLD,1.2)
	c.draw_circle(lens,6.5,INK)
	c.draw_circle(lens,5.5,hue.darkened(.38))
	if i==rig.HOT and not lit:
		for j in 6:
			var axis:=Vector2.from_angle(TAU*j/6.)
			var chunk:Vector2=lens+axis*(3.5+rig.task.clay*1.7)
			c.draw_circle(chunk,2.65,BRONZE)
			c.draw_circle(chunk-Vector2(.45,.6),1.85,BRASS)
			Ink._dot(c,chunk-Vector2(0,1),Vector2(1,1),GOLD)
		Ink._dot(c,lens,Vector2(3,4),HEAT)
	elif not lit:
		for j in 4:
			var axis:=Vector2.from_angle(TAU*j/4.)
			c.draw_line(lens+axis*4,lens+axis*9,INK,2.8)
			c.draw_line(lens+axis*4,lens+axis*9,WHITE,1.1)
		c.draw_circle(lens,3.5,INK)
		c.draw_circle(lens,2.,FROST)
	else:
		for j in 3:
			var start:=j*TAU/3.+t*4.
			c.draw_arc(lens,4.,start,start+1.3,9,hue,1.5)
		c.draw_circle(lens,1.7,WHITE)
	Ink._dot(c,lens+Vector2(-4,-6),Vector2(3,1),WHITE)
	if not lit:Ink._spark(c,lens+Vector2(0,-12+sin(t*5)),hue)


static func _wheel(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Vector2=(rig.anchor-cam).round()
	if not Ink.WINDOW.has_point(p) or not rig.visible(d,rig.anchor):return
	var heat:float=rig.task.get("heat",0.)
	var fuel:=Color("bb3833").lerp(HEAT,minf(1.,heat*2.))
	var radiant:=fuel.lerp(CREAM,heat*.65)
	Ink._halo(c,p,radiant,14.+heat*17.+sin(t*6.))
	for side:int in [-1,1]:
		var arm:=p+Vector2(side*7,1)
		Ink._dot(c,arm,Vector2(6,16),INK)
		Ink._dot(c,arm,Vector2(4,15),BRONZE)
		Ink._dot(c,arm-Vector2(0,1),Vector2(2,13),BRASS)
		_stud(c,arm+Vector2(0,-6),FROST if rig.task.get("cold_span",1)*side>0 else HEAT)
	Ink._dot(c,p+Vector2(0,8),Vector2(22,6),INK)
	Ink._dot(c,p+Vector2(0,8),Vector2(20,3),BRONZE)
	Ink._dot(c,p+Vector2(0,7),Vector2(20,1),GOLD)
	for j in 6:
		Ink._dot(c,p+Vector2(j*3-7,9),Vector2(2,1),BRASS if j%2==0 else INK)
	Ink._dot(c,p+Vector2(0,3),Vector2(17,6),INK)
	for k in 5:
		var h:=1.+heat*(2.+sin(t*12+k*3))
		var tip:=p+Vector2((k-2)*3,4-h*.5)
		Ink._dot(c,tip,Vector2(2,h),radiant)
		if heat>.3:Ink._dot(c,tip+Vector2(0,h*.5),Vector2(2,1),WHITE)
	Ink._dot(c,p,Vector2(18,3),BRASS)
	Ink._dot(c,p+Vector2.UP,Vector2(16,1),GOLD)
	Ink._dot(c,p+Vector2(fposmod(t*26,13.)-7,-1),Vector2(3,1),WHITE)
	if not rig.live():return
	if rig.task.variant:
		var plate:Vector2=rig.plate()
		if not rig.visible(d,plate):return
		var lit:bool=rig.feeding(d)
		var top:Vector2=(plate-cam).round()+Vector2(0,8 if lit else 5)
		for k in 3:Ink._dot(c,top+Vector2(0,k*2),Vector2(13+k%2*3,2),[BRONZE,INK,BRASS][k])
		Ink._dot(c,top,Vector2(19,4),INK)
		Ink._dot(c,top,Vector2(17,2),WHITE if lit else HEAT)
		if not lit and rig.primed():Ink._spark(c,top+Vector2(0,-5+sin(t*5)),HEAT)
	elif rig.primed():
		var at:=p-Vector2(0,4)
		var angle:=.78 if rig.task.valve else -.78
		var end:=at+Vector2.UP.rotated(angle)*8
		c.draw_line(at,end,INK,3.)
		c.draw_line(at,end,GOLD,1.4)
		_stud(c,end,HEAT if rig.task.valve else FROST)


static func paint(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if rig.live():
		for i in 2:_supply(rig,d,c,cam,t,i)
	_wheel(rig,d,c,cam,t)


static func _dial(rig,c:CanvasItem,p:Vector2,t:float)->void:
	# Cold glass on the left, the firing band at noon, blowout to the right.
	var heat:float=rig.task.heat
	var start:=PI*.82
	var sweep:=PI*1.36
	var warm:float=start+rig.MIN_HEAT*sweep
	var hot:float=start+rig.MAX_HEAT*sweep
	var axis:=Vector2.from_angle(start+sweep*heat)
	c.draw_circle(p,14.,INK)
	c.draw_circle(p,13.,BRONZE)
	c.draw_arc(p,12.6,-PI,.16,28,GOLD,1.1)
	c.draw_circle(p,11.7,INK)
	c.draw_arc(p,9.2,start,warm,18,FROST.darkened(.25),2.5)
	c.draw_arc(p,9.2,warm,hot,18,HEAT,3.4)
	c.draw_arc(p,9.2,hot,start+sweep,10,Color("e84243"),2.5)
	for j in 11:
		var tick:=Vector2.from_angle(start+sweep*j*.1)
		c.draw_line(p+tick*5.8,p+tick*7.,CREAM,.75)
	for edge:float in [warm,hot]:
		var tick:=Vector2.from_angle(edge)
		c.draw_line(p+tick*7.,p+tick*11.,WHITE,1.)
	c.draw_line(p-axis*2.,p+axis*9.2,INK,2.8)
	c.draw_line(p-axis*2.,p+axis*9.2,WHITE,1.35)
	c.draw_circle(p,2.2,GOLD)
	c.draw_circle(p,.98,BRONZE)
	if rig.workable():Ink._spark(c,p+Vector2(0,8),GLAZE)
	elif heat>rig.MAX_HEAT and sin(t*24.)>-.14:
		Ink._dot(c,p+Vector2(0,6),Vector2(2,4),HEAT)
		Ink._dot(c,p+Vector2(0,10),Vector2(2,1),WHITE)
	else:Ink._dot(c,p+Vector2(0,8),Vector2(5,1),FROST)


static func _piece(c:CanvasItem,p:Vector2,t:float,shape:float,hue:Color)->void:
	# A single clay profile widens into a lens or opens into a neck.
	var flat:=maxf(0.,-shape)
	var tall:=maxf(0.,shape)
	var w:=6.+flat*3.
	var height:=8+roundi(7*tall-3*flat)
	var body:=p+Vector2(0,4)
	for row in height:
		var v:=float(row)/height
		var half:=w*(.59+.41*sin(v*PI)-.4*tall*smoothstep(.54,.89,v))
		var at:=body-Vector2(0,row)
		var glaze:=hue.lerp(BRONZE,.54*(1.-v))
		Ink._dot(c,at,Vector2(roundf(2*half)+2,1),INK)
		Ink._dot(c,at,Vector2(roundf(2*half),1),glaze.darkened(.38))
		Ink._dot(c,at-Vector2(1,0),Vector2(roundf(1.64*half),1),glaze)
		if row==1:Ink._dot(c,at,Vector2(roundf(2*half),1),GOLD)
		if row==3 and shape>.15:
			for x in 3:Ink._dot(c,at+Vector2((x-1)*3,0),Vector2(2,1),FROST)
		if v>.3 and v<.75:Ink._dot(c,at-Vector2(half*.49,0),Vector2(1,1),WHITE)
	var mouth:=body-Vector2(0,height)
	if shape>.12:
		Ink._dot(c,mouth,Vector2(8,4),INK)
		Ink._dot(c,mouth,Vector2(7,2),GOLD)
		Ink._dot(c,mouth,Vector2(4,1),BRONZE)
		if shape==1.:
			for i in 2:
				var q:=fposmod(t*1.7+i*.5,1.)
				c.draw_arc(mouth,3.+q*6.,PI*1.2,PI*1.8,9,Color(GLAZE,1.-q),.85)
	elif shape<-.12:
		Ink._dot(c,mouth,Vector2(2*w,2),BRASS)
		Ink._dot(c,mouth+Vector2.UP,Vector2(2*w-2,1),FROST)
		Ink._dot(c,mouth+Vector2(-1,-2),Vector2(2*w-6,1),CREAM)
		if shape==-1.:Ink._spark(c,mouth+Vector2(sin(t*6.)*6,-2),GLAZE)
	Ink._dot(c,body+Vector2.DOWN,Vector2(17,3),INK)
	Ink._dot(c,body+Vector2.DOWN,Vector2(15,1),BRASS)
	Ink._dot(c,body+Vector2(fposmod(t*23.,12.)-7,1),Vector2(3,1),CREAM)


static func _arrow(c:CanvasItem,p:Vector2,dir:Vector2,hue:Color,t:float)->void:
	var q:=p+dir*(20.+sin(t*5.)*2.)
	for s:int in [-1,1]:
		var wing:=q-dir*4.+dir.orthogonal()*s*2.8
		c.draw_line(q,wing,INK,3.4)
		c.draw_line(q,wing,hue,1.56)
	Ink._dot(c,q,Vector2.ONE,WHITE)


static func reveal(rig,c:CanvasItem,p:Vector2,t:float)->void:
	var point:Vector2=p+rig.PREVIEW_OFFSET-Vector2(0,6.*sin(t*1.8))
	var hue:=FROST if rig.task.choice==0 else GOLD
	Ink._halo(c,point,hue,19.)
	Ink._icon(c,"A020" if rig.task.choice==0 else "O006",point,22.,sin(t*6.)*.09)
	for j in 3:
		var axis:=Vector2.from_angle(TAU*j/3.+t*2.)
		Ink._spark(c,point+axis*(14.+sin(t*5.)),hue)


static func foreground(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var actor:Vector2=d.actor-cam
	var kiln:Vector2=rig.anchor-cam
	var task:Dictionary=rig.task
	if d.actor.distance_to(rig.anchor)>390.:return
	for i in [task.variant,1-task.variant]:
		if rig.opened(i) and rig.level(i)>=rig.length_px(i):continue
		var wall:Vector2=rig.obstruction(d,i)
		if rig.opened(i) and not wall.is_finite():continue
		var turn:Vector2=rig.elbow(i)
		var target:Vector2=wall if wall.is_finite() else rig.head(i)
		var hue:=HEAT if i==rig.HOT else FROST
		if absf(actor.y-(turn.y-cam.y))>15.:
			if absf(d.actor.x-turn.x)>14.:turn.y=d.actor.y
			target=turn
		if d.actor.distance_to(target)>13.:
			_arrow(c,actor,d.actor.direction_to(target),hue,t)
		if wall.is_finite() and d.surveyed(d.tile_at(wall)) and d.actor.distance_to(wall)<72.:
			Ink._spark(c,wall-cam-Vector2.RIGHT*8*signi(rig.span(i)),hue)
		return
	if actor.distance_to(kiln)>38.:
		var dest:=kiln
		if absf(actor.x-kiln.x)>8.:dest.y=actor.y
		_arrow(c,actor,actor.direction_to(dest),GOLD,t)


static func instruments(rig,d,c:CanvasItem,kiln:Vector2,t:float)->void:
	var actor:Vector2=d.actor-d.view.cam
	var task:Dictionary=rig.task
	var dial:Vector2=kiln+rig.DIAL_OFFSET
	var above:Vector2=kiln+rig.PREVIEW_OFFSET
	var cooling:float=task.flow/rig.DOUSE
	var hue:=BRASS.lerp(CREAM,task.heat).lerp(GLAZE,cooling)
	for side:int in [-1,1]:
		var end:=kiln+Vector2(side*32,-24)
		var origin:=kiln+Vector2(side*13,1)
		var middle:=end+Vector2(0,14)
		c.draw_line(origin,middle,Color(GOLD,.55),.65)
		c.draw_line(middle,end,Color(GOLD,.55),.65)
		Ink._dot(c,middle,Vector2(2,2),GOLD)
	_dial(rig,c,dial,t)
	Ink._halo(c,above,hue,14.)
	_piece(c,above,t,task.shape,hue)
	if task.flow>0.:
		for i in 9:
			var phase:=fposmod(i*.17+cooling*1.55,1.)
			var mote:=above+Vector2((i%2*2-1)*(6+phase*6.),4-phase*19)
			c.draw_circle(mote,.8+phase*2.,Color(FROST,(1.-phase)*.65))
	elif rig.feeding(d):
		for i in 7:
			var phase:=fposmod(i*.51+t*1.5,1.)
			var ember:=above+Vector2((i%2*2-1)*(8+sin(i+t*4)*2),4-phase*17)
			Ink._dot(c,ember,Vector2(1,2),Color(HEAT,1.-phase))
	elif rig.workable() and absf(task.shape)>=1.:
		Ink._spark(c,above+Vector2(11,-2+sin(t*4.)),FROST)
	elif task.variant and task.heat<rig.MIN_HEAT:
		_arrow(c,actor,d.actor.direction_to(rig.plate()),HEAT,t)
