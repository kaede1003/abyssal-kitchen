extends Node
## Navigation-only proof, separate from the normal combat suite. Seed fuel
## before each takeoff so this test exercises both travel and revisit paths.
const Nav = preload("res://game/core/navigation.gd")
const Wardens = preload("res://game/world/dive_wardens.gd")
var failed := 0
var checked := 0
var seed_id := 0


func check(flag: bool, note: String) -> void:
	checked += 1
	if not flag:
		failed += 1
		push_error("Route %d | %s" % [seed_id,note])


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0,0,0)
	for initial in [1,12,18,43,44,83,720,178903]:
		seed_id = initial
		_rotation()
	await Sound.shutdown()
	print("WARDEN ROUTES · %d checks | %d failed" % [checked,failed])
	get_tree().quit(1 if failed else 0)


func _passage(destination: int) -> bool:
	Game.s.fuel = Game.s.max_fuel
	check(Game.launch(), "Ready for launch")
	Game.finish_takeoff()
	var cost := Nav.charge(Game.s,destination)
	var fuel := int(Game.s.fuel)
	if not Game.fly_to(destination):
		check(false,"Reachable planetary route")
		return false
	check(Game.s.fuel == fuel-cost, "Flight used the charted fuel cost")
	check(Game.advance_flight(6.0), "Flight arrives before landing")
	var pad := Nav.ORIGIN if destination==Nav.GATE else destination
	if not Game.land(pad):
		check(false,"Can land after the transfer")
		return false
	Game.go("base")
	return true


func _save() -> void:
	var raw := JSON.stringify(Game.s,"",false,true)
	var restored: Dictionary = Game.storage._as_ints(JSON.parse_string(raw))
	check(Game.storage._valid(restored),"Arrival and archive survive the slot codec")
	Game.s = restored


func _rotation() -> void:
	Game.new_scenario("endless",seed_id)
	var home: String = Game.s.warden
	var visited := {}
	visited[home] = true
	check(Game.s.charted.has(home), "Initial warden is charted")
	# The current world is a defeated fixture. The combat suite verifies
	# the kill, the persisted core and the actual collectible awards.
	Game.s.boss_dead = true
	Game.s.clues = 3
	Game.s.world.guardian_hp = 0
	if not _passage(0): return
	var next: String = Game.s.warden
	visited[next] = true
	check(home!=next and not Game.s.boss_dead, "The new world has a new, active guardian")
	Game.s.world.guardian_hp = 163
	_save()
	if not _passage(Nav.ORIGIN): return
	check(Game.s.boss_dead and Game.s.warden==home and Game.s.world.guardian_hp==0, "Home guardian stays defeated")
	check(Game.s.clues==3, "Home seal remains open")
	_save()
	if not _passage(0): return
	check(not Game.s.boss_dead and Game.s.warden==next and Game.s.world.guardian_hp==163, "An unfinished guardian retains identity and damage")
	for i in 14:
		var dest := Nav.GATE
		for index in Game.s.routes.size():
			if not Game.s.routes[index].seen:
				dest = index
				break
		if not _passage(dest): return
		var key: String = Game.s.warden
		check(not visited.has(key), "No duplicate before the full rotation")
		check(Game.s.charted.has(key), "Discovery ledger receives every first visit")
		check(Game.s.routes[Game.s.solar.home].warden==key, "Orbit and surface share identity")
		check(key=="B014" or Wardens.supported(key), "A real combat controller exists")
		visited[key]=true
		if i%4 == 0: _save()
	check(visited.size()==16 and Game.s.charted.size()==16, "First sixteen fresh worlds cover all guardians")
	print(seed_id," ",visited.keys())
