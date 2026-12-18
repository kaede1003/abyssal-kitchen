extends RefCounted
## Side districts drill paired inhabitants in their local hunting pattern.
## Pair identities survive JSON. No creature is added or linked on restore.
const Art = preload("res://game/world/warden_stage.gd")
const SKILLS := ["fault_rake","seed_mine","arc_lens"]
const COLORS := [Color("ff994f"),Color("c2f36a"),Color("81d8ff")]
const NAMES := ["裂地连锋","连生荚","折光棱镜"]
const ADVICE := [
	"收绳越过地锋，再等第二道过去。打掉脚下的岩台可打断。",
	"种荚会依次炸开。看清花圈，离开旧落点再反击。",
	"避开光束，再横移躲开刻在地上的棱镜。岩墙可以挡光。"
]
const INK := Color("1c142c")
const LIGHT := Color("fff4ce")
const SAFE := Color("7bffe6")


static func district() -> int:
	return int(Game.s.get("world",{}).get("district",0))


static func theme() -> int:
	match int(Game.s.world.get("theme",1)):
		1,4,7,11,12:return 1
		5,6,8,9,10,13,16:return 2
		_:return 0


static func variant(depth:int) -> int:
	# Each of the three dens in a district has a distinct second phase.
	return (theme()+[26,58,92].find(depth))%3


static func hint(m:Dictionary) -> String:
	if district()<=0:return ""
	if m.get("elite",0)>0:
		return "绕后或从上方击穿盾弧。六成血后"+NAMES[variant(m.elite)]+"。"+ADVICE[variant(m.elite)]
	if m.has("pack_id"):
		return "结伴狩猎。绕过盾弧，击倒同伴或打断蓄力可破防。"
	return ""


static func pair(f) -> void:
	if district()<=0:return
	var candidates:=[]
	for m in f.mobs:
		if m.kind not in ["crab","mole","bat","slime","golem"] or m.elite:continue
		var cell:Vector2i=f.dive.tile_at(m.home)
		if cell.y<21 or absi(cell.x-int(Game.s.site_x))<6:continue
		candidates.append(m)
	var number:=0
	for i in candidates.size():
		var a:Dictionary=candidates[i]
		if a.has("pack_id"):continue
		var best:=INF
		var ally:Dictionary={}
		for j in range(i+1,candidates.size()):
			var b:Dictionary=candidates[j]
			if b.has("pack_id") or absf(a.home.y-b.home.y)>68:continue
			var gap:float=a.home.distance_to(b.home)
			if gap>208 or gap<31 or gap>=best or not f._visible(a.home,b.home):continue
			ally=b
			best=gap
		if ally.is_empty():continue
		number+=1
		# Mix the local specialty with two supporting schools as depth grows.
		var style:=(theme()+(number%3 if district()>=8 else 0))%3
		for member in [a,ally]:
			member.pack_id=number
			member.school=style


static func _other(f,m:Dictionary)->Dictionary:
	for mob in f.mobs:
		if mob.get("pack_id")==m.pack_id and not is_same(mob,m):return mob
	return {}


# A companion can be out of attack range. A warning call draws it to the
# last seen position, but never issues a blind shot or reveals the pilot
# through terrain. A blocked call can be tried again when the path reopens.
static func rally(f,m:Dictionary,dt:float,visible:bool)->void:
	m.call_wait=maxf(0,m.get("call_wait",0.0)-dt)
	if not visible or m.call_wait>0 or not m.state in ["idle","walk"]:return
	m.call_wait=.66
	var friend:=_other(f,m)
	if friend.is_empty() or friend.state not in ["idle","walk"]:return
	if m.p.distance_squared_to(friend.p)>220*220 or not f._visible(m.p,friend.p):return
	friend.alert=maxf(friend.alert,1.8)
	friend.track_x=f.dive.actor.x
	friend.track_y=f.dive.actor.y


static func _flinch(f,m:Dictionary)->void:
	m.exposed=maxf(m.exposed,1.15)
	m.stun=maxf(m.stun,.51)
	m.cool=maxf(m.cool,.86)
	m.state="stun"
	f.dive.view.ring(m.p,SAFE,21,.33)
	f.dive.view.burst(m.p,SAFE,8,42)


static func disperse(f,m:Dictionary)->void:
	if not m.has("pack_id"):return
	var ally:=_other(f,m)
	if ally.is_empty():return
	ally.erase("pack_id")
	if ally.hp>0 and ally.p.distance_to(m.p)<220 and f._visible(ally.p,m.p):
		_flinch(f,ally)


static func _ready_member(f,m:Dictionary) -> bool:
	return m.hp>0 and not m.has("sand_air") and m.stun<=0 and m.exposed<=0 and not m.get("cracked",false) \
		and m.get("link_cool",0.0)<=0 and f._target_visible(m,m.p) and (m.kind=="bat" or m.ground)


static func _record(f,start:Vector2,goal:Vector2,radius:float,delay:float) -> Array:
	var end:Vector2=f._trace(start,goal-start,start.distance_to(goal))
	return [start.x,start.y,end.x,end.y,radius,delay]


static func _aim(f,m:Dictionary,style:int,secondary:bool) -> Array:
	var d=f.dive
	var p:Vector2=d.actor
	var a:Vector2=m.p
	var face:=1 if p.x>=a.x else -1
	var rhythm:=.32 if district()>15 else .40
	var shots:=[]
	match style:
		0: # Low and high edges. A flying wingman dives along its own bearing.
			var low:=Vector2(p.x+face*18,p.y)
			shots.append(_record(f,a,low,11,0))
			if m.elite:
				var height:=Vector2.UP*26
				if f._visible(a,a+height):
					shots.append(_record(f,a+height,low+height,9,rhythm))
				else:
					shots.append(_record(f,a,low,10,rhythm))
		1: # Seeds stop at cover. The last detonation follows the original drift.
			var side:=signf(d.vel.x) if absf(d.vel.x)>10 else float(face)
			var spots:=[0,side*36,-side*36] if m.elite else [side*23 if secondary else 0]
			for x in spots:
				var tip:=p+Vector2(x,0)
				if f._visible(a,tip):
					shots.append(_record(f,tip,tip,18,shots.size()*rhythm))
		2: # The last lance fires from the engraved mark, never from a new aim.
			var axis:=a.direction_to(p)
			if axis.is_zero_approx():axis=Vector2(face,0)
			shots.append(_record(f,a,p+axis*28,8,0))
			if m.elite or secondary:
				shots.append(_record(f,p,p+Vector2.UP*83,10,rhythm))
	return shots


static func _arm(f,m:Dictionary,style:int,shots:Array,delay:float)->void:
	m.state="charge"
	m.target=f.dive.actor
	m.pattern=SKILLS[style]
	m.cast_x=m.p.x
	m.cast_y=m.p.y
	m.facing=1 if m.target.x>=m.p.x else -1
	m.vel=Vector2.ZERO
	m.district_shots=shots
	m.released=0
	m.connected=false
	m.duration=delay
	m.timer=delay
	m.link_cool=5.8 if not m.elite else 4.6
	m.round+=1
	f.dive.view.ring(m.p,COLORS[style],17,.3)


static func prepare(f,m:Dictionary)->bool:
	if not (m.elite or m.has("pack_id")) or district()<=0 or not _ready_member(f,m):return false
	if m.elite:
		if m.hp*5>m.total*3:return false
		var style:=variant(m.elite)
		var shots:=_aim(f,m,style,false)
		if shots.is_empty():return false
		_arm(f,m,style,shots,1.1 if district()<16 else .96)
	else:
		var ally:=_other(f,m)
		if ally.is_empty() or ally.state not in ["idle","walk"] or ally.cool>0 or not _ready_member(f,ally):return false
		if ally.p.distance_to(f.dive.actor)>111 or not f._visible(m.p,ally.p):return false
		var first:=_aim(f,m,m.school,false)
		var second:=_aim(f,ally,m.school,true)
		if first.is_empty() or second.is_empty():return false
		_arm(f,m,m.school,first,.84)
		_arm(f,ally,m.school,second,1.23)
		ally.wake=true
	Sound.fx("charge",clampf((m.p.x-f.dive.actor.x)/199,-1,1))
	return true


static func _span(f,m:Dictionary,index:int)->Array:
	var shot:Array=m.district_shots[index]
	var a:=Vector2(shot[0],shot[1])
	var b:=Vector2(shot[2],shot[3])
	if m.released & (1<<index):
		if shot.size()>6:return []
	else:
		var origin:=Vector2(m.cast_x,m.cast_y)
		if not f._visible(origin,a):return []
		b=f._trace(a,b-a,a.distance_to(b))
	return [a,b,float(shot[4])]


static func lanes(f,m:Dictionary)->Array:
	var result:=[]
	for i in m.district_shots.size():
		var span:=_span(f,m,i)
		if not span.is_empty():result.append(span)
	return result


static func _resolve(f,m:Dictionary,elapsed:float)->void:
	var d=f.dive
	var style:=SKILLS.find(m.pattern)
	for i in m.district_shots.size():
		var shot:Array=m.district_shots[i]
		if m.released & (1<<i) or shot[5]>elapsed+.00001:continue
		var span:=_span(f,m,i)
		m.released|=1<<i
		if span.is_empty():
			shot.append(false)
			continue
		var a:Vector2=span[0]
		var b:Vector2=span[1]
		shot[2]=b.x
		shot[3]=b.y
		var nearest:=a if a.is_equal_approx(b) else Geometry2D.get_closest_point_to_segment(d.actor,a,b)
		if not m.connected and nearest.distance_to(d.actor)<=span[2] and f._visible(nearest,d.actor) and f._visible(Vector2(m.cast_x,m.cast_y),d.actor):
			m.connected=true
			var force:float=f.STATS[m.kind][2]*m.damage_scale*f._difficulty
			d.hurt(roundf(force if m.elite else force*.87),a,NAMES[style])
		var tone:Color=COLORS[style]
		if a.distance_squared_to(b)>.05:d.view.beam(a,b,tone,2.1,.22)
		d.view.ring(b,tone,span[2],.28)
		d.view.burst(b,tone,12,78)
		d.view.quake(1.6 if m.elite else .63)
		Sound.fx(["blast","hiss","break"][style])


static func fire(f,m:Dictionary)->void:
	if m.state!="charge":return
	m.state="strike"
	m.duration=float(m.district_shots.back()[5])+.34
	m.timer=m.duration
	_resolve(f,m,0)


static func advance(f,m:Dictionary,dt:float)->bool:
	m.link_cool=maxf(0.0,m.link_cool-dt)
	if m.pattern not in SKILLS or m.state not in ["charge","strike"]:return false
	if m.kind!="bat" and f._free(m.p+Vector2.DOWN*1.1):
		_flinch(f,m)
		return true
	if m.state=="charge":
		if m.has("pack_id"):
			var other:=_other(f,m)
			if other.is_empty() or other.stun>0 or other.state in ["stun","flee","soaked"]:
				_flinch(f,m)
				return true
		return false
	# The normal fauna clock decrements timer after this call. Check even
	# the final frame on large time steps and never charge a volley twice.
	_resolve(f,m,m.duration-m.timer+dt)
	if m.timer<=dt and not m.connected and m.elite:
		_flinch(f,m)
		return true
	return false


# The arc is a direction, not bonus hit points. Firing from the back,
# taking height, a melee swing or dislodging the footing bypasses it.
const HALF_ANGLE:=.66


static func guarding(m:Dictionary)->bool:
	if not (m.elite or m.has("pack_id")) or district()<=0:return false
	if m.exposed>0 or m.stun>0 or m.get("cracked",false):return false
	if not m.ground or m.kind=="bat":return false
	return m.state in ["idle","walk","charge"]


static func guard(f,m:Dictionary,value:int,at:Vector2,source:Vector2)->int:
	if not guarding(m):return value
	var from:Vector2=source if source.is_finite() else f.dive.actor
	var anchor:Vector2=m.p+Vector2.UP*(4 if m.elite else 0)
	var axis:=anchor.direction_to(from)
	if axis.dot(Vector2(m.facing,0))<cos(HALF_ANGLE):return value
	var tip:=anchor+axis*(18 if m.elite else 11)
	f.dive.view.burst(tip,Color("ffe896"),5,41)
	if m.hurt<=0 and not m.get("braced_before",false):
		m.braced_before=true
		f.dive.hud.float_text(at+Vector2.UP*24,"正面格挡",LIGHT)
	var rate:=.54
	if m.elite:rate=.42 if district()<8 else .32
	return maxi(1,roundi(value*rate))


static func adorn(c:CanvasItem,p:Vector2,t:float,m:Dictionary)->void:
	if guarding(m):
		var dir:=0.0 if m.facing>0 else PI
		var anchor:=p-Vector2(0,11 if m.elite else 7)
		var size:=18.0 if m.elite else 11.0
		var rim:=Color("ffce67") if m.hurt<=0 else LIGHT
		c.draw_arc(anchor,size,dir-HALF_ANGLE,dir+HALF_ANGLE,13,INK,2.6)
		c.draw_arc(anchor,size,dir-HALF_ANGLE,dir+HALF_ANGLE,13,rim,1.2)
		var flash:=Vector2.from_angle(dir+sin(t*4)*HALF_ANGLE)*size
		Art.glint(c,anchor+flash,2.15+9*m.hurt,LIGHT)
	if m.has("pack_id"):
		var color:Color=COLORS[m.school]
		var bead:=p+Vector2(-m.facing*7,-10+sin(t*4+m.pack_id))
		for j in 3:
			var angle:=t*2.7+j*TAU/3
			Art.dot(c,bead+Vector2.from_angle(angle)*4,.68,color)
		Art.gem(c,bead,1.65,color,t)
	if m.elite and district()>0 and m.hp*5<=m.total*3:
		var color:Color=COLORS[variant(m.elite)] if m.exposed<=0 else SAFE
		var q:=p+Vector2.UP*13
		for i in 3:
			var angle:=i*TAU/3+t*2
			var bead:=q+Vector2(cos(angle)*21,sin(angle)*10)
			Art.halo(c,bead,10,color,.44)
			Art.gem(c,bead,2.1,color,angle)
	if m.exposed>0 and m.has("link_cool"):
		var r:=p-Vector2(0,7)
		for i in 2:
			var angle:=t*3.4+i*PI
			c.draw_arc(r,17 if m.elite else 12,angle,angle+2,14,SAFE,1.25)


static func warning(f,c:CanvasItem,m:Dictionary,t:float)->void:
	var cam:Vector2=f.dive.view.cam
	var style:=SKILLS.find(m.pattern)
	var tint:Color=COLORS[style]
	var strike:bool=m.state=="strike"
	var age:float=m.duration-m.timer if strike else -m.timer
	var at:Vector2=m.p-cam
	if m.has("pack_id") and not strike:
		var ally:=_other(f,m)
		if not ally.is_empty() and ally.state=="charge" and ally.timer>m.timer and f._visible(m.p,ally.p) and f._target_visible(ally,ally.p):
			var dest:Vector2=ally.p-cam
			for j in 19:
				var u:=fposmod(t*.79+j/19.0,1)
				var path:=at.lerp(dest,u)-Vector2(0,23*sin(PI*u))
				Art.dot(c,path,.85 if j%3 else 1.27,Color(tint,.81))
	for i in m.district_shots.size():
		var span:=_span(f,m,i)
		if span.is_empty():continue
		var a:Vector2=span[0]-cam
		var b:Vector2=span[1]-cam
		var radius:float=span[2]
		var elapsed:float=age-m.district_shots[i][5]
		var fired:bool=(m.released & (1<<i))!=0
		var u:=clampf(1+elapsed/1.24,0,1)
		var fade:=clampf(1-elapsed/.33,0,1)
		if fade<=.02:continue
		var ink:=Color(tint if fired else Color("ff7051"),fade)
		if style==1:
			c.draw_circle(b,radius,Color(ink,fade*(.12+.14*u)))
			c.draw_arc(b,radius,0,TAU,32,ink,1.25)
			c.draw_arc(b,radius-3,-PI/2,-PI/2+TAU*maxf(.01,u),32,LIGHT,1.22)
			for j in 7:
				var dir:=Vector2.from_angle(t*1.67+j*TAU/7)
				var tip:=b+dir*(radius*(1.6-fade) if fired else 12-7*u)
				c.draw_circle(tip,3.2,Color(INK,fade))
				c.draw_circle(tip,2.4,Color(tint,fade))
				Art.dot(c,tip-Vector2.ONE,.75,Color(LIGHT,fade))
			Art.halo(c,b,16,tint,.45*fade)
			continue
		if a.distance_to(b)<.5:continue
		var axis:=a.direction_to(b)
		c.draw_line(a,b,Color(ink,.16*fade),radius*2)
		for i_sign in [-1,1]:
			var side:Vector2=axis.orthogonal()*radius*i_sign
			c.draw_line(a+side,b+side,ink,.81)
		if fired:
			Art.spark(c,a,b,t,ink)
		else:
			c.draw_dashed_line(a,b,ink,1.38,4)
			c.draw_line(a,a.lerp(b,u),LIGHT,.82)
		var count:=maxi(1,ceili(a.distance_to(b)/13))
		for j in count:
			var pos:=a.lerp(b,fposmod(j/float(count)+t*.69,1))
			if style==0:
				var n:=axis.orthogonal()*(3.1+2.0*sin(t*9+j))
				c.draw_polyline(PackedVector2Array([pos+n,pos+axis*3.8,pos-n]),INK,2.1)
				c.draw_polyline(PackedVector2Array([pos+n,pos+axis*3.8,pos-n]),tint,1.3)
			else:Art.gem(c,pos,1.5+u,Color(tint,fade),axis.angle())
		Art.halo(c,b,16,tint,.66*fade)
		Art.glint(c,b,3.8*fade,LIGHT)
