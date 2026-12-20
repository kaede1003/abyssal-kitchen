extends RefCounted
## Native counterattacks and district volleys keep their own turns. Every
## other pursuit uses terrain gathered at the instant of the warning.
const Cast = preload("res://game/world/warden_terrain.gd")
const Early := [1,4,5,7,8,10,11,13,16]
const NAMES := ["","lantern_skip","carapace_stamp","sand_teeth","hanging_fruit","drip_cave",
	"seven_wakes","cloud_spiral","rim_ice","blowhole","prism_relay","moon_hunt","last_ferry",
	"live_wire","","kiln_hammers","escapement"]
const HINT := ["","躲开弹跳灯果","跃过龟甲震波","避开连环沙刺","切断吊藤支点","避开石钟乳",
	"跃过涌浪和回螺","钻过孢子间隙","避开镜面回弹","远离鲸喷水柱","穿过晶翼空隙","跃过双狼夹击",
	"跟紧骨筏","离水避雷","","跳过地火","避开回摆钟锤"]


static func _lantern(c: Cast) -> void:
	# A lantern lands below the last mark. Removing the landing tile
	# prevents both smaller lanterns from bouncing out of the impact.
	var tip := c.lane(c.a,c.p,10.,.08,"tongue")
	if tip<0:return
	var floor_hit := c.surface(c.p,Vector2.DOWN)
	if floor_hit.is_empty():return
	var land: Vector2 = floor_hit.point
	var foot := c.pin(floor_hit)
	var fall := c.lane(c.p,land,9.,.21,"cap",foot,tip)
	if fall<0:return
	for dir: float in [c.side,-c.side]:
		var far := land+Vector2(dir*(77. if c.m.phase2 else 59.),-4.)
		var drop := c.sweep(c.arc(land,far,36.),8.,.21,.4,"cap",foot,fall)
		if drop>=0: c.lane(far,far,17.,.79,"berry",foot,drop)
	c.move(c.a.lerp(c.p,.52),.15)
	c.move(c.a,.57)


static func _stamp(c: Cast) -> void:
	var at := c.surface(c.a,Vector2.DOWN)
	if at.is_empty():return
	var foot: Vector2 = at.point
	c.info.ground = "floor"
	if c.b.no==15:
		var hot := c.water(c.a)
		if not c.field and hot.get("kind","")!="lava":
			for side:float in [c.side,-c.side]:
				var bank:=c.water(c.b.origin+Vector2(side*139.,-109.))
				if bank.get("kind","")=="lava":
					hot=bank
					break
		if hot.get("kind","")=="lava":c.info.ground="lava"
		# A furnace sets both fronts alight. Cooling one bank with water
		# leaves a gap in the fire rather than an invisible burning lane.
		c.grounded(at,c.side,10,.18,"magma")
		c.grounded(at,-c.side,7,.3,"magma")
		if c.info.ground=="lava":
			c.sweep(c.arc(hot.point,c.p,40.),9.,.18,.68,"cinder",c.pin(hot))
		if c.m.phase2:
			var drop := c.surface(c.p,Vector2.DOWN)
			if not drop.is_empty():
				var base: Vector2 = drop.point
				for i in c.m.lanes.size():
					var footstep: Array=c.info.pins[c.m.lanes[i].pin]
					if footstep[0]==drop.x and footstep[1]==drop.y:
						c.lane(base,base+Vector2.UP*59.,11.,1.06,"cinder",c.pin(drop),i)
						break
	elif c.b.no==2:
		c.grounded(at,c.side,12,.16,"roll")
		c.grounded(at,-c.side,5,.2,"roll")
	else:
		# Sand boils up from the last footprint and races both ways.
		var sand := c.surface(c.p,Vector2.DOWN)
		if sand.is_empty():return
		var base: Vector2 = sand.point
		c.lane(base,base+Vector2.UP*69.,12.,.1,"sand",c.pin(sand))
		c.grounded(sand,c.side,8,.15,"sand")
		c.grounded(sand,-c.side,8,.33 if c.m.phase2 else .48,"sand")
		c.move(base+Vector2.UP*30.,.34)
		return
	c.move(foot+Vector2.UP*29.,.18)
	c.move(c.a,.54)


static func _ceiling(c: Cast) -> void:
	if c.b.no==4:
		var hook := c.roof(c.p)
		if hook.is_empty():return
		if not c.d.cave.can_break_support(hook.x,hook.y):c.info.hint="躲开藤蔓果锤"
		var anchor: Vector2 = hook.point
		var thread := c.pin(hook,true)
		var drop := c.lane(anchor,c.p,11.,.21,"vine",thread)
		if drop<0:return
		var root := c.lane(c.p,c.p,22.,.36,"berry",thread,drop)
		for sign_x: float in [-1.,1.]:
			var end := c.p+Vector2(62.*sign_x,8.)
			c.sweep(c.arc(c.p,end,25.),9.,.36,.42,"vine",thread,root)
		c.move(c.a.lerp(c.p,.76),.31)
		c.move(c.a,.74)
		return
	# Each stalactite is a separate support, with a dry gap between
	# drops. The two outer supports can be mined independently.
	for j: int in [0,1,-1,2,-2]:
		if not c.m.phase2 and absi(j)==2:continue
		var at := c.p+Vector2(j*42.*c.side,0.)
		if not c.can_see(at) or not c.f._visible(c.p,at):continue
		var roof := c.surface(at,Vector2.UP)
		if roof.is_empty():continue
		var drop: Vector2 = roof.point
		var ground := c.surface(at,Vector2.DOWN)
		var end: Vector2 = ground.get("point",at+Vector2.DOWN*28.)
		var delay := .09+(.27 if j<0 else .0)+absi(j)*.19
		var hit := c.lane(drop,end,9.,delay,"drip",c.pin(roof,true))
		if hit>=0 and not ground.is_empty():
			c.lane(end,end,16.,delay+.18,"shard",c.pin(ground),hit)
	c.move(c.a+Vector2.UP*24.,.2)
	c.move(c.a,.74)


static func _cloud(c: Cast) -> void:
	# Five distinct blooms spiral out from a buried spore; each nearest
	# pair opens the corridor that the previous pair occupied.
	var bed := c.surface(c.p,Vector2.DOWN)
	var root := c.pin(bed)
	var at: Vector2 = bed.get("point",c.a)
	c.lane(c.p,c.p,18.,.1,"berry",root)
	for i in (6 if c.m.phase2 else 4):
		var angle := c.side*(i*2.4+.3)
		var bud := c.p+Vector2.from_angle(angle)*(29.+6.*i)
		if c.can_see(bud) and c.f._visible(at,bud):
			c.lane(bud,bud,15.,.23+i*.146,"spore",root)
	c.move(c.p+Vector2.UP*46.,.57)


static func _mirror(c: Cast) -> void:
	# For the deer the rearward ice sheet sends a low return. The moth
	# traces a high triangle between two independent crystal perches.
	var moth: bool = c.b.no==10
	var origin := c.p
	var root := -1
	var kind := "chord" if moth else "frost"
	for i in (2 if moth else 1):
		var axis := Vector2(c.side*(1.-2.*i),(-.53 if i==0 else .64) if moth else .27)
		var mirror := c.surface(c.p,axis,342.)
		if mirror.is_empty(): break
		var point: Vector2 = mirror.point
		var anchor := c.pin(mirror,true)
		var first := c.lane(origin,point,8.,.12+.28*i,kind,anchor,root)
		if first<0:return
		origin=point
		root=first
		if not moth:
			var offset := c.p+Vector2(-c.side*48.,-28.)
			var back := c.lane(point,offset,10.,.45,kind,anchor,first)
			if back>=0: c.lane(offset,offset,18.,.68,"shard",anchor,back)
		else:
			c.move(c.a.lerp(point,.45),.27+.31*i)
	if root>=0 and moth:
		c.lane(origin,c.p,9.,.75,kind,-1,root)
		c.move(c.a,.91)


static func _twins(c: Cast) -> void:
	# There is no damage between the twins. They cross the middle on
	# different beats and leave the higher escape route clear.
	for i in 2:
		var dir := c.side*(1.-2.*i)
		var start: Vector2 = c.f._trace(c.p,Vector2(dir,.12),96.)
		start=start.move_toward(c.p,3.)
		var lift := 15. if i==0 else 31.
		var end := c.p+Vector2(-dir*26.,-8.)
		var reach := c.sweep(c.arc(start,c.p,lift),11.,.05+.21*i,.37,"shadow")
		if reach>=0:c.lane(c.p,end,11.,.48+.21*i,"shadow",-1,reach,true)
	if c.m.phase2:c.lane(c.p,c.p,20.,.92,"eclipse")
	c.move(c.a.lerp(c.p,.7),.46)
	c.move(c.a,.85)


static func _tide(c: Cast) -> void:
	var shore := c.water(c.p)
	if shore.is_empty() or shore.kind=="lava":
		# A drained beach still leaves a physical body. The ordinary
		# pursuit selects its stranded attack on this terrain.
		return
	var at: Vector2 = shore.point
	c.info.ground=shore.kind
	var pin := c.pin(shore)
	if c.b.no==6:
		c.current(shore,c.side,9,.07,"surf")
		c.current(shore,-c.side,6,.23,"surf")
		var start := at+Vector2(c.side*72.,0.)
		var end := at-Vector2(c.side*54.,0.)
		if c.f._visible(at,start):
			c.sweep(c.arc(start,end,47.),10.,.44,.57,"shell",pin)
		c.move(at+Vector2.UP*20.,.46)
	elif c.b.no==9:
		var peak := Vector2(at.x,minf(at.y-88.,c.p.y-17.))
		var jet := c.lane(at,peak,14.,.23,"spray",pin)
		if jet>=0:
			for dir: float in [-1.,1.]:
				var bank := at+Vector2(dir*69.,0.)
				c.sweep(c.arc(peak,bank,15.),10.,.23,.48,"spray",pin,jet)
		c.current(shore,c.side,5,.67,"surf")
		c.current(shore,-c.side,5,.67,"surf")
		c.move(at+Vector2.UP*14.,.19)
		c.move(peak,.47)
		c.move(at+Vector2.UP*17.,.83)
	else:
		# The green ferry crosses one tile after the first swell. Both
		# shorelines stop at the gap and at a missing water column.
		var from := at+Vector2(-c.side*18.,0.)
		var to := at+Vector2(c.side*22.,0.)
		c.info.raft=[from.x,to.x,at.y]
		for i in 2:
			var middle := from if i==0 else to
			for dir: float in [-1.,1.]:
				var edge := middle+Vector2(dir*39.,0.)
				var fluid := c.water(edge+Vector2.UP*8.,22.)
				if fluid.get("kind","")!=shore.kind or not c.f._visible(at,edge):continue
				c.current(fluid,dir,5,.12+i*.65,"poison")
		c.m.safe_x=to.x
		c.move(from+Vector2.UP*30.,.2)
		c.move(to+Vector2.UP*30.,.84)


static func _lightning(c: Cast) -> void:
	var wet := c.water(c.p)
	if wet.get("kind","")=="lava":wet={}
	var base := c.surface(c.p,Vector2.DOWN) if wet.is_empty() else wet
	var end: Vector2 = base.get("point",c.p+Vector2.DOWN*22.)
	var arc := c.lane(c.a,c.p,10.,.16,"bolt")
	if arc<0:return
	var closing := c.lane(c.p,end,9.,.25,"bolt",c.pin(base),arc)
	if closing>=0 and not wet.is_empty():
		c.info.ground=wet.kind
		c.current(wet,c.side,8,.32,"bolt",closing)
		c.current(wet,-c.side,8,.32,"bolt",closing)
	else:
		c.info.hint="离开雷击落点"
		if closing>=0:c.lane(end,end,20.,.42,"eclipse",-1,closing)
	c.move(end+Vector2.UP*21.,.26)
	c.move(c.a,.8)


static func _pendulum(c: Cast) -> void:
	var hook := c.roof(c.p)
	if hook.is_empty():return
	var pivot: Vector2 = hook.point
	var orbit := c.p-pivot
	if orbit.length()<21.:return
	var anchor := c.pin(hook,true)
	var arc := PackedVector2Array()
	var spread := minf(1.05,93./orbit.length())
	for i in 9:
		var angle := c.side*spread*cos(PI*i/8.)
		arc.append(pivot+orbit.rotated(angle))
	var hit := c.sweep(arc,13.,.0,.69,"clock",anchor)
	if hit>=0 and c.m.phase2:
		arc.reverse()
		c.sweep(arc,12.,.73,.61,"clock",anchor,hit)
	c.move(c.a.lerp(arc[4],.45),.33)
	c.move(c.a,.78)

static func prepare(b,f,m:Dictionary)->bool:
	m.erase("tactic")
	m.erase("tactic_air")
	var field: bool = m.has("field_boss")
	if field:
		if m.round%2!=0 or m.get("field_chasing",false):return false
	elif not m.has("gate_pool") or not m.has("hunt_form"):return false
	elif (int(m.hunt_turn)+1)%4 != (2 if b.no in Early else 0):return false
	var c := Cast.new(b,f,m)
	c.info.hint=HINT[b.no]
	c.info.key=NAMES[b.no]
	match b.no:
		1:_lantern(c)
		2,3,15:_stamp(c)
		4,5:_ceiling(c)
		6,9,12:_tide(c)
		7:_cloud(c)
		8,10:_mirror(c)
		11:_twins(c)
		13:_lightning(c)
		16:_pendulum(c)
	if m.lanes.is_empty():return false
	m.tactic=c.info
	if b.no in [1,4,5,7,9,10,13,16]:m.tactic_air=true
	if not field:
		m.hunt_turn+=1
		m.hunt_move=c.info.key
		m.hunt_path=c.path
		m.hunt_ground=c.info.ground
	m.duration=maxf(m.duration,1.17 if m.phase2 else 1.36)
	m.timer=m.duration
	return true


static func _intact(d,pin:Array)->bool:
	var x:=int(pin[0])
	var row:=int(pin[1])
	if pin[2]=="rock":return d.cave.solid(x,row)
	if d.cave.tile(x,row)!=pin[2] or d.cave.fluid_level(x,row)<.11:return false
	# Give surface ripples a few pixels; a drained cell or a newly
	# submerged crest can never keep discharging at the old height.
	if d.cave.tile(x,row-1)==pin[2] and d.cave.fluid_level(x,row-1)>.35:return false
	var y:float=20.*(row+1.-d.cave.fluid_level(x,row))
	return absf(y-pin[4])<=9.


static func _cut(d,m:Dictionary,i:int)->bool:
	var lane:Dictionary=m.lanes[i]
	if lane.has("cut"):return true
	if lane.has("prev") and m.lanes[lane.prev].has("cut"):
		lane.cut=true
		return true
	if not lane.has("pin"):return false
	var pin:Array=m.tactic.pins[lane.pin]
	if _intact(d,pin):return false
	lane.cut=true
	if not m.tactic.has("broken"):
		m.tactic.broken=true
		# A deliberate excavation opens a counter. Minor water-level
		# changes may also cancel a lane, but never farm repeated bonuses.
		if pin[2]=="rock":
			m.opening=maxf(1.5,m.get("opening",0.))
			m.opening_span=m.opening
			m.hunt_stun=true
			var at:=Vector2(pin[3],pin[4])
			d.view.burst(at,Color("82ffe3"),9,54.)
			d.hud.float_text(at,"破绽",Color("82ffe3"))
			Sound.fx("riposte")
	return true


static func tick(_b,d,m:Dictionary,dt:float)->void:
	if not m.has("tactic") or m.state not in ["charge","strike"]:return
	if dt>0.:
		for i in m.lanes.size():
			if not m.fired&(1<<i):_cut(d,m,i)
	if not m.has("field_boss") or m.state!="strike":return
	var time:=float(m.window)-float(m.timer)
	var path:Array=m.tactic.route
	var start:=Vector2(m.anchor_x,m.anchor_y)
	var pos:=start
	for i in range(1,path.size()):
		var prev:Array=path[i-1]
		var end:Array=path[i]
		var t:=smoothstep(prev[2],end[2],time)
		pos=Vector2(prev[0],prev[1]).lerp(Vector2(end[0],end[1]),t)
		if t<1.:break
	# Field paths never pass through the far side of an active wall.
	if d.rope.clear(start,pos,Vector2(6,7)) and d.rope.clear(d.actor,pos,Vector2(.5,.5)):
		m.p=pos
	else:m.p=start


static func resolve(b,f,m:Dictionary,i:int)->bool:
	if not m.has("tactic"):return false
	if _cut(f.dive,m,i):return true
	var lane:Dictionary=m.lanes[i]
	var tip:Vector2=b.capsule(f,lane)[1]
	if tip.distance_to(Vector2(lane.u,lane.v))>.5:
		# The incoming segment itself still hits the near face. Only
		# descendants of that segment disappear behind the new cover.
		for j in range(i+1,m.lanes.size()):
			if m.lanes[j].get("prev",-1)==i:m.lanes[j].cut=true
	if lane.has("sweep") and i%3==0:
		f.dive.view.burst(tip,Color("ffce76") if not m.brace else Color("77ffdf"),3,29.)
	return false


static func draw(b,c:CanvasItem,m:Dictionary,cam:Vector2,t:float)->void:
	preload("res://game/world/warden_wave_art.gd").paint(b,c,m,cam,t)
