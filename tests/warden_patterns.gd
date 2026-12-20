extends Node
## Controlled geometry tests. The full expedition and its loot/save checks
## run independently in warden_test. This scene isolates both sides of each
## volley so unrelated hazards cannot mask a safe position or a blocked hit.
const Fauna = preload("res://game/world/dive_fauna.gd")
const Warden = preload("res://game/world/dive_wardens.gd")
var failed := 0
var checks := 0
var key := ""


class Arena:
	const NONE := Vector2i(-999, -999)
	var cave
	var rope
	var view
	var hud
	var gate := Vector2i(10,44)
	var vault := Vector2i(10,52)
	var elapsed := 0.0
	var actor := Vector2(210,1051)
	var vel := Vector2.ZERO
	var hp := 100.0
	var suspended := false
	var impacts := 0
	var shell := {}

	func _init():
		cave = self
		rope = self
		hud = self
		view = self

	func finish() -> void:
		rope = null
		view = null
		hud = null
		cave = null

	func center_of(cell: Vector2i) -> Vector2:
		return Vector2(cell * 20) + Vector2(10,10)

	func tile_at(p: Vector2) -> Vector2i:
		return Vector2i((p/20).floor())

	func solid(x: int,y: int) -> bool:
		return y > vault.y or y <= gate.y or absi(x - vault.x) >= 9 or shell.has(Vector2i(x,y))

	func can_break_support(x: int, y: int) -> bool:
		return shell.has(Vector2i(x,y))

	func break_support(cell: Vector2i) -> bool:
		return shell.erase(cell)

	func clear(a: Vector2,b: Vector2,_shape: Vector2) -> bool:
		var n := maxi(1,ceili(a.distance_to(b)))
		for i in range(n+1):
			var cell := tile_at(a.lerp(b,float(i)/n))
			if solid(cell.x,cell.y): return false
		return true

	func hurt(amount: float,_p: Vector2,_label: String) -> void:
		impacts += 1
		hp -= amount

	func beam(_a,_b,_c,_d,_e): pass
	func ring(_a,_b,_c,_d): pass
	func burst(_a,_b,_c,_d): pass
	func quake(_a): pass
	func float_text(_a,_b,_c): pass


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		push_error("%s | %s" % [key,description])
		failed += 1


func _ready() -> void:
	Game.test_mode = true
	Game.new_scenario("endless",43)
	Game.s.clues = 3
	Sound.set_levels(0,0,0)
	for direction in [-1,1]:
		for number in range(1,17):
			if number != 14:
				_sequence(number,direction)
	await Sound.shutdown()
	print("WARDEN PATTERNS · %d checks | %d failed" % [checks,failed])
	get_tree().quit(1 if failed else 0)


func _sequence(number: int, side: int) -> void:
	key = "B%03d" % number
	var d := Arena.new()
	d.gate.x = 10*side
	d.vault.x = d.gate.x
	var start := d.center_of(d.vault)+Vector2(0,1)
	d.actor = start
	var f = Fauna.new()
	f.dive = d
	var boss = Warden.new(key)
	f.wyrm = boss
	var m: Dictionary = f.add("boss",d.vault)
	f.guardian = m
	check(m.hp==m.total and m.hp>340, "Starts with a full health bar")
	f._prepare(m)
	var opening := str(m.pattern)
	var marked: Array = m.lanes.duplicate(true)
	check(m.target==start and m.timer>=1.2 and m.state=="charge","Aim is committed before impact")
	for i in [0,1,2,3]:
		d.elapsed += 0.12
		m.timer -= 0.12
		boss.pose(d,m,0.12)
	check(marked==m.lanes and m.target==start, "Animating a tell does not move a committed lane")
	f._strike(m)
	for j in 65:
		m.timer -= 0.0167
		boss.resolve(f,m)
		# The broad side of the turning shell reaches a bank earlier than
		# its narrow end. Check the first pass at its actual boundary.
		if number==2 and m.carapace.bounce>0:break
	if number==2:
		check(d.impacts==1 and m.grazed and m.carapace.hits==1,"First pass contacts exactly once")
		m.timer=0.
		boss.resolve(f,m)
		check(d.impacts==3 and m.carapace.hits==7 and m.fired==7,"Each return can strike after separation")
	else:
		check(d.impacts==1 and m.grazed,"A stationary pilot is hit exactly once")
		check(m.fired==(1<<m.lanes.size())-1,"Delayed lanes all resolve")
	m.state = "idle"
	boss.finish(f,m)
	d.impacts = 0
	d.hp = 100
	d.vel = Vector2.ZERO
	d.actor = start+Vector2(44,0)
	m.hp = 1+int(m.total*0.36)
	boss.pose(d,m,0)
	f._prepare(m)
	check(m.pattern==opening and m.phase2 and m.duration<boss.profile.warn,"Low health accelerates warning")
	if number!=2:check(m.lanes!=marked,"Next cast acquires a fresh lock")
	var lanes: Array = m.lanes
	match number:
		1: check(lanes.size()==3 and lanes[1].shape=="cap","Tongue releases two falling caps")
		2:
			check(lanes.is_empty() and m.carapace.limit==4 and not m.carapace.hits,"A new shell can hit on four passes")
			check(not boss.reflect(f,m,true),"An active weak point bypasses the shield")
			m.state = "idle"
			check(boss.reflect(f,m,true) and not boss.reflect(f,m,true),"A shell shard reflects once")
			m.state = "charge"
		3: check(lanes[2].shape=="sand" and lanes[2].v<lanes[2].y,"Sand vents vertically")
		4: check(lanes[3].shape=="berry" and lanes[3].r>lanes[0].r,"Seed detonates on a wider circle")
		5: check(lanes.size()==4 and lanes[3].delay>0.46,"A fourth cone drops last")
		6: check(lanes.size()==3 and lanes[1].y<lanes[2].y,"Young snails return in two bands")
		7: check(lanes.size()==2 and lanes[0].y>lanes[1].y,"Spore tide has a high second band")
		8: check(lanes[0].x!=lanes[1].x and lanes[2].shape=="shard","Opposing frost beams leave a rift")
		9: check(lanes[0].shape=="suction" and lanes[2].shape=="rock","Inhale followed by debris")
		10: check(lanes.size()==4 and is_equal_approx(lanes[1].u,lanes[2].x),"Four joined reflections")
		11: check(lanes.size()==3 and (lanes[2].x-lanes[1].x)*m.flow*boss.face<0,"Twin claws arrive from opposite sides")
		12:
			for i in 2:
				var edge := boss.capsule(f,lanes[i])
				var safe := Vector2(m.safe_x,start.y)
				var nearest := Geometry2D.get_closest_point_to_segment(safe,edge[0],edge[1])
				check(safe.distance_to(nearest)>lanes[i].r,"Glowing raft remains in a real safe gap")
		13: check(m.flow==-1 and lanes.size()==3,"Polarity reverses and adds the opposite column")
		15: check(lanes[0].y<marked[0].y and lanes[0].r>marked[0].r,"Hot band rises from the floor")
		16: check(lanes[0].x==start.x and lanes[-1].x==d.actor.x,"Reverse echo lights the previous position first")
	m.brace = true
	f._strike(m)
	m.timer = 0
	boss.resolve(f,m)
	check(d.impacts==0,"A blade parry covers every delayed hit")
	boss.finish(f,m)
	check(m.counter>0,"Parrying opens a counterattack")
	d.shell = {Vector2i(d.gate.x+1,51):true}
	check(f._support_at(d.center_of(Vector2i(d.gate.x+1,51)),Vector2.LEFT)==Vector2i(d.gate.x+1,51),"Breakable support detected")
	check(f._support_at(d.center_of(d.gate),Vector2.UP)==d.NONE,"No strike reaches the gate")
	d.finish()
