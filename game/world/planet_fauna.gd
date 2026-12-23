extends RefCounted
## Native behaviour on second-generation endless planets. The normal encounter
## ledger owns the slot and the standard creature snapshot owns combat state.
const Art=preload("res://game/field/life_art.gd")
const Shapes=preload("res://game/field/life_shapes.gd")
const KINDS:=["sun_tail","fruit_ape","skater"]
const NUM:={"sun_tail":25,"fruit_ape":39,"skater":78}
const SPECIES:={"sun_tail":"C025","fruit_ape":"C039","skater":"C078"}
const TITLE:={"sun_tail":"聚光灼线","fruit_ape":"抛射紫果","skater":"列队冰滑"}
const INFO:={
	"sun_tail":"金线定向后退至岩壁后方。火线被阻时，尾镜过热，受伤翻倍。",
	"fruit_ape":"弹起两颗紫果。躲开让果子撞碎，能额外拾取一份果乳。",
	"skater":"沿冰面依次冲刺，跳起或收绳避让。击退整队可回收足片。"
}
const TONES:={"sun_tail":Color("ffae47"),"fruit_ape":Color("ed83ff"),"skater":Color("72dcff")}
const SUN:=Color("fff8b2")
const MINT:=Color("87fff1")
const GRAVITY:=230.0
const LASER:=.55
const SLIDE:=166.0

static func native(s:Dictionary)->String:
	var plan:Dictionary=s.get("world",{}).get("continent",{})
	if plan.get("routes",0)!=2 or plan.get("story",false) or s.get("mode","")!="endless":return ""
	var i:=int(s.get("biome",-1))
	return KINDS[i] if i>=0 and i<KINDS.size() else ""

static func install(d,slot:Dictionary,kind:String)->void:
	var f=d.fauna
	for m in f.mobs:
		if m.kind==kind:return
	var p:=Vector2i(slot.x,slot.y)
	if d.cave.solid(p.x,p.y):p=d.tile_at(d._nearest_gap(p))
	var spawn:Array[Vector2i]=[p]
	# Each member is a real, independently targetable body. A narrower or
	# player-modified ledge can support a pair or just the last skater.
	if kind=="skater":
		var occupied:={}
		for other in Game.s.world.life.roster:
			occupied[Vector2i(other.x,other.y)]=true
		for other in f.mobs:occupied[d.tile_at(other.p)]=true
		for side in [-1,1]:
			for n in [1,2]:
				var q:=p+Vector2i(side*n,0)
				if not runway(d.cave,q) or occupied.has(q):break
				if d.cave.continental and d.cave.Habitats.zone_at(q.x,q.y,d.cave.seed_id,Game.s.climate)!=8:break
				if spawn.size()<3:spawn.append(q)
	for q in spawn:
		var m:Dictionary=f.add(kind,q)
		m.cool=.85
		m.round=0
		m.struck=false
		m.fruit=[]
		m.bonus=false
		m.pattern=kind
		m.anchor=0
		if kind=="sun_tail":
			for side:int in [-1,1]:
				if d.cave.solid(q.x+side,q.y):
					m.anchor=side
					break
			if m.anchor==0:m.anchor=2

static func runway(field,p:Vector2i)->bool:
	return field.tile(p.x,p.y)=="air" and field.solid(p.x,p.y+1) and not field.sites.pieces.has(p)

static func last(f,kind:String)->bool:
	for m in f.mobs:
		if m.kind==kind and m.hp>0:return false
	return true

static func _strike(f,m:Dictionary,point:Vector2)->void:
	if m.struck:return
	m.struck=true
	var stats:Array=f.STATS[m.kind]
	f.dive.hurt(roundi(float(stats[2])*f._difficulty*m.damage_scale),point,stats[0])

static func _finish(f,m:Dictionary,open:bool)->void:
	m.state="idle"
	m.cool=1.94 if m.kind!="skater" else 1.35
	m.vel=Vector2.ZERO
	if open:
		m.exposed=.93
		f.dive.view.ring(m.p,MINT,14,.28)
		f.dive.hud.float_text(m.p+Vector2.UP*15,"破绽",MINT)

static func _mark(f,m:Dictionary)->void:
	m.target=f.dive.actor
	m.facing=-1 if m.target.x<m.p.x else 1
	m.state="sight"
	m.duration=.88 if m.kind=="sun_tail" else .74
	if m.kind=="skater":
		var distance:float=absf(m.p.x-m.target.x)
		for q in f.mobs:
			if q.kind==m.kind and absf(q.p.x-m.target.x)<distance:m.duration+=.13
	m.timer=m.duration
	m.vel=Vector2.ZERO
	m.struck=false
	m.round+=1
	Sound.fx("charge")

static func _tail(m:Dictionary)->Vector2:
	return m.p+Vector2(-2*m.facing,-4)

static func _beam(f,m:Dictionary)->Vector2:
	var origin:=_tail(m)
	var axis:=origin.direction_to(m.target)
	var limit:=minf(152,origin.distance_to(m.target)+34)
	return f._trace(origin,axis,limit)

static func _beam_step(f,m:Dictionary)->void:
	var origin:=_tail(m)
	var end:=_beam(f,m)
	var d=f.dive
	var contact:=Geometry2D.get_closest_point_to_segment(d.actor,origin,end)
	if contact.distance_squared_to(d.actor)<=7*7 and f._visible(contact,d.actor):
		_strike(f,m,contact)
	elif not f._visible(origin,m.target):
		d.view.burst(end,TONES.sun_tail,6,36)
		_finish(f,m,true)
		return
	if m.timer<=0:_finish(f,m,not m.struck)

static func _launch(m:Dictionary,late:bool)->void:
	var p:Vector2=m.p+Vector2(-2*m.facing,-4)
	var flight:=.72 if late else .54
	var v:Vector2=(m.target-p)/flight-Vector2.DOWN*GRAVITY*(flight*.5)
	m.fruit.append({"x":p.x,"y":p.y,"vx":v.x,"vy":v.y,"left":1.35})
	Sound.fx("swing")

static func _clip(d,a:Vector2,b:Vector2)->Vector2:
	# Test the moving fruit itself even on sub-tile motion where neither
	# the actor's feet nor its rope have crossed a grid line.
	var start:=a
	var count:=maxi(1,ceili(a.distance_to(b)/1.25))
	for j in range(1,count+1):
		var q:=a.lerp(b,float(j)/count)
		for offset in [Vector2(-2,-2),Vector2(2,-2),Vector2(2,2),Vector2(-2,2)]:
			var tile:Vector2i=d.tile_at(q+offset)
			if d.cave.solid(tile.x,tile.y):return start
		start=q
	return b


static func _fruit_step(f,m:Dictionary,dt:float)->void:
	var d=f.dive
	for i in range(m.fruit.size()-1,-1,-1):
		var ball:Dictionary=m.fruit[i]
		var a:=Vector2(ball.x,ball.y)
		ball.vy+=GRAVITY*dt
		ball.left-=dt
		var b:=a+Vector2(ball.vx,ball.vy)*dt
		var edge:=_clip(d,a,b)
		var split:=not edge.is_equal_approx(b)
		var closest:=Geometry2D.get_closest_point_to_segment(d.actor,a,edge)
		var impact:bool=closest.distance_squared_to(d.actor)<9*9 and f._visible(closest,d.actor)
		if split or impact or ball.left<=0:
			m.fruit.remove_at(i)
			if split:
				var cell:Vector2i=d.tile_at(edge)
				if not m.bonus and not m.struck and edge.distance_to(m.p)>12 and d.cave.tile(cell.x,cell.y)=="air":
					m.bonus=true
					d._store(edge,"fruit",{"D039":1})
					d.view.ring(edge,TONES.fruit_ape,13,.34)
			elif impact:_strike(f,m,closest)
			d.view.burst(a,TONES.fruit_ape,8,46)
			Sound.fx("splash")
		else:
			ball.x=b.x
			ball.y=b.y

static func _slide(f,m:Dictionary,dt:float)->void:
	var start:Vector2=m.p
	var next:Vector2=start+Vector2.RIGHT*(m.facing*SLIDE*dt)
	var cell:Vector2i=f.dive.tile_at(next)
	var d=f.dive
	if m.timer<=0 or not f._free(next) or not runway(d.cave,cell):
		d.view.burst(start+Vector2.DOWN*6,TONES.skater,9,57)
		_finish(f,m,not m.struck)
		return
	var close:=Geometry2D.get_closest_point_to_segment(d.actor,start,next)
	if close.distance_squared_to(d.actor)<13*13 and f._visible(close,d.actor):
		_strike(f,m,close)
	m.p=next

static func _cling(f,m:Dictionary)->bool:
	if m.kind!="sun_tail":return false
	var p:Vector2i=f.dive.tile_at(m.p)
	var step:=Vector2i.UP if m.anchor==2 else Vector2i(m.anchor,0)
	return f.dive.cave.solid(p.x+step.x,p.y+step.y)

static func tick(f,m:Dictionary,dt:float,inside:bool)->void:
	var d=f.dive
	m.exposed=maxf(0,m.exposed-dt)
	if not m.fruit.is_empty() and not inside:_fruit_step(f,m,dt)
	if m.state=="stun":
		m.stun=maxf(0,m.stun-dt)
		if m.stun<=0:m.state="idle"
		if not _cling(f,m):f._move(m,Vector2.ZERO,dt)
		return
	if inside:
		m.state="idle"
		m.fruit.clear()
		m.cool=.84
		return
	var delta:Vector2=d.actor-m.p
	var active:bool=delta.length_squared()<=pow(float(f.STATS[m.kind][5]),2) and f._target_visible(m,m.p)
	if active:f.combat=true
	if m.state=="idle":
		if not _cling(f,m):f._move(m,Vector2.ZERO,dt)
		if not active or m.cool>0:return
		if m.kind=="skater" and (not m.ground or absf(delta.y)>15):return
		_mark(f,m)
		return
	m.timer-=dt
	match m.state:
		"sight":
			if m.timer>0:return
			if m.kind=="skater":
				m.state="skating"
				m.timer=minf(.92,(absf(m.target.x-m.p.x)+38)/SLIDE)
				Sound.fx("whoosh")
			elif m.kind=="fruit_ape":
				m.state="throw"
				m.timer=.30
				_launch(m,false)
			else:
				m.state="sear"
				m.timer=LASER
				Sound.fx("shoot")
		"throw":
			if m.timer<=0:
				_launch(m,true)
				m.state="rest"
				m.timer=1.4
		"rest":
			if m.fruit.is_empty() or m.timer<=0:_finish(f,m,not m.struck)
		"sear":_beam_step(f,m)
		"skating":_slide(f,m,dt)
		_:m.state="idle"

static func body(c:CanvasItem,feet:Vector2,kind:String,side:int,angle:float,scale:float,tint:Color,t:=0.0,state:="dead",charge:=0.0)->void:
	var rect:Rect2=Shapes.AREAS[NUM[kind]-1]
	var span:=rect.size*minf(44.0/rect.size.x,40.0/rect.size.y)
	c.draw_set_transform(feet,angle,Vector2(-side,1)*scale)
	if state=="dead":
		# Strict 1:1 full-size corpse matching alive silhouette identically!
		c.draw_texture_rect_region(Art.ATLAS,Rect2(Vector2(-span.x*.5,-span.y),span),rect,tint)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	# Articulated 3-band multi-part slice animation (feet/skates + torso + head/crest/tail)
	var upper_h := rect.size.y * 0.42
	var mid_h := rect.size.y * 0.30
	var low_h := rect.size.y - upper_h - mid_h
	var su := span.y * 0.42
	var sm := span.y * 0.30
	var sl := span.y - su - sm
	var tremble := sin(t * 44.0) * 1.1 * charge if state == "sight" else 0.0
	var head_dx := 0.0
	var head_dy := sin(t * 4.5) * 0.85
	var torso_dx := 0.0
	var foot_l := 0.0
	var foot_r := 0.0
	if kind == "skater":
		var glide := sin(t * (16.0 if state == "skating" else 5.0))
		foot_l = glide * (3.8 if state == "skating" else 1.2)
		foot_r = -foot_l
		torso_dx = (-3.6 * charge + tremble if state == "sight" else (3.4 if state == "skating" else 0.0))
		head_dx = torso_dx * 1.35
		head_dy = -1.8 * charge if state == "sight" else sin(t * 7.5) * 1.0
	elif kind == "fruit_ape":
		var sway := sin(t * 5.2)
		torso_dx = (-4.0 * charge + tremble if state == "sight" else (3.2 if state == "throw" else sway * 1.0))
		head_dx = torso_dx * 1.25
		head_dy = -2.4 * charge if state == "sight" else absf(sway) * 1.0
		foot_l = sway * 1.4
		foot_r = -sway * 1.4
	else:
		# sun_tail: coiled solar tail flexes & head tracks target
		var coil := sin(t * (11.0 if state == "sear" else 4.2))
		torso_dx = (-3.0 * charge + tremble if state == "sight" else coil * 1.1)
		head_dx = -torso_dx * 0.75
		head_dy = -2.0 * charge if state == "sight" else coil * 0.85
		foot_l = coil * 1.0
		foot_r = -coil * 0.8
	# Lower limbs / feet (split left/right halves for counter-striding!)
	var half_rw := rect.size.x * 0.5
	var half_sw := span.x * 0.5
	c.draw_texture_rect_region(Art.ATLAS, Rect2(Vector2(-half_sw + foot_l, -sl), Vector2(half_sw, sl)), Rect2(rect.position + Vector2(0.0, upper_h + mid_h), Vector2(half_rw, low_h)), tint)
	c.draw_texture_rect_region(Art.ATLAS, Rect2(Vector2(foot_r, -sl), Vector2(half_sw, sl)), Rect2(rect.position + Vector2(half_rw, upper_h + mid_h), Vector2(half_rw, low_h)), tint)
	# Mid torso / arms
	c.draw_texture_rect_region(Art.ATLAS, Rect2(Vector2(-half_sw + torso_dx, -sl - sm + head_dy * 0.4), Vector2(span.x, sm + 0.6)), Rect2(rect.position + Vector2(0.0, upper_h), Vector2(rect.size.x, mid_h)), tint)
	# Upper head / crest / tail-tip
	c.draw_texture_rect_region(Art.ATLAS, Rect2(Vector2(-half_sw + head_dx, -span.y + head_dy), Vector2(span.x, su + 0.8)), Rect2(rect.position, Vector2(rect.size.x, upper_h)), tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

static func _pod(c:CanvasItem,p:Vector2)->void:
	Art.glow(c,p,10,TONES.fruit_ape,.41)
	c.draw_circle(p,3.7,Color("211a38"))
	c.draw_circle(p,2.9,Color("a74cdc"))
	c.draw_circle(p-Vector2(.8,1.1),1.18,Color("fff4ec"))
	c.draw_line(p-Vector2(0,3),p-Vector2(1.4,5),Color("beec86"),1.3)

static func draw(f,c:CanvasItem,m:Dictionary,feet:Vector2,t:float)->void:
	var cam:Vector2=f.dive.view.cam
	var tone:Color=TONES[m.kind]
	var warning:bool=m.state=="sight"
	var amount:=clampf(1-m.timer/maxf(0.01,m.duration),0,1) if warning else 0.0
	var tilt:=.022*sin(t*4)
	if m.kind=="skater":
		if m.state=="skating":
			tilt=.30*m.facing
			for i in 7:
				var x:=fposmod(t*85+i*3.4,28)
				var p:=feet-Vector2(x*m.facing,1.5+i%3)
				c.draw_line(p,p+Vector2(3.5*m.facing,0),Color(tone,1-x/28),1.2)
		elif warning:
			tilt=-.24*m.facing*amount
	elif m.kind=="fruit_ape":
		tilt=-.28*m.facing*amount if warning else .16*m.facing if m.state=="throw" else tilt
		if warning:_pod(c,feet+Vector2(-9.*m.facing,-24.-amount*12.))
		for ball in m.fruit:_pod(c,Vector2(ball.x,ball.y)-cam)
	elif m.kind=="sun_tail" and warning:
		tilt=-.22*m.facing*amount
	body(c,feet,m.kind,m.facing,tilt,1.0,Color(1.7,1.3,1.2) if m.hurt>0 else Color.WHITE,t,m.state,amount)
	if m.kind=="sun_tail" and (warning or m.state=="sear"):
		var from:=_tail(m)-cam
		var to:=_beam(f,m)-cam
		# Soft radial core shimmer on the scorpion's own solar tail-mirror during windup;
		# active beam fires only during "sear" (no geometric aim line during "sight").
		Art.glow(c,from+Vector2(0,-8),12.+10.*amount,tone,.34+.46*(amount if warning else 1.0))
		if not warning:
			c.draw_line(from,to,Color(tone,.35),6)
			c.draw_line(from,to,tone,3)
			c.draw_line(from,to,SUN,1.2)
			for i in 5:
				var at:=to+Vector2(3*cos(t*14+i*4),sin(i*15+t*8)*4)
				c.draw_line(at,at+Vector2(2,-3),tone,1.2)
	if m.exposed>0:
		for i in 3:c.draw_circle(feet+Vector2(10*cos(t*8+i*2.1),-40+1.6*sin(t*8+i*2.1)),1.2,MINT)
