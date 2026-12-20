extends RefCounted
## Payout governor for a return trip to an unfinished night train.
## Only suggest a dry vertical velocity. The expedition still resolves the
## tether, gear limits, hazards, creature attacks and dry landing damage.
const Convoy=preload("res://game/world/convoy.gd")
const CRUISE:=510.
const DRIVE:=1275.
const BRAKE:=1700.
const NORMAL:=202.
# The stop sensor spans one pixel. Its leading edge is the start of the
# last clear tile, so an exactly five-tile free fall stays within tolerance.
const SENSOR:=1.
var limit:=0.
var held:=false
var _rolling:=false


func setup(d)->void:
	limit=0.
	held=false
	_rolling=false
	var s:Dictionary=Game.s
	if d.convoy.stage not in [1,2] or not d.convoy.part or not d.field_kit:return
	if s.world.district!=Convoy.PORT or s.site_x!=Convoy.X or not d.combat_tuning.is_empty():return
	# Freeze the extent *before* new cutting, new discoveries or delivering
	# another carriage. Never extend the line while the player is on it.
	var station:Dictionary=Convoy.manifest(s)[d.convoy.stage-1]
	var end:int=mini(station.y,d.field_kit.cap)
	for row in end:
		if not d.surveyed(Vector2i(station.x,row)) or d.cave.solid(station.x,row):
			end=row
			break
	limit=maxf(0.,minf(float(end*d.TILE),d.rope.max_length)-d.TILE+SENSOR)
	if d.rope.length>=limit or end<2:limit=0.
	# A save can lie inside the braking arc, after speed has dropped back
	# below the free-fall cap. Derive the brake state from existing motion.
	_rolling=limit>0. and d.fall_distance>5.*d.TILE and d.vel.y>0. and d.rope.length>limit-5.*d.TILE


func input(d,steer:int,down:bool,reel:bool,mine:Vector2,shot:Vector2)->void:
	if limit<=0.:return
	held=down and not steer and not reel and shot.is_zero_approx() and (mine.is_zero_approx() or mine.y>.99)
	if held:
		held=d.vel.y>=0. and not d.wet() and not d.suspended and d.firing<=0. and d.invincible<=0.
		held=held and d.rope.bends.size()==1 and absf(d.actor.x-d.rope.anchor.x)<3.
	if not held:_rolling=false


func _hazard(d)->bool:
	if d.fauna.combat or d.fauna.boss_active:return true
	for foe in d.fauna.mobs:
		if absf(foe.p.x-d.actor.x)>32.:continue
		var dy:float=foe.p.y-d.actor.y
		if dy>=-22. and dy<68.:return true
	return false


func descent(d,dt:float)->float:
	var free:=minf(d.vel.y+d.cave.gravity*dt,NORMAL)
	if not held or limit<=0. or dt<=0. or dt>1./30.:return free
	var foot:float=d.actor.y+d.FOOT.y
	var gap:=limit-foot
	if gap<=0.:
		limit=0.
		return free
	# A fresh collapse can shorten a known route. Fluid always uses the
	# original immersion controller, including pools entering the shaft.
	var first:=maxi(0,floori(foot/d.TILE))
	for y in range(first,first+6):
		if y*d.TILE>limit+d.TILE:break
		var tile:String=d.cave.tile(Convoy.X,y)
		if tile=="air" and d.cave.falling_at(Convoy.X,y)=="air":continue
		if tile in ["water","lava","swamp"]:
			_rolling=false
			return free
		limit=minf(limit,maxf(0.,(y-1)*d.TILE+SENSOR))
		gap=limit-foot
		break
	var threatened:=_hazard(d)
	if threatened and not _rolling:return free
	# The reel actually arrests one descent just before the old station.
	# It never changes fall_distance or grounded. Let go early and fall
	# distance still counts exactly as it would in a normal dry shaft.
	if gap<=SENSOR:
		limit=0.
		if _rolling:
			d.view.ring(d.actor,Color("95f8df"),16,.28)
			return 0.
		return free
	# Reserve the next frame's travel in the stop curve. Less than half
	# a tile per physics tick at 60 Hz, even at full payout.
	var decel:=BRAKE*dt
	var brake_speed:=sqrt(2.*BRAKE*gap+decel*decel)-decel
	var drive:=free if threatened else minf(CRUISE,d.vel.y+DRIVE*dt)
	var speed:=minf(drive,brake_speed)
	if speed>NORMAL and not _rolling:
		d.view.burst(d.actor+d.FOOT,Color("8bcacb"),4,21.)
		_rolling=true
	return speed
