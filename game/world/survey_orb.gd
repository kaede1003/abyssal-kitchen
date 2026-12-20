extends RefCounted
## The survey orb is a light on the tether layer, behind the pilot and
## beneath the exploration mask. Its position never changes fog discovery.
const SHELL:=Color("10182d")
const BRASS:=Color("d27b36")
const GOLD:=Color("ffca65")
const AQUA:=Color("5ae8de")
const RIM:=Color("e5ffed")
const RADIUS:=Vector2(4.,4.)
var active:=false
var position:=Vector2.ZERO
var axis:=Vector2.RIGHT
var rank:=0
var clock:=0.
var light:=preload("res://game/world/survey_light.gd").new()


static func fits(d,p:Vector2)->bool:
	var lo:Vector2i=d.tile_at(p-RADIUS)
	var hi:Vector2i=d.tile_at(p+RADIUS)
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			if d.cave.solid(x,y):return false
	return d.rope.clear(d.actor,p,Vector2.ONE*1.5)


func advance(d,dt:float)->void:
	if not "field_kit" in d or not d.field_kit or d.field_kit.lamp<=0 or d.depth<=0 or d.recovering or not d.combat_tuning.is_empty():
		active=false
		return
	var moving:bool=Game.settings.get("motion",true)
	clock=d.elapsed if moving else 0.
	rank=d.field_kit.lamp
	var side:=1. if d.facing>=0 else -1.
	if d._cursor_valid:
		var delta:float=d.pointer().x-d.actor.x
		if absf(delta)>2.:side=signf(delta)
	# Smooth only the carrier. The lens pivots in the actual cursor
	# direction on this same frame, even while crossing shoulders.
	var bob:=1.2*sin(3.7*clock)+.38*sin(7.4*clock)
	var target:=Vector2(-side*16.,-15.+bob)
	var track:bool=active and moving and position.distance_squared_to(d.actor)<45.*45.
	if track:
		target-=Vector2(d.vel*.043).limit_length(4.4)
		var offset:Vector2=(position-d.actor).lerp(target,1.-exp(-dt*11.))
		offset.y=minf(offset.y,-14.-8.*(1.-smoothstep(0.,15.,absf(offset.x)))+bob)
		target=offset.limit_length(25.)
	# Move to an open side of a low passage. In a single-cell pocket
	# the orb docks behind the backpack, never inside the rock.
	var picked:=false
	var low:=Vector2(target.x,lerpf(.5,-6.25,smoothstep(8.,15.,absf(target.x))))
	for shift:Vector2 in [target,low,Vector2(target.x,.6),Vector2(0.,-21.),Vector2(side*16.,-15.),Vector2(side*16.,-4.),Vector2(-side*5.,0.),Vector2.ZERO]:
		var point:Vector2=d.actor+shift
		if fits(d,point):
			position=point
			picked=true
			break
	active=picked
	if active:aim_at(d)


func reach()->float:
	return 32.+21.*rank


func aim_at(d)->void:
	# The recorded cursor uses the same logical pixels and camera as
	# pointer(). A keyboard or older tape without a mouse keeps tool aim.
	var look:Vector2=d.aim.normalized()
	var side:=1. if d.facing>=0 else -1.
	if look.is_zero_approx() or (d.drill_cell==d.NONE and d.strike_cooldown<=0. and look.x*side<=.01):
		look=Vector2(side,-.035).normalized()
	var target:Vector2=d.pointer() if d._cursor_valid else d.actor+look*reach()
	axis=position.direction_to(target)
	if axis.is_zero_approx():axis=look


func ray_tip(d,ray:Vector2)->Vector2:
	# Boundary traversal matches the fragment pass, including the two
	# neighbouring cells at a sealed diagonal. Never step over a sliver.
	if ray.is_zero_approx():return position
	var dir:=ray.normalized()
	var cell:Vector2i=d.tile_at(position)
	var step:=Vector2i(signf(dir.x),signf(dir.y))
	var gap:=Vector2(20./maxf(absf(dir.x),.000001),20./maxf(absf(dir.y),.000001))
	var start:=position-Vector2(cell*20)
	var edge:=Vector2(start.x if step.x<0 else 20.-start.x,start.y if step.y<0 else 20.-start.y)*gap/20.
	for j in 11:
		var next:=minf(edge.x,edge.y)
		if next>=reach():break
		if absf(edge.x-edge.y)<.0001:
			if d.cave.solid(cell.x+step.x,cell.y) and d.cave.solid(cell.x,cell.y+step.y):return position+dir*next
			cell+=step
			edge+=gap
		elif edge.x<edge.y:
			cell.x+=step.x
			edge.x+=gap.x
		else:
			cell.y+=step.y
			edge.y+=gap.y
		if d.cave.solid(cell.x,cell.y):return position+dir*next
	return position+dir*reach()


func draw(c:CanvasItem,_d,cam:Vector2)->void:
	if not active:return
	var p:=position-cam
	if not Rect2(-110,-110,700,490).has_point(p):return
	# Native output pixels. The opposing brass plates float around a dark
	# gimbal. The small convex lens tracks the direction of the light.
	c.draw_set_transform((p*3.).round()/3.,0.,Vector2.ONE/3.)
	var side:=1. if axis.x>=0. else -1.
	var shift:=Vector2(side,0.)
	var lens:=(axis*4.).round()
	var fin:=Vector2(-side*10.,-2.)
	for i in [-1.,1.]:
		var vent:=fin+Vector2(0,i*4)
		c.draw_line(vent+shift*3.,vent-shift*3.+Vector2.UP*2.,SHELL,4.)
		c.draw_line(vent+shift*2.,vent-shift*2.+Vector2.UP*2.,GOLD,1.5)
	var fuel:=sin(clock*11.)*1.7
	c.draw_rect(Rect2(-4,8,8,5),SHELL)
	c.draw_rect(Rect2(-3,10,6,2),Color("59878f"))
	c.draw_rect(Rect2(-2,12,4,1),RIM)
	c.draw_line(Vector2(0,13),Vector2(0,16+fuel),Color(AQUA,.82),2.)
	c.draw_circle(Vector2.ZERO,11.,SHELL)
	c.draw_circle(Vector2.ZERO,9.6,Color("955030"))
	c.draw_circle(Vector2(0,-1),8.9,BRASS)
	c.draw_arc(Vector2.ZERO,8.75,-2.74,-.44,14,GOLD,2.6)
	c.draw_arc(Vector2.ZERO,9.,-2.56,-1.85,6,Color("fff0b1"),1.45)
	c.draw_arc(Vector2.ZERO,8.6,.58,2.54,12,Color("573743"),2.3)
	c.draw_circle(lens,7.6,SHELL)
	c.draw_circle(lens,6.35,Color("618192"))
	c.draw_circle(lens,5.3,Color("092338"))
	c.draw_circle(lens+axis,3.9,Color("107478"))
	c.draw_circle(lens+axis,2.7,AQUA)
	c.draw_circle(lens+axis+Vector2(-.5,-1),1.45,RIM)
	c.draw_line(lens+Vector2(-3,-3),lens+Vector2(-1,-4),RIM,1.)
	c.draw_rect(Rect2(-shift*7.+Vector2(-1,-1),Vector2(2,2)),Color("ffdf96"))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
