extends RefCounted
## Two layers on the cave canvas. Plants and rays stay behind the chef.
## Only the small guide and the charging horn pass above the hose.
const Ink=preload("res://game/world/depth_event_art.gd")
const NIGHT:=Color("111831")
const ICE:=Color("72e8ff")
const SUN:=Color("ffbc5d")
const FROST:=Color("fff6de")
const MOSS:=Color("47af85")
const LILAC:=Color("dd91ff")
const NECTAR:=Color("9df88e")


static func _seeds(c:CanvasItem,p:Vector2,hue:Color,t:float,n:int)->void:
	for k in n:
		var cycle:=fposmod(t*.37+k*.618,1.)
		var pos:=p+Vector2(sin(k*5.6+t*2.+cycle)*12,6.-cycle*24)
		Ink._dot(c,pos,Vector2.ONE,Color(hue,sin(cycle*PI)))
		if cycle>.48 and cycle<.58:Ink._spark(c,pos,hue)


static func _leaves(c:CanvasItem,p:Vector2,hue:Color,t:float)->void:
	for s:int in [-1,1]:
		var a:=p+Vector2(s*2,7)
		for j in 4:
			var b:=a+Vector2(s*(2.7+cos(j+t)*.5),-j*1.4+.6)
			c.draw_line(a,b,NIGHT,2.4)
			c.draw_line(a.round(),b.round(),MOSS.darkened(.34-.06*j),1.)
			if j in [1,2]:
				var tip:=b+Vector2(s*3,-2-j)
				c.draw_line(b,tip,NIGHT,3.1)
				c.draw_line(b,tip,MOSS,1.8)
				Ink._dot(c,tip,Vector2(2,1),hue)
			a=b
		Ink._dot(c,a,Vector2(1.5,2),hue)


static func _mark(rig,d,c:CanvasItem,p:Vector2,cam:Vector2,hue:Color)->bool:
	if not Ink.WINDOW.has_point(p-cam):return false
	if rig.seen(d,p):return true
	# A buried node has just a few flecks on the face of surveyed rock.
	var cell:Vector2i=d.tile_at(p)
	if d.surveyed(cell) and d.cave.solid(cell.x,cell.y):
		for k in 4:
			Ink._dot(c,p-cam+Vector2(-4+k*2,1+(k%2)-k),Vector2(2,1),hue.darkened(.12*k))
	return false


static func _glint(c:CanvasItem,p:Vector2,hue:Color,t:float)->void:
	Ink._halo(c,p,hue,6.+sin(t*3.))
	c.draw_circle(p,3.55,NIGHT)
	c.draw_circle(p,2.85,hue.darkened(.28))
	c.draw_circle(p-Vector2(.2,.5),2.25,hue)
	Ink._dot(c,p-Vector2(.6,1),Vector2(2,1),FROST)


static func _light(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var hue:Color=rig.color()
	for leg in range(1,rig.task.stage):
		var a:Vector2=rig.corner(leg)
		var b:Vector2=rig.corner((leg+1)%4)
		var obstacle:Vector2=rig.blocker(d,leg)
		var axis:=a.direction_to(b)
		if obstacle.is_finite():b=obstacle-axis*10.
		var length:=a.distance_to(b)
		for i in range(0,ceili(length),10):
			var pos:=a+axis*i
			if not Ink.WINDOW.has_point(pos-cam) or not rig.seen(d,pos+axis*5):continue
			var tail:=pos-cam+axis*10
			c.draw_line(pos-cam,tail,Color(hue,.09),5.)
			c.draw_line(pos-cam,tail,Color(hue,.42),1.65)
			c.draw_line(pos-cam,tail,Color(hue,.9),.68)
			var slide:=fposmod(46*t-i,30.)
			if slide<10.:
				var point:=pos-cam+axis*slide
				Ink._dot(c,point,Vector2.ONE+axis.abs()*3,FROST)
				Ink._dot(c,point+axis.orthogonal()*sin(t*6+i)*2.,Vector2.ONE,hue)
		if obstacle.is_finite():
			if rig.seen(d,b-axis*2.):
				Ink._spark(c,b-cam,hue)
				_seeds(c,b-cam,hue,t,3)
			break


static func _pearl(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var hue:Color=rig.color()
	var stage:int=rig.task.get("stage",0)
	if stage in [2,3,4]:_light(rig,d,c,cam,t)
	if rig.task.get("struck",false):
		var root:Vector2=rig.corner(3)
		var tip:Vector2=rig.corner(1)
		var span:=root.distance_to(tip)+20.
		var side:=root.direction_to(tip)
		for i in range(0,ceili(span),6):
			var a:=root+side*(i-10)
			if not rig.seen(d,a):continue
			var p:Vector2=(a-cam+Vector2(0,10)).round()
			var v:=1.+roundf(sin(i*.91+t*2.))
			c.draw_line(p+Vector2(0,2),p+side*6.+Vector2(0,2),Color("204342"),4)
			c.draw_line(p,p+side*6.,Color("a7ce68") if i%12 else NECTAR,2)
			c.draw_line(p+Vector2(0,2),p+side*5.+Vector2(0,5.+v),Color("518556"),2)
			if i%18==0:Ink._dot(c,p+Vector2(0,v+4),Vector2(2,2),SUN)
	for i in (4 if stage in [1,2,3,4] else 1):
		var point:Vector2=rig.corner(i)
		var tint:Color=(SUN if rig.task.warm else ICE) if i==2 else hue
		if not _mark(rig,d,c,point,cam,tint):continue
		var p:Vector2=(point-cam).round()
		var drift:=sin(t*2.3+i)
		Ink._halo(c,p,tint,18.+2.*drift)
		_leaves(c,p,tint,t+i)
		if i==0:
			Ink._icon(c,"K006",p-Vector2(0,2+drift),23.,drift*.037)
			if stage>=4:_glint(c,p-Vector2(0,4.+drift),hue,t)
		elif i==1:
			Ink._icon(c,"C030",p-Vector2(0,1),22.,drift*.04)
			_glint(c,p-Vector2(0,6.+drift*1.7),hue,t)
		elif i==2:
			Ink._icon(c,"C048",p,24.,drift*.054)
			_glint(c,p-Vector2(0,5.+drift),tint,t)
			if stage==2:
				for s:int in [-1,1]:
					var edge:=t*2.+(PI if s<0 else 0.)
					c.draw_arc(p,13.,edge,edge+1.3,10,tint,.85)
		else:
			Ink._icon(c,"C042",p,22.,drift*.035)
			_glint(c,p-Vector2(0,4.+drift),hue,t)
		_seeds(c,p,tint,t+i,4)


static func _hunt(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var stage:int=rig.task.get("stage",0)
	for i in (4 if stage in [1,2,3,4] else 1):
		var point:Vector2=rig.corner(i)
		var tint:=NECTAR if i==1 else (SUN if i==3 else LILAC)
		if not _mark(rig,d,c,point,cam,tint):continue
		var p:Vector2=(point-cam).round()
		var drift:=sin(t*(2.+i*.32))
		Ink._halo(c,p,tint,18.+2.*drift)
		_leaves(c,p,tint,t+i)
		if i==0:
			Ink._icon(c,"C017",p-Vector2(0,1),24.,drift*.046)
		elif i==1:
			Ink._icon(c,"C037",p-Vector2(0,1+drift),20.,drift*.052)
		elif i==2:
			# Amber stays in the hollow even while the predator strikes.
			Ink._icon(c,"O008",p-Vector2(0,1),17.,drift*.055)
		elif not rig.task.struck:
			Ink._icon(c,"C031",p-Vector2(0,1),29.+drift,drift*.052)
			for k in 3:
				var glint:=p+Vector2.from_angle(t*1.8+k*TAU/3)*12.
				Ink._dot(c,glint,Vector2(1.6,1.6),SUN)
		else:
			Ink._icon(c,"D075",p-Vector2(0,1.+drift),17.)
			if rig.task.tint:
				Ink._icon(c,"C075",p-Vector2(0,11.+drift),20.,drift*.08,.76+.23*sin(t*26))
		_seeds(c,p,tint,t+i,6)
	if stage==5 and rig.seen(d,rig.corner(3)):
		var pod:Vector2=rig.corner(3)-cam
		_leaves(c,pod,NECTAR,t)
		if rig.task.tint:
			var moth:=pod+Vector2(cos(t*2)*15,sin(t*4)*5-6)
			if rig.seen(d,moth+cam):
				Ink._halo(c,moth,NECTAR,13.)
				Ink._icon(c,"C075",moth,18.,sin(t)*.13,.7+.29*sin(t*26))
		else:
			Ink._icon(c,"D075",pod,10.)
			_seeds(c,pod,LILAC,t,3)
	if stage<2 or stage>4 or (stage==4 and not rig.task.phase):return
	var insect:Vector2=rig.beetle()
	if not rig.seen(d,insect):return
	var at:Vector2=insect-cam
	var rush:bool=rig.task.phase==2
	var axis:Vector2=insect.direction_to(rig.aim_point() if rush else rig.corner(3))
	if not rush:at+=Vector2(sin(t*6.),-4.+sin(t*4.)*2)
	Ink._halo(c,at,LILAC,20.)
	if rig.task.phase==1:
		var goal:Vector2=rig.aim_point()
		var fill:float=1.-rig.task.wind/rig.TELL
		for n in range(0,ceili(insect.distance_to(goal)),6):
			var a:=insect+insect.direction_to(goal)*n
			if rig.seen(d,a):c.draw_line(a-cam,a-cam+insect.direction_to(goal)*4,Color(LILAC,.56+fill*.42),1.+fill)
		if rig.seen(d,goal):c.draw_arc(goal-cam,10.,-PI*.5,TAU*fill-PI*.5,24,LILAC,1.5)
		c.draw_arc(at,15.,-PI*.5,TAU*fill-PI*.5,32,SUN,1.)
	for side:int in [-1,1]:
		var normal:=axis.orthogonal()*side
		var horn:=at+axis*7+normal*4
		var tip:=horn+axis*5+normal*(1.+sin(t*18.))
		c.draw_line(horn,tip,NIGHT,2.)
		c.draw_line(horn,tip,SUN,1.)
		Ink._dot(c,tip,Vector2.ONE*1.5,FROST)
		var start:=at
		for k in range(1,6):
			var wing:=at-axis*(k*(5 if rush else 2))+axis.orthogonal()*(side*(5+sin(k+t*36)*3))
			c.draw_line(start,wing,Color(LILAC,.32),2.)
			c.draw_line(start,wing,FROST,.62)
			start=wing
	Ink._icon(c,"C012",at,25.,axis.angle()+PI*.5)


static func paint(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if rig.site.index==2:_pearl(rig,d,c,cam,t)
	else:_hunt(rig,d,c,cam,t)
	if not rig.active() and rig.task.is_empty() and rig.seen(d,rig.anchor):
		Ink._spark(c,rig.anchor-cam-Vector2(0,15+sin(t*3.)),rig.color())


static func foreground(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Vector2=d.actor-cam
	var stamp:Vector2=rig.marker()
	var tint:Color=rig.color()
	if rig.site.index==2:
		var block:Vector2=rig.light_stop(d)
		if block.is_finite():stamp=block
		if rig.task.stage>=2:_glint(c,p+Vector2(10*d.facing,-7.+sin(t*4.)),tint,t)
	elif rig.task.phase:return
	elif rig.task.stage==3 and rig.near(d,stamp):
		stamp=rig.corner(2)
		tint=SUN
	if rig.seen(d,stamp):
		var head:=stamp-cam-Vector2(0,17.+sin(t*4.)*1.6)
		for s:int in [-1,1]:
			c.draw_line(head,head+Vector2(3*s,-2.5),NIGHT,3.2)
			c.draw_line(head,head+Vector2(3*s,-2.5),tint,1.4)
	if stamp.distance_to(d.actor)<30.:return
	var axis:Vector2=d.actor.direction_to(stamp)
	var tip:=p+axis*(22.+sin(t*4.)*1.5)
	for s:int in [-1,1]:
		var tail:=tip-axis*5.+axis.orthogonal()*s*2.5
		c.draw_line(tip,tail,NIGHT,3.)
		c.draw_line(tip,tail,tint,1.5)
	Ink._dot(c,tip,Vector2.ONE,FROST)
