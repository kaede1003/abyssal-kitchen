extends RefCounted
## Follow the logged shaft, enter on foot, solve a ruin and open its chest.
## No position, equipment, map, time or task state is written by this probe.
## A known-chart pilot for --inlays --geology=42. The itinerary is chosen
## by the campaign. It does not estimate a new player's search time.
const DT:=1./60.
const Keys=preload("res://tests/district_site_inputs.gd")
var trace:="--ruin-trace" in OS.get_cmdline_user_args()


func _room(d,number:int)->Dictionary:
	var id:="R%03d"%number
	for r in d.cave.sites.rooms:
		if r.id==id:return r
	return {}


func play(d,ids:Array,rewind:=false)->bool:
	for n in ids.size():
		var room:=_room(d,ids[n])
		if room.is_empty() or room.state.looted:return false
		var id:String=room.id
		if not _visit(d,room):return false
		print("RUIN ",id," ",room.title," · ",room.mode," · keeper ",Game.s.world.get("keepers",{}).has(id)," · ",room.state," · ",d.actor," ",d.hp," · ",Game.s.bag)
		if n+1<ids.size():
			var following:=_room(d,ids[n+1])
			if following.is_empty():return false
			if (following.origin.x-room.origin.x)*room.dir>5:
				if not _cross(d,following):return false
				continue
		if rewind or n+1<ids.size():
			var x:float=(Game.s.site_x+.5)*d.TILE
			# The broken water chamber lies directly above the cinderfruit.
			# Stop the reel over the bed before diving through the floor.
			if rewind and id=="R017" and d.harvest.beds.size()>2:
				x=d.center_of(d.harvest.beds[2]).x
			# A taut line from the neighbouring shaft can skim the near
			# wall. The usual down input recentres the diver in this tile.
			var near:=6. if absf(d.actor.x-x)>400. else 4.
			for step in 720:
				if trace and step%40==0:print("REEL ",id," ",step," ",d.actor," target ",x)
				if absf(d.actor.x-x)<near:break
				_heal(d)
				d.advance(DT,0,false,true)
			if absf(d.actor.x-x)>=near:return false
	return d.hp>0 and d.card.is_empty()


func _heal(d)->void:
	if d.hp<d.hp_max*.60 and Game.s.consumables.med>0:d.use_supply("med")
	if d.oxygen<32 and Game.s.consumables.air>0:d.use_supply("air")


func _threat(d)->Vector2:
	if d.strike_cooldown>0. or not d.fauna.combat:return Vector2.ZERO
	var shot:=Vector2.ZERO
	var best:=INF
	for m in d.fauna.mobs:
		if not m.wake or m.hp<=0 or m.kind=="boss" and not m.has("field_boss"):continue
		for pt in d.fauna._preferred_targets(m,true):
			var p:=Vector2(pt.x,pt.y)
			var dist:float=d.actor.distance_to(p)
			if dist>minf(d.weapon_stats().reach+pt.z,130.):continue
			if dist>=best or not d.fauna._target_visible(m,p):continue
			best=dist
			shot=d.actor.direction_to(p)
	return shot


# Circle away from the telegraphed strike. A submerged pilot cannot
# rely on the jump alone, so also sidestep and fire as the attack passes.
func _fight(d,r:Dictionary,u:float)->bool:
	for foe in d.fauna.mobs:
		if foe.get("keeper","")!=r.id or foe.hp<=0:continue
		if not d.fauna._target_visible(foe,foe.p):continue
		var retreat:bool=(foe.state=="omen" and foe.timer<.5) or foe.state=="lunge"
		var near:=2. if retreat else 4.
		var drift:=signi(roundi((near-u)*20.)) if absf(near-u)>.35 else 0
		if foe.state=="omen" and foe.timer<.20 and d.grounded:
			Keys.press(d,KEY_SPACE)
		var shot:Vector2=d.actor.direction_to(foe.p)
		d.advance(DT,drift*r.dir,d.wet() and not retreat,false,Vector2.ZERO,shot)
		return true
	return false


func _stow(d)->void:
	var volume:=int(Game.attr("volume"))-9
	var mass:=int(Game.attr("weight"))-8
	if Game.weight()<=mass and Game.volume()<=volume:return
	Keys.press(d,KEY_B)
	if d.card!="pack":return
	for id in ["stone","meat","cap","ore","spice","eel"]:
		while Game.count(id,true)>0 and (Game.weight()>mass or Game.volume()>volume):
			d.drop_one(id,false)
	Keys.press(d,KEY_B)


# A neighbouring hall may be closer from the current exit than
# from the old shaft. Descend toward it, catching falls with the jet.
func _cross(d,r:Dictionary)->bool:
	var target:Vector2=d.center_of(r.entry)
	var side:int=r.dir
	for i in 3000:
		if d.hp<=0 or not d.card.is_empty():return false
		_heal(d)
		var dx:float=side*(target.x-d.actor.x)
		var dy:float=target.y-d.actor.y
		var fire:=_threat(d)
		if trace and i%25==0:
			print("CROSS ",r.id," ",i," ",d.actor," hp ",d.hp," to ",roundf(dx)," ",roundf(dy)," rope ",roundi(d.rope.length)," aim ",d.drill_cell," jet ",d.jet_fuel)
		if dx<62. and dy>= -6.:
			print("CROSSED ",r.id," ",i," ",d.actor," hp ",d.hp)
			return true
		var aim:=Vector2(side,0)
		var walk:=side
		var down:bool=d.wet() and dy>5.
		if dy>dx*.75+58.:
			walk=0
			down=true
			aim=Vector2.DOWN
		elif dy< -5.:
			if d.grounded and dy< -10.:Keys.press(d,KEY_SPACE)
			if d.jet_fuel>.10 and d.jet_burst<.01 and d.vel.y>=0.:d.jet_tap()
			aim=Vector2(side,-.82).normalized() if i%22<12 else Vector2.UP
		elif dy<40. and d.vel.y>100. and d.jet_fuel>.14 and not down:
			d.jet_tap()
		if not fire.is_zero_approx():aim=Vector2.ZERO
		d.advance(DT,walk,down,false,aim,fire)
	print("COULD NOT CROSS ",r.id," ",d.actor)
	return false


func _visit(d,r:Dictionary)->bool:
	var u:float
	var side:int=r.dir
	var goal:Vector2=d.center_of(r.entry)
	var coast:=false
	var braking:=false
	var stowed:=false
	var idle:=0
	for t in 7000:
		if d.hp<=0 or not d.card.is_empty():break
		_heal(d)
		var shot:=_threat(d)
		var gap:float=goal.y-d.actor.y
		u=side*(d.actor.x-goal.x)/d.TILE
		if trace and (t%60==0 or (gap<61 and t%12==0)):
			print("step ",r.id," ",t," ",d.actor," u ",snappedf(u,.1)," gap ",snappedf(gap,.1)," hp ",d.hp," ground ",d.grounded," aim ",d.drill_cell," shot ",shot," rope ",roundi(d.rope.length)," ",r.state)
		if r.state.looted:return r.state.open or Game.s.world.get("keepers",{}).has(r.id)
		if not coast and gap>52.:
			d.advance(DT,0,true,false,Vector2.DOWN if shot==Vector2.ZERO else Vector2.ZERO,shot)
			continue
		coast=true
		if gap< -8. and u<0.:braking=true
		if braking:
			if gap>24.:braking=false
			else:
				d.advance(DT,0,false,true)
				continue
		if u>0. and _fight(d,r,u):continue
		if u>5. and not stowed:
			_stow(d)
			stowed=true
		var aim:=Vector2.ZERO
		var walk:=side
		var down:bool=d.wet()
		if u<-.6:
			aim=Vector2(side,0)
			if gap>9.0:
				aim=d.actor.direction_to(goal)
				if d.find_tile(aim)==d.NONE or u> -1.0:aim=Vector2.DOWN
			if gap< -5.:aim=Vector2(side,-.72).normalized()
		elif not r.state.open:
			match r.mode:
				"lamps":
					if r.state.lamps.is_empty():
						if u>1.2 and t%6==0:Keys.press(d,KEY_E)
					elif u>5.4:
						if t%6==0:Keys.press(d,KEY_E)
						if u>6.6 and d.grounded:Keys.press(d,KEY_SPACE)
				"weight":
					if u>0 and t%6==0:Keys.press(d,KEY_E)
					if u>1.5:walk=0
				"step":
					if u>3.79:walk=0
				"sluice":
					if u>1.75:
						walk=0
						if d.cave.solid(r.plug.x,r.plug.y):aim=d.actor.direction_to(d.center_of(r.plug))
			# A damaged tank can be dry by the time we reach the wheel.
			# Give the mechanism time, then go in and challenge the keeper.
			if not walk:
				idle+=1
				if idle>90:walk=side
			if walk and aim==Vector2.ZERO:aim=Vector2(side,0)
		else:
			if u<9.5:aim=Vector2(side,0)
			if u>10.5:
				walk=0
				if t%6==0:Keys.press(d,KEY_E)
		if not shot.is_zero_approx():aim=Vector2.ZERO
		d.advance(DT,walk,down,false,aim,shot)
	print("Failed ",r.id," ",r.mode," ",d.actor," gap ",goal-d.actor," hp ",d.hp," ",r.state)
	return false
