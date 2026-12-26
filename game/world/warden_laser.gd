extends RefCounted
## Vertical casts use the normal warden clock. Each visible shaft starts
## in the connected air above a locked point. Its collision shape is the
## opaque part of the shaft, never the corona, foot sparks or afterglow.
const Voice=preload("res://game/world/warden_sound.gd")
const HOT:=Color("ff3c6d")
const COLD:=Color("39ccff")
const GILT:=Color("ffb13f")
const IRIS:=Color("ce7dff")
const LIGHT:=Color("fffde9")
const CALM:=Color("7bffdc")
const FOCUS:=.81
const COOL:=.33
const TILE:=20.


static func prepare(b,f,m:Dictionary)->bool:
	if b.no not in [13,16] or m.get("field_chasing",false):return false
	var field:=m.has("field_boss")
	if not field and (not m.has("gate_pool") or not m.has("hunt_form")):return false
	var turn:=int(m.round) if field else int(m.hunt_turn)+1
	# Take one even pursuit turn in eight. Claw combos, the bell's native
	# clock marks, projectile turns and district responses retain priority.
	if turn%8!=(4 if b.no==13 else 2):return false
	var target:Vector2=m.target
	if not f._visible(m.p,target):return false
	if not _post(b,f,m,target,0.,0):return false
	if not field:
		m.hunt_turn=turn
		m.hunt_move="zenith"
		m.hunt_ground="ceiling"
		m.hunt_path=[[m.p.x,m.p.y,0.]]
	m.laser=true
	m.duration=maxf(m.duration,1.04 if m.phase2 else 1.18)
	m.timer=m.duration
	if b.no==13:
		# The return pole crosses the first beam's wake on the opposite side.
		var side:=1. if target.x>m.p.x else -1.
		if turn%16>8:side*=-1.
		if not _post(b,f,m,target+Vector2(side*51.,0.),.34,1):
			side*=-1.
			_post(b,f,m,target+Vector2(side*51.,0.),.34,1)
		if m.phase2:_post(b,f,m,target-Vector2(side*51.,0.),.68,2)
	else:
		# A single bell, an answering pair and, below half health, a
		# final low toll exactly where the first one fell.
		for side in [-1,1]:
			_post(b,f,m,target+Vector2(side*61.,0.),.42,1)
		if m.phase2:_post(b,f,m,target,.88,2)
	return true


static func _post(b,f,m:Dictionary,at:Vector2,delay:float,beat:int)->bool:
	var d=f.dive
	var cell:Vector2i=d.tile_at(at)
	if d.cave.solid(cell.x,cell.y) or not f._visible(m.target,at):return false
	# March the exact tile boundaries. A two-pixel ray step can leave
	# the emitter a fraction of a pixel inside a ceiling after a jump.
	var top:=at-Vector2.DOWN*216.
	var end:=at+Vector2.DOWN*202.
	for row in range(cell.y-1,floori(top.y/TILE)-1,-1):
		if d.cave.solid(cell.x,row):
			top.y=minf(at.y,(row+1)*TILE+.05)
			break
	for row in range(cell.y+1,floori(end.y/TILE)+1):
		if d.cave.solid(cell.x,row):
			end.y=maxf(at.y,row*TILE-.05)
			break
	if end.y-top.y<16.:return false
	var r:=10. if b.no==13 else (13. if beat!=1 else 9.)
	b._cap(m,top,end,r,delay,"zenith")
	var lane:Dictionary=m.lanes.back()
	lane.beat=beat
	lane.live=.21 if b.no==13 else .25
	lane.lo=at.x-r
	lane.hi=at.x+r
	var area:=bounds(d,lane)
	lane.lo=area.position.x
	lane.hi=area.end.x
	lane.v=area.end.y
	m.window=maxf(m.window,delay+lane.live+COOL)
	return true


## The beam is less than two tiles wide. Check both adjacent columns as
## well as the centre, so even the bright outside edge stops at a wall.
static func bounds(d,lane:Dictionary)->Rect2:
	var x:=floori(lane.x/TILE)
	var lo:float=lane.lo
	var hi:float=lane.hi
	var end:float=lane.v
	for y in range(floori(lane.y/TILE),floori(end/TILE)+1):
		if d.cave.solid(x,y):
			end=maxf(lane.y,y*TILE-.05)
			break
		if lo<x*TILE and d.cave.solid(x-1,y):lo=x*TILE
		if hi>(x+1)*TILE and d.cave.solid(x+1,y):hi=(x+1)*TILE
	return Rect2(lo,lane.y,hi-lo,end-lane.y)


static func clock(m:Dictionary,lane:Dictionary)->float:
	return (float(m.window) if m.state=="strike" else 0.)-m.timer-lane.delay


static func live(m:Dictionary,lane:Dictionary)->bool:
	if m.state!="strike" or m.brace:return false
	var age:=clock(m,lane)
	return age>=0. and age<lane.live


static func hue(no:int,lane:Dictionary)->Color:
	if no==13:return HOT if lane.beat==1 else COLD
	return IRIS if lane.beat==1 else GILT


static func advance(b,f,m:Dictionary)->void:
	if m.state!="strike" or m.get("field_chasing",false):return
	var d=f.dive
	for i in m.lanes.size():
		var lane:Dictionary=m.lanes[i]
		var age:=clock(m,lane)
		if age<0.:continue
		var first:=not bool(m.fired&(1<<i))
		m.fired|=1<<i
		if not live(m,lane):continue
		var area:=bounds(d,lane)
		# A new platform can arrest this shot. Even if that platform
		# breaks a moment later, never extend an already fired column.
		lane.v=area.end.y
		lane.lo=area.position.x
		lane.hi=area.end.x
		if not area.has_area():continue
		var foot:=Vector2(lane.x,area.end.y)
		if first:
			Voice.play(b.no,"attack",foot,d.actor,0. if lane.beat!=1 else -2.,"volley")
			if _ground(d,foot) and Game.settings.get("motion",true):
				d.view.quake(2.35 if lane.beat!=1 else 1.5)
				d.view.burst(foot,hue(b.no,lane),11,73.)
		if m.grazed or not area.has_point(d.actor):continue
		var point:=Vector2(lane.x,d.actor.y)
		if f._visible(point,d.actor):b.contact(f,m,Vector2(lane.x,lane.y))


static func _ground(d,foot:Vector2)->bool:
	var cell:Vector2i=d.tile_at(foot+Vector2.DOWN*2.3)
	return d.cave.solid(cell.x,cell.y)


static func _star(c:CanvasItem,point:Vector2,size:float,tint:Color,alpha:float,turn:float)->void:
	if size<.5 or alpha<.02:return
	var beam:=Vector2.from_angle(turn)
	for i in 4:
		var ray:=beam.rotated(i*PI*.5)
		var side:=ray.orthogonal()*.19
		var reach:=size*(1. if i%2==0 else .64)
		c.draw_colored_polygon(PackedVector2Array([point-side*size,point+ray*reach,point+side*size]),Color(tint,alpha))
	c.draw_circle(point,size*.15,Color(LIGHT,alpha))


static func _thin(stage,c:CanvasItem,a:Vector2,b:Vector2,amount:float,tint:Color,
		no:int,moving:bool)->void:
	# The very first photons travel down before the filament stabilises.
	# The cut from this narrow thread to the solid core is a simulation
	# boundary. There are no target circles, arrows or secondary guides.
	var tip:=a.lerp(b,smoothstep(0.,.26,amount))
	var power:=smoothstep(.0,.23,amount)
	var clock_phase:=amount if moving else .56
	var spark:=a.lerp(tip,fposmod(clock_phase*2.17,.99))
	if tip.y<=a.y+.25:return
	stage.halo(c,a,11.+7.*amount,tint,.37+.37*amount)
	c.draw_line(a,tip,Color(tint,.15*power),4.2)
	c.draw_line(a,tip,Color(tint,.94*power),.93+.83*amount)
	c.draw_line(a,tip,Color(LIGHT,.79*power),.46+.27*amount)
	stage.halo(c,spark,7.,tint,.64*power)
	_star(c,a,3.+5.*amount,LIGHT,power,clock_phase*1.82)
	if not moving:return
	for i in 10:
		var u:=fposmod(amount*1.3+i*.477,1.)
		var at:=a.lerp(tip,u)
		var phase:=u*TAU*1.6+i*1.47
		at.x+=cos(phase)*(8.-amount*6.)*(1.-u)
		var col:=Color(LIGHT if i%3==1 else tint,power*(1.-u)*.92)
		if no==13:
			c.draw_line(at,at+Vector2(-cos(phase)*1.6,3.),col,1.)
		else:
			stage.dot(c,at,.63+u*.31,col)


const TEX_LASER_CORE := "res://game/art/v38/vfx/laser_core.png"
const TEX_SHOCK_RING := "res://game/art/v38/vfx/shockwave_ring.png"


static func _core(stage,c:CanvasItem,box:Rect2,tint:Color,no:int,age:float,moving:bool)->void:
	var x:=box.get_center().x
	var r:=box.size.x*.5
	var a:=Vector2(x,box.position.y)
	var b:=Vector2(x,box.end.y)
	var t:=age if moving else .09
	# White centre, coloured mantle and a diffuse halo. The solid
	# rectangle is *exactly* the intersection tested by advance().
	var beam_tex:Texture2D=stage.tex(TEX_LASER_CORE)
	if beam_tex!=null:
		var glow_w:=box.size.x*(2.15+0.12*sin(t*32.0))
		var outer_rect:=Rect2(x-glow_w*0.5,box.position.y,glow_w,box.size.y)
		c.draw_texture_rect(beam_tex,outer_rect,false,Color(tint.lerp(LIGHT,.18),.88))
		var inner_rect:=Rect2(x-box.size.x*0.56,box.position.y,box.size.x*1.12,box.size.y)
		c.draw_texture_rect(beam_tex,inner_rect,false,Color(tint.lerp(LIGHT,.72),.96))
	else:
		c.draw_rect(box,Color(tint,.74))
		for level in 4:
			var width:=r*(2.66-.75*level)
			c.draw_line(a,b,Color(tint.lerp(LIGHT,.33*level),[.14,.35,.64,.98][level]),width)
	var hot:=Color(LIGHT,.8)
	for s:float in [-1.,1.]:
		c.draw_line(a+Vector2(r*s,0),b+Vector2(r*s,0),Color(LIGHT,.81),.82)
		var points:=PackedVector2Array()
		var pieces:=maxi(6,ceili(box.size.y/7.))
		for i in pieces+1:
			var u:=i/float(pieces)
			var z:=a.lerp(b,u)
			if no==13:
				z.x+=s*r*(.71+.32*sin(i*9.17+floorf(t*29.)*1.77+s))
			else:
				z.x+=s*r*(.59+.39*cos(u*TAU*2.63-t*18.))
			points.append(z)
		c.draw_polyline(points,Color(tint.lightened(.35),.94),2.1)
		c.draw_polyline(points,hot,.8)
	for i in 7:
		var u:=fposmod(i*.272+t*2.83,1.)
		var at:=a.lerp(b,u)
		at.x+=sin(i*7.5+t*18.)*r*.74
		if no==13:
			c.draw_line(at,at.lerp(b,.082),Color(LIGHT,.84),1.51)
		else:
			_star(c,at,2.+2.1*absf(sin(i*2.09)),LIGHT,.97,t*2.+i*.73)


static func _flare(stage,c:CanvasItem,foot:Vector2,r:float,tint:Color,age:float,
		alpha:float,no:int,moving:bool)->void:
	var flash:=1.-smoothstep(.0,.155,age)
	var span:=r*(1.14+.71*flash)
	stage.halo(c,foot,span*2.61,tint,alpha*.82)
	stage.draw_sprite(c,TEX_SHOCK_RING,foot,Vector2(span*2.8,span*0.95),0.0,Color(tint.lerp(LIGHT,.42),alpha*.88))
	c.draw_line(foot-Vector2(span,0.),foot+Vector2(span,0.),Color(tint,alpha*.64),3.)
	_star(c,foot,span,LIGHT,alpha,.0)
	if not moving:return
	for i in 13:
		var axis:=Vector2.from_angle(-PI+.19+i*(PI-.38)/12.)
		var speed:=.55+.45*absf(sin(i*34.7))
		var end:=foot+axis*(4.+age*128.*speed)+Vector2.DOWN*192.*age*age
		if end.y>=foot.y:continue
		var tail:=end-axis*(1.+speed*5.*alpha)
		c.draw_line(tail,end,Color(tint,alpha),2.1*speed)
		c.draw_line(end.lerp(tail,.66),end,Color(LIGHT,alpha),.94)
		if no==16 and i%3==1:
			_star(c,end,3.3*alpha,tint,alpha,i*.54+age*2.)


static func paint(stage,c:CanvasItem,b,f,m:Dictionary,cam:Vector2)->void:
	# Never render thin warning laser guide lines during charge/pre-ignition;
	# express anticipation through the boss's Live2D skeletal wind-up pose.
	if m.state!="strike" or m.get("field_chasing",false):return
	var motion:bool=Game.settings.get("motion",true)
	for lane in m.lanes:
		var age:=clock(m,lane)
		if age<0. or age>=lane.live+COOL:continue
		var area:=bounds(f.dive,lane)
		if not area.has_area():continue
		var a:=Vector2(lane.x,area.position.y)-cam
		var btm:=Vector2(lane.x,area.end.y)-cam
		var tint:=CALM if m.brace else hue(b.no,lane)
		if m.brace:
			if age<.18:c.draw_line(a,btm,Color(CALM,1.-age/.18),1.1)
			continue
		var cool:=clampf((age-lane.live)/COOL,0.,1.)
		var alpha:=1.-smoothstep(.0,1.,cool)
		if live(m,lane):
			var local:=Rect2(area.position-cam,area.size)
			stage.halo(c,a,34.,tint,.77)
			stage.draw_sprite(c,TEX_SHOCK_RING,a,Vector2(lane.r*3.0,lane.r*1.1),0.0,Color(tint.lerp(LIGHT,.5),0.82))
			_core(stage,c,local,tint,b.no,age,motion)
			_star(c,a,12.,LIGHT,.95,age*1.25 if motion else .2)
		else:
			# Only a fine, broken trail remains after damage has stopped.
			var tail:=a.lerp(btm,cool*.86)
			c.draw_line(tail,btm,Color(tint,alpha*.52),1.61)
			if motion:
				for j in 12:
					var p:=a.lerp(btm,fposmod(j*.172+cool*.24,1.))
					p.x+=cos(j*2.1)*(3.+cool*15.)
					stage.dot(c,p,.78,Color(tint,alpha*.87))
		if _ground(f.dive,Vector2(lane.x,area.end.y)):
			_flare(stage,c,btm,lane.r,tint,age,alpha,b.no,motion)
