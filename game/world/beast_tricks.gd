extends RefCounted
## Ground shock, sound wave, and molten projectiles share a moving, finite
## contact point. The player can change the terrain after seeing the tell.
## Only primitive values live in the enemy dictionary (save mid-flight).
const COLORS := {"echo":"79edff","slag":"ff9252","heave":"ffcb60","resin":"bcf367","pinch":"ff644b"}
const INK:=Color("20132e")
const LIT:=Color("fffbcc")

static func mark(f,m:Dictionary)->bool:
	if m.tier<1 or m.elite:return false
	m.cadence+=1
	if m.cadence%2==1 and m.kind!="golem":return false
	if m.cadence%2==0 and m.kind=="golem":return false
	var target:Vector2=f.dive.actor
	var start:Vector2=m.p
	var next:=""
	var telegraph:=.78
	match m.kind:
		"bat":
			if m.exposed>0:return false
			next="echo"
			target+=start.direction_to(target)*35
		"golem":
			if m.cracked:return false
			next="slag"
			telegraph=1.08
		"mole":
			if not m.ground:return false
			next="heave"
			telegraph=.89
			target=Vector2(target.x,start.y)
		"slime":
			if not m.ground:return false
			next="resin"
			target+=Vector2(f.dive.vel.x,0).limit_length(67)*.2
		"crab":
			if not m.ground or m.exposed>0:return false
			next="pinch"
			target=Vector2(target.x+9*m.facing,start.y)
			telegraph=.66
		_:return false
	var path:=target-start
	if path.length()<2:path=Vector2(m.facing*9,0)
	m.cast_x=start.x
	m.cast_y=start.y
	m.target=f._trace(start,path,path.length())
	if start.distance_to(m.target)<2:return false
	m.pattern=next
	m.duration=maxf(.42,telegraph/m.attack_speed)
	m.timer=m.duration
	m.step_hit=false
	m.vel=Vector2.ZERO
	m.round+=1
	Sound.fx("charge",clampf((start.x-f.dive.actor.x)/200,-1,1))
	return true


static func begin(f,m:Dictionary)->void:
	m.state="strike"
	m.duration={"echo":.48,"slag":.64,"heave":.56,"pinch":.31,"resin":1.15}[m.pattern]
	m.timer=m.duration
	m.step_hit=false
	m.vel=Vector2.ZERO
	f.dive.view.burst(m.p,Color(COLORS[m.pattern]),5,23)
	Sound.fx("blast" if m.pattern in ["slag","heave"] else "whoosh")


static func radius(m:Dictionary,t:float)->float:
	match m.pattern:
		"echo":return 5.0+12*t
		"heave":return 11.0 if t<.72 else 15.0
		"resin":return 5.0+18*smoothstep(.23,.64,t)
		"pinch":return 10.0
	return 6.25


static func _point(m:Dictionary,t:float)->Vector2:
	var a:=Vector2(m.cast_x,m.cast_y)
	var b:Vector2=m.target
	match m.pattern:
		"resin":return a.lerp(b,minf(1,t*4))
		"pinch":return a.lerp(b,sin(PI*t))
		"heave":return a.lerp(b,minf(1,t/.72))-Vector2(0,sin(PI*maxf(0,t-.72)/.28)*24)
	return a.lerp(b,t)


static func step(f,m:Dictionary,dt:float)->void:
	var d=f.dive
	var from:=clampf(1.0-m.timer/m.duration,0,1)
	m.timer=maxf(0,m.timer-dt)
	var to:=clampf(1.0-m.timer/m.duration,0,1)
	var old:=_point(m,from)
	var tip:=_point(m,to)
	var count:=maxi(1,ceili(tip.distance_to(old)/2.25))
	var blocked:=false
	for j in range(1,count+1):
		var q:=lerpf(from,to,float(j)/count)
		var spot:=_point(m,q)
		var tile:Vector2i=d.tile_at(spot)
		if d.cave.solid(tile.x,tile.y) or not f._visible(old,spot):
			blocked=true
			break
		if m.pattern=="heave" and q<.72 and not d.cave.solid(tile.x,tile.y+1):
			blocked=true
			break
		if m.pattern=="slag" and d.cave.fluid_at(spot) in ["water","swamp"]:
			d.view.bubbles(spot,d.cave.fluid_at(spot))
			Sound.fx("hiss")
			blocked=true
			break
		old=spot
		if not m.step_hit and d.actor.distance_to(spot)<=radius(m,q)+3 and f._visible(spot,d.actor):
			m.step_hit=true
			var harm:=roundf(f.STATS[m.kind][2]*f._difficulty*m.damage_scale)
			var before:float=d.hp
			d.hurt(harm,m.p,"遭遇"+str(f.STATS[m.kind][0]))
			if d.hp<before:
				match m.pattern:
					"pinch":d.vel.x=signf(m.p.x-d.actor.x)*121
					"heave":d.vel.y=-143.0
					"echo":d.vel=Vector2(m.p).direction_to(d.actor)*121
			if m.pattern=="slag":
				blocked=true
				break
	if m.pattern=="resin" and to>.25 and d.actor.distance_to(old)<radius(m,to) and f._visible(old,d.actor):
		d.vel.x*=exp(-dt*14)
	if not blocked and m.timer>0:return
	var shade:=Color(COLORS[m.pattern])
	d.view.burst(old,shade,8,48)
	if m.pattern in ["slag","heave"]:
		d.view.quake(1.55)
		if d.view.has_method("impact"):
			d.view.impact(old,Vector2.DOWN,"vent" if m.pattern=="slag" else "basalt",shade,1.44,.32,old-Vector2(13,0))
	m.state="idle"
	m.cool=maxf(.62,1.28/m.attack_speed)
	m.pullback=.31 if m.kind in ["crab","bat"] else .13
	m.flank=-int(m.flank)
	if m.pattern=="heave" and not m.step_hit:
		m.state="stun"
		m.stun=.47
	if m.pattern=="slag":m.heat=maxf(0,m.heat-.19)


static func paint(c:CanvasItem,m:Dictionary,cam:Vector2,t:float)->void:
	var a:=Vector2(m.cast_x,m.cast_y)-cam
	var b:Vector2=m.target-cam
	var q:=clampf(1-m.timer/m.duration,0,1)
	var color:=Color(COLORS[m.pattern])
	var dir:=a.direction_to(b)
	if m.state=="charge":
		var lock:=Color("ff6347")
		c.draw_line(a,b,Color(INK,.78),3.1)
		c.draw_dashed_line(a,b,lock,1.25,3.3)
		c.draw_line(a,a.lerp(b,q),LIT,.74)
		var end:=b-Vector2(0,24) if m.pattern=="heave" else b
		if m.pattern=="heave":c.draw_dashed_line(b,end,lock,1.3,3)
		c.draw_arc(end,radius(m,1),-.5*PI,TAU*q-.5*PI+.001,24,lock,1.3)
		if m.pattern=="pinch":c.draw_arc(m.p-cam,12,dir.angle()-.86,dir.angle()+.86,13,color,2.3)
		if m.pattern=="echo":
			for j in 3:c.draw_arc(a,2+fposmod(j*4+t*20,12),dir.angle()-.74,dir.angle()+.74,7,color,.88)
		c.draw_circle(a,2.3+q*2,color)
		return
	var pt:=_point(m,q)-cam
	var r:=radius(m,q)
	match m.pattern:
		"echo":
			for i in 3:
				c.draw_arc(pt-dir*i*4,r,dir.angle()-1.24,dir.angle()+1.24,11,Color(color,1-i*.27),1.75)
		"pinch":
			for k in [-1,1]:
				var side:Vector2=dir.orthogonal()*k
				c.draw_line(a+side*4,pt,color,2.3)
				c.draw_line(pt,pt+side*r-dir*4,LIT,1.23)
		"resin":
			c.draw_circle(pt,r,Color(color,.28))
			c.draw_arc(pt,r,0,TAU,28,color,1.23)
			for i in 7:
				var delta:=Vector2.from_angle(t+i*2.4)*(r-.75)*sin(t*3+i)
				c.draw_circle(pt+delta,1.4,LIT)
		"slag":
			c.draw_line(pt-dir*13,pt,Color(color,.44),7.6)
			c.draw_circle(pt,r,color)
			c.draw_circle(pt,r*.6,LIT)
		"heave":
			for i in 4:
				var tip:=pt-dir*i*3
				c.draw_line(tip+Vector2(0,6),tip-Vector2(i,9-i*2),color,3)
				c.draw_line(tip+Vector2(0,6),tip-Vector2(i,9-i*2),LIT,1)
