extends RefCounted
## The survey orb is a light on the tether layer, behind the pilot and
## beneath the exploration mask. Its position never changes fog discovery.
const Atlas=preload("res://game/world/cavern_atlas.gd")
const SHELL:=Color("10182d")
const BRASS:=Color("d27b36")
const GOLD:=Color("ffca65")
const AQUA:=Color("5ae8de")
const RIM:=Color("e5ffed")
const BEAM:=Color("ffe7ad")
const RADIUS:=Vector2(4.,4.)
var active:=false
var position:=Vector2.ZERO
var axis:=Vector2.RIGHT
var rank:=0
var clock:=0.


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
	var look:Vector2=d.aim.normalized()
	var working:bool=d.drill_cell!=d.NONE or d.strike_cooldown>0.
	if look.is_zero_approx() or look.x*side<-.02 or (not working and absf(look.x)<.16):
		look=Vector2(side,-.035).normalized()
	# Carry a little momentum, but never sweep through the visor when
	# changing shoulders. Aim through the same point as the equipped tool.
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
	var aim:=position.direction_to(d.actor+look*(39.+21.*rank))
	axis=Vector2.from_angle(lerp_angle(axis.angle(),aim.angle(),1.-exp(-dt*19.))) if track else aim


func ray_tip(d,ray:Vector2)->Vector2:
	var length:=32.+21.*rank
	# All rays originate in free space. Stop at the first opaque face,
	# including a one-tile overhang between the orb and the crosshair.
	var step:=1.5
	var reach:=step
	while reach<=length:
		var cell:Vector2i=d.tile_at(position+ray*reach)
		if d.cave.solid(cell.x,cell.y):return position+ray*(reach-step)
		reach+=step
	return position+ray*length


func draw(c:CanvasItem,d,cam:Vector2)->void:
	if not active:return
	var p:=position-cam
	if not Rect2(-110,-110,700,490).has_point(p):return
	var prev:=p
	var prev_color:=Color(BEAM,0)
	for i in 19:
		var angle:=(i-9.)/9.
		var point:=ray_tip(d,axis.rotated(angle*.258))-cam
		var strength:=.18*pow(1.-absf(angle),.75)
		var color:=Color(BEAM,strength)
		if i and absf((prev-p).cross(point-p))>.001:
			# Feather both edges and fade the far end behind the helmet.
			c.draw_polygon(PackedVector2Array([p,prev,point]),PackedColorArray([color,Color(prev_color,.12*prev_color.a),Color(color,.12*color.a)]))
		prev=point
		prev_color=color
	if Atlas.halo:
		c.draw_texture_rect(Atlas.halo,Rect2(p-Vector2.ONE*13.,Vector2.ONE*26.),false,Color(AQUA,.24))
	# Native output pixels. The opposing brass plates float around a dark
	# gimbal. The small convex lens tracks the direction of the light.
	c.draw_set_transform((p*3.).round()/3.,0.,Vector2.ONE/3.)
	var side:=signf(axis.x)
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
