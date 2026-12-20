extends RefCounted
## Continental guardians spend the old local toughness curve on a much
## larger shell. Neither the loadout nor elapsed time changes its health.
const Chain=preload("res://game/art/wyrm_chain.gd")
const BASE:=126000
const MAIN_RATE:=168.
const CONDUIT_RATE:=30.
const RANGE:=24.
const WARNING:=2.30
const CRUSH:=3.60
const ECHO:=2.8
const REST:=1.3
const AIR:=18.
const REPAIR:=12.
const BLUE:=Color("72f7fb")
const FIRE:=Color("ff8052")
const RESET:={"press_age":0.,"press_x":0.,"press_y":0.,"press_cool":0.,"press_echo":0.,"press_drive":0.}


static func pool(old:int)->int:
	return BASE+clampi(old-645,0,720)*25


static func _scaled(have:int,old:int,total:int)->int:
	if have<=0:return 0
	return clampi(roundi(have*float(total)/maxi(old,1)),1,total)


static func _rebase(m:Dictionary,old:int,total:int)->void:
	# Scale each surviving segment separately. Rebuilding the entire tail
	# from the aggregate would resurrect armour broken in the middle.
	if not m.has("plates"):
		m.hp=_scaled(m.hp,old,total)
		return
	var was:int=m.plate_hp
	var now:=roundi(total*.117)
	var left:=_scaled(m.skull_hp,old-Chain.COUNT*was,total-Chain.COUNT*now)
	m.skull_hp=left
	m.plate_hp=now
	m.plates=m.plates.duplicate()
	for i in Chain.COUNT:
		m.plates[i]=_scaled(m.plates[i],was,now)
		left+=m.plates[i]
	m.hp=left


static func install(d,m:Dictionary,restoring:bool)->void:
	if not d.cave.continental or not d.combat_tuning.is_empty():return
	var world:Dictionary=Game.s.world
	var old:=int(m.total)
	var previous:=int(m.get("gate_pool",0)) if restoring else int(world.get("guardian_pool",0))
	m.merge(RESET)
	if not restoring and world.has("guardian_hp") and previous>0:
		# A surface save does not contain a full boss. Recover the exact
		# maximum from the original encounter, even after travelling.
		m.total=previous
	elif previous<=0:
		m.total=pool(old)
		_rebase(m,old,m.total)
	m.gate_pool=m.total
	if world.has("guardian_hp"):
		world.guardian_pool=m.total
		world.guardian_hp=m.hp
		if m.has("plates"):world.guardian_body=Chain.world_state(m)


static func pressure(raw:int,interval:float,primary:bool)->int:
	# One swing/volley is represented once by WeaponFire, regardless of
	# pellet count. High power still helps against a shell, with diminishing
	# returns. Gems have a separate conductivity, not another full volley.
	var period:=maxf(.05,interval)
	var force:=raw/period
	var ceiling:=MAIN_RATE if primary else CONDUIT_RATE
	var load:=54. if primary else 27.
	var dose:=ceiling*force/(force+load)*period
	return maxi(1,roundi(minf(dose,raw*1.32)))


static func temper(m:Dictionary,raw:int,weapon:bool,impact:bool,period:float)->int:
	if not m.has("gate_pool"):return raw
	if impact:return mini(72,raw)
	if period<=0.:return mini(raw,44) # Thrown bomb.
	return pressure(raw,period,weapon)


static func contact(m:Dictionary,value:int,weapon:bool)->void:
	if value<=0 or not m.has("gate_pool"):return
	if weapon:m.press_echo=ECHO
	Game.s.world.guardian_pool=m.total


static func _restore(d,air:float,hp:float)->void:
	if d.hp<=0. or d.recovering:return
	var low:bool=d.oxygen<d.air_max*.26 and d.oxygen+air>=d.air_max*.26
	d.oxygen=minf(d.air_max,d.oxygen+air)
	d.hp=minf(d.hp_max,d.hp+hp)
	d.view.ring(d.actor,BLUE,11,.23)
	if low:d.hud.float_text(d.actor+Vector2.UP*15,"换气",BLUE)


static func reflect(d)->void:
	var m:Dictionary=d.fauna.guardian
	if not m.has("gate_pool") or m.press_age>WARNING:return
	_restore(d,24.,20.)


static func _anchor(m:Dictionary,p:Vector2)->void:
	m.press_age=0.
	m.press_x=p.x
	m.press_y=p.y


static func tick(d,m:Dictionary,dt:float)->void:
	if not m.has("gate_pool"):return
	if not m.wake:_anchor(m,d.actor)
	m.press_echo=maxf(0.,m.press_echo-dt)
	m.press_cool=maxf(0.,m.press_cool-dt)
	# A jump, or letting go of a thrust button, can coast past the edge.
	# A falling block or repeated knockback cannot keep a resting pilot alive.
	m.press_drive=.48 if d.fauna.gate_drive else maxf(0.,m.press_drive-dt)
	var center:=Vector2(m.press_x,m.press_y)
	if center.distance_squared_to(d.actor)>=RANGE*RANGE:
		if m.press_drive>0.:
			if m.press_echo>0. and m.press_cool<=0.:
				_restore(d,AIR,REPAIR)
				if d.support.kit==2:d.support.dodge(d,false)
				m.press_cool=REST
				m.press_echo=0.
			_anchor(m,d.actor)
			return
		center=d.actor
		m.press_x=center.x
		m.press_y=center.y
	var age:float=m.press_age
	m.press_age=age+dt
	if m.press_age<WARNING:return
	if age<WARNING:
		d.hud.float_text(center+Vector2.UP*25,"地压",FIRE)
		Sound.fx("charge")
	if m.press_age>=CRUSH:
		d.view.quake(4.)
		d.view.burst(center,FIRE,18,115)
		Sound.fx("blast")
		# Pressure is an environmental hazard. A shield for the boss's
		# current strike cannot cancel a separately telegraphed cave-in.
		d.corrosion(ceili(d.hp_max),"古门地压")


static func draw(d,c:CanvasItem,cam:Vector2,t:float)->void:
	var m:Dictionary=d.fauna.guardian
	if m.get("press_age",0.)<WARNING:return
	var center:=Vector2(m.press_x,m.press_y)-cam
	var progress:=clampf((m.press_age-WARNING)/(CRUSH-WARNING),0.,1.)
	var ink:=Color("301328")
	var white:=Color("fff5ce")
	c.draw_circle(center,RANGE,Color(FIRE,.07+.08*progress))
	c.draw_arc(center,RANGE,0,TAU,48,ink,3.3)
	c.draw_arc(center,RANGE,0,TAU,48,FIRE,1.9)
	c.draw_arc(center,RANGE,-PI*.5,TAU*progress-PI*.5,48,white,1.3)
	for i in 8:
		var radial:=Vector2.from_angle(TAU*i/8.)
		var tip:=center+radial*(RANGE+2.+2.*sin(8.*t))
		var edge:=radial.orthogonal()*3.
		var outside:=tip+radial*(8.-5.*progress)
		var mark:=PackedVector2Array([outside+edge,tip,outside-edge])
		c.draw_polyline(mark,ink,3.)
		c.draw_polyline(mark,FIRE,1.4)
