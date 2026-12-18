extends Node
## A single dry combat room keeps loadout and range identical. Only the
## planet, emergency manoeuvre and the last-moment interruption change.
const Trial=preload("res://tests/combat_lab/trial.gd")
const Salvo=preload("res://game/world/planet_salvo.gd")
const DEPTHS:=[26,58,92]
const STEP:=1.0/60.0
var d
var checks:=0
var errors:=0

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		push_error(why)
		errors+=1


func _room(depth:int,zone:int)->void:
	if is_instance_valid(d):d.free()
	d=Trial.new()
	d.configure({"pilot":"manual","target":"E%03d"%depth,"distance":2.0,"count":1,"armor":2})
	add_child(d)
	Game.s.biome=zone
	Game.s.world.continent={"version":1,"routes":2,"story":false}


func _arm()->void:
	d.fauna._prepare(d.foe)


func _fire()->void:
	d.fauna._strike(d.foe)


func _route_gates()->void:
	_room(26,0)
	Game.s.mode="story"
	Game.s.world.continent.story=true
	_arm()
	check(d.foe.pattern=="breaker","Story retains its own opener")
	Game.s.mode="endless"
	Game.s.world.continent.story=false
	Game.s.world.continent.erase("routes")
	d.foe.round=0
	_arm()
	check(d.foe.pattern=="breaker","Pre-route save retains its own opener")
	Game.s.world.continent.routes=2
	d.foe.round=0
	d.foe.elite=0
	_arm()
	check(not d.foe.pattern in Salvo.SKILLS,"Ordinary inhabitants keep their own attack")


func _test_cast(depth:int,zone:int)->void:
	_room(depth,zone)
	var m:Dictionary=d.foe
	m.cool=0
	d.fauna.tick(STEP)
	check(m.pattern==Salvo.SKILLS[zone] and m.state=="charge","Correct environmental opening")
	check(m.timer>=.90 and d.hp==d.hp_max,"At least 0.9 seconds to respond")
	var warning:=Salvo.lanes(d.fauna,m)
	check(warning.size()==[1,3,4][zone],"Biome footprint")
	var raw:Dictionary=d.fauna.packed()[0]
	var data:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(raw,"",false,true)))
	d.fauna.mobs.clear()
	d.fauna.setup(d,[data],true)
	m=d.fauna.mobs[0]
	d.foe=m
	check(m.state=="charge" and Salvo.lanes(d.fauna,m)==warning,"Stored footprint after JSON save")
	var respond:=ceili(m.timer/STEP)
	for i in respond-1:d.fauna.tick(STEP)
	check(m.state=="charge" and d.hp==d.hp_max,"The entire warning is harmless")
	d.fauna.tick(STEP)
	check(m.state=="strike","Natural AI tick releases the cast")
	var damage:float=d.hp_max-d.hp
	check(damage>0,"Ignoring the warning incurs real damage")
	d.invincible=0.0
	_fire()
	check(d.hp_max-d.hp==damage,"Only one hit per cast even at the intersection")
	for i in [1,2]:
		_arm()
		check(m.pattern not in Salvo.SKILLS,"Native attacks alternate with planet attack")
	_arm()
	check(m.pattern==Salvo.SKILLS[zone],"Planet attack returns after two normal rounds")
	print("Tier ",depth," ",Salvo.NAMES[zone]," hit ",damage)
	_room(depth,zone)
	_arm()
	var target:Vector2=d.foe.target
	# Reel above wave / pollen. Move sideways between the diagonal arms.
	for i in 30:d._step_body(STEP,-1 if zone==2 else 0,false,zone!=2)
	check(d.actor.distance_to(target)>23 and d.foe.target==target,"Target does not follow the dodge")
	_fire()
	check(d.hp==d.hp_max,"Correct manoeuvre avoids the warning")
	_room(depth,zone)
	_arm()
	d.cave._put(0,d.room.y,"dense")
	_fire()
	check(d.hp==d.hp_max,"A new obstacle blocks a committed cast")
	if zone==0:
		_room(depth,zone)
		_arm()
		d.cave._put(0,d.room.y,"water")
		d.cave.physics.liquid[d.room.y*d.cave.width+d.cave.half_width]=240
		_fire()
		check(d.hp==d.hp_max,"Water interrupts the fire front")
		_room(depth,zone)
		_arm()
		d.cave._put(0,d.room.y+1,"air")
		_fire()
		check(d.hp==d.hp_max,"Opening a trench breaks the wave")
	elif zone==1:
		_room(depth,zone)
		Game.s.protection.mask=1
		_arm()
		_fire()
		check(d.hp<d.hp_max and d.hp_max-d.hp<=ceilf(damage*.35),"Mask mitigates pollen without cancelling impact")
	else:
		_room(depth,zone)
		d.cave._put(-2,d.room.y-1,"dense")
		_arm()
		var sealed:=Salvo.lanes(d.fauna,d.foe)
		d.cave._put(-2,d.room.y-1,"air")
		check(Salvo.lanes(d.fauna,d.foe)==sealed,"Later digging cannot extend the cross")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	_route_gates()
	for depth in DEPTHS:
		for zone in 3:
			_test_cast(depth,zone)
	d.free()
	await Sound.shutdown()
	print("PLANET SALVO · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
