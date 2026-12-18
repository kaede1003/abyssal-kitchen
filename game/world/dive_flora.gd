extends RefCounted
## Small, cuttable growth shares the geology's real surfaces. It is separate
## from journal specimens, which keep priority for observation and harvest.
const Bloom=preload("res://game/world/cavern_bloom.gd")
const Ledge = preload("res://game/world/ledge.gd")
const Habitats = preload("res://game/world/habitats.gd")
const Weapons = preload("res://game/world/weapon_fire.gd")
const BLOOM = preload("res://game/art/strata/bloom.png")
const BIAS := Vector2(.015625, .015625)
const TILE := 20
const PATCH := 16 * TILE
const REACH := 41.5
const HANGING := 20
const GroveArt=preload("res://game/world/grove_art.gd")
const Grove=preload("res://game/world/grove.gd")
const HARVEST:={1:"spice",3:"D021",4:"D031",7:"D065",8:"D076",10:"D096",11:"D101",12:"D116",15:"D141",16:"D157"}
const Decay=preload("res://game/world/plant_decay.gd")
var grove:=Grove.new()
var decay:=Decay.new()
var _by_index:Dictionary={}
var _loaded:=true
const DENSITY := [0,74,39,22,86,48,57,71,33,25,28,42,66,22,27,12,36]
const PALETTES := [0,0,1,1,2,3,2,4,3,3,4,4,2,5,1,5,4]
const LEAF := [Color("99dc56"), Color("ebae53"), Color("6ad999"), Color("74d8d2"), Color("ce8adc"), Color("8ab8be")]
const FRUIT := [Color("ff9855"), Color("ff7962"), Color("ff93af"), Color("89ecff"), Color("ff96c5"), Color("ff9975")]


class Plant:
	var key: int
	var cell: Vector2i
	var support: Vector2i
	var root: Vector2
	var form: int
	var band: int
	var habitat: int
	var variation: int
	var height: float
	var radius: float
	var label: String
	var meal := ""
	var lean := 0.0
	var velocity := 0.0
	var force := 0.0
	var broken := false

	func woody()->bool:
		return form in [GroveArt.WOOD,GroveArt.TREE]

	func hanging()->bool:
		return form>=HANGING and not woody()

	func cells()->int:
		return ceili(height/TILE)

	func point(fraction := .60) -> Vector2:
		var sign_y := 1 if hanging() else -1
		return root + Vector2(lean * 6.0 * fraction, sign_y * height * fraction)


var plants: Array[Plant] = []
var _occupied := {}
var _patches := {}
var _day: Dictionary
var _sky: int
var _owner: WeakRef
var _last := Vector2.ZERO
var _motion := true
var _stirred: Array[Plant] = []
var _bits: Array[Dictionary] = []


func setup(dive) -> void:
	_owner = weakref(dive)
	_last = dive.actor
	_sky = clampi(int(Game.s.get("climate", 0)), 0, 7)
	var mine = dive.cave
	var world: Dictionary = Game.s.world
	_day = world.get("flora", {})
	if int(_day.get("seed", -1)) != mine.seed_id or _day.get("version", 0) != 1:
		_day = {"version": 1, "seed": mine.seed_id, "cut": {}, "day": -1,
				"width": mine.width, "depth": mine.depth}
		world["flora"] = _day
	var old_width := int(_day.get("width",97))
	if old_width != mine.width or int(_day.get("depth",80)) != mine.depth:
		# An expanded save still owns its old claims, expressed relative to
		# the same central winch. Do not restore the old unsigned row offset.
		var saved := {}
		for id in _day.cut:
			var code := int(id)
			var old := code >> 1
			var x := old % old_width - old_width / 2
			var y := old / old_width
			if absi(x) <= mine.half_width and y <= mine.depth:
				var next: int = 2 * (y * mine.width + x + mine.half_width) + (code & 1)
				saved[str(next)] = _day.cut[id]
		_day.cut = saved
		_day.day = -1
	_day.width = mine.width
	_day.depth = mine.depth
	plants.clear()
	_by_index.clear()
	_loaded=true
	decay.marks.clear()
	_occupied.clear()
	_patches.clear()
	_stirred.clear()
	_bits.clear()
	if int(_day.day) == mine.day and _day.has("stems"):
		# A visit, slot reload or winch relocation never rolls the crop again.
		for entry in _day.stems:
			var packed := int(entry)
			var key := packed >> 5
			var index := key >> 1
			var support := Vector2i(index % mine.width - mine.half_width, index / mine.width)
			_spawn(mine, support, packed & 31, false)
	else:
		_day.day = mine.day
		_day.stems = []
		for id in _day.cut.keys():
			if int(_day.cut[id]) <= mine.day:
				_day.cut.erase(id)
		_day.shaken={}
		_reserve(mine, world)
	grove.setup(dive,self)


func _reserve(mine, world: Dictionary) -> void:
	var reserved := {}
	for slot in world.get("life", {}).get("roster", []):
		reserved[Vector2i(int(slot.x), int(slot.y))] = true
	if mine.mainland:
		for site: Vector2i in mine.mainland.points + mine.mainland.elites:
			for dx in range(-1,2):
				reserved[site + Vector2i(dx,0)] = true
		for device in mine.mainland.devices:
			reserved[device.source] = true
			reserved[device.release] = true
	if mine.sites:
		for room in mine.sites.rooms:
			var area: Rect2i = room.area
			for x in range(area.position.x, area.end.x):
				for y in range(area.position.y, area.end.y):
					reserved[Vector2i(x,y)] = true
	# On the largest endless maps, reject the solid interior and open
	# shafts before doing any habitat or detailed root lookups.
	var width: int = mine.width
	var half: int = mine.half_width
	var grid: PackedStringArray = mine._grid
	for y in range(2, mine.depth):
		var row := y * width + half
		for x in range(-half+1, half):
			var index := row + x
			if grid[index] != "air" or (grid[index+width] == "air" and grid[index-width] == "air"):
				continue
			var cell := Vector2i(x,y)
			if reserved.has(cell) or (y >= mine.gate.y and y <= mine.vault.y+1 and absi(x - mine.gate.x) <= 9):
				continue
			if y < 10 and (x in mine.stops or (x >= 3 and x <= 7)):
				continue
			if int(mine._holes.get(str(index), -1)) >= mine.day:
				continue
			var habitat := Habitats.zone_at(x, y, mine.seed_id, _sky)
			var h := absi(hash(Vector3i(x, y, mine.seed_id ^ 13931)))
			if _rooted(mine, cell + Vector2i.DOWN):
				var form := _ground_form(habitat, cell, h, mine.seed_id)
				if form>=0 and y>=10 and not x in mine.stops and habitat in HARVEST and (h>>4)%7==0:
					form=GroveArt.WOOD
					if habitat in [4,7,8,11,12,16] and (h>>14)%3!=0 and _clear_crown(mine,cell,reserved):
						form=GroveArt.TREE
				if form >= 0:
					_spawn(mine, cell + Vector2i.DOWN, form, true)
					continue
			if not _rooted(mine, cell + Vector2i.UP) or mine.tile(x, y + 1) != "air":
				continue
			if reserved.has(cell + Vector2i.DOWN) or mine.solid(x, y + 2):
				continue
			if int(mine._holes.get(str(index + width), -1)) >= mine.day:
				continue
			var seed := absi(hash(Vector3i(x, y - 1, mine.seed_id)))
			var ceiling := Habitats.zone_at(x,y-1,mine.seed_id,_sky)
			if y>=10 and ceiling in [1,4,5,6,7,11,12,16]:
				var curtain:=absi(hash(Vector3i(floori(x/7.0),floori(y/3.0),mine.seed_id^992)))
				var chance:=74 if ceiling in [4,7,12] else 36
				if curtain%100<chance and seed%11!=0:
					var trailing:bool=seed%3==1 and not reserved.has(cell+Vector2i.DOWN*2) and mine.tile(x,y+2)=="air" and mine.tile(x,y+3)=="air"
					_spawn(mine,cell+Vector2i.UP,31 if trailing else 30,true)
					continue
			var tip := Ledge.runner(x, y - 1, seed, ceiling, mine.seed_id)
			if tip >= 0 and tip != 5:
				_spawn(mine, cell + Vector2i.UP, HANGING + tip, true)


func _clear_crown(mine,cell:Vector2i,reserved:Dictionary)->bool:
	for dy in [-1,0]:
		for dx in [-1,0,1]:
			var tile:=cell+Vector2i(dx,dy)
			if reserved.has(tile) or _occupied.has(tile) or mine.tile(tile.x,tile.y)!="air":
				return false
	return true


static func _ground_form(zone: int, cell: Vector2i, h: int, seed_id: int) -> int:
	# A first-day meadow lies directly between the winch and the sluice.
	# The adjacent tall specimen at the other side remains unobstructed.
	if cell == Vector2i(1,6):
		return 1
	if cell == Vector2i(2,6):
		return 12
	if cell == Vector2i(-1,6):
		return 8
	var cluster := absi(hash(Vector3i(floori(cell.x/5.0), cell.y/3, seed_id ^ 915)))
	var bonus := (cluster % 4) * 12 - 18
	if h % 100 >= clampi(DENSITY[zone] + bonus, 5, 93):
		return -1
	var chance := (h >> 7) % 100
	if chance < 12 and zone not in [3,8,13,15]:
		return 12 + (h >> 17) % 4
	if chance < 21 and zone not in [8,13,15]:
		return 8 + (h >> 13) % 4
	if zone in [3,8,10,13,15]:
		return 16 + (h >> 15) % 2
	if zone in [5,6,9,12] and chance < 62:
		return 18 + (h >> 11) % 2
	if chance < 49:
		return 5 + (h >> 10) % 3
	return (h >> 14) % 5


static func _rooted(mine, support: Vector2i) -> bool:
	var tile: String = mine.tile(support.x, support.y)
	if tile not in ["rock", "dense"] and tile not in mine.DEPOSITS:
		return false
	var index: int = support.y*mine.width + mine.half_width + support.x
	# Settled basalt holds grass just as it holds the player. If it moves,
	# a replacement block cannot inherit the old roots in the same day.
	return not mine.physics.mount.has(index) and int(mine._holes.get(str(index), -1)) < mine.day


func _spawn(mine, support: Vector2i, form: int, record: bool) -> void:
	if form < 0 or form > 31 or not _rooted(mine, support):
		return
	var hanging := form >= HANGING and form not in [GroveArt.WOOD,GroveArt.TREE]
	var key: int = 2 * (support.y*mine.width + mine.half_width + support.x) + int(hanging)
	if _day.cut.has(str(key)):
		return
	var cell := support + (Vector2i.DOWN if hanging else Vector2i.UP)
	if _occupied.has(cell):
		return
	var stem := Plant.new()
	stem.cell = cell
	stem.support = support
	stem.form = form
	stem.key = key
	stem.variation = absi(hash(Vector3i(support.x,support.y,mine.seed_id)))
	stem.habitat = Habitats.zone_at(cell.x, support.y if hanging else cell.y, mine.seed_id, _sky)
	stem.band = PALETTES[stem.habitat]
	stem.radius = 8.0 if not hanging else 6.0
	stem.root = Vector2(cell * TILE) + Vector2(10, 0 if hanging else TILE)
	if stem.woody():
		stem.height=38 if form==GroveArt.TREE else 18
		stem.radius=14 if form==GroveArt.TREE else 10
		stem.label="灯蜜树" if form==GroveArt.TREE else "浆果灌木"
		if not _day.get("shaken",{}).has(str(key)) and (stem.variation+mine.day)%3!=0:
			stem.meal=HARVEST.get(stem.habitat,"spice")
	elif form>=GroveArt.CURTAIN:
		stem.height=58 if form==31 else 38
		stem.radius=7
		stem.label="垂帘藤"
		if (stem.variation+mine.day)%7==0:
			stem.meal=HARVEST.get(stem.habitat,"spice")
	elif hanging:
		stem.height = [34.0,26.0,35.0,19.0,21.0,21.0,16.0,22.0][form - HANGING]
		stem.label = "垂珠藤" if form in [20,22,26] else "岩生藤"
	elif form >= 18:
		stem.label = "银穗芦"
		stem.height = 14
	elif form >= 16:
		stem.label = "石莲"
		stem.height = 11
	elif form >= 12:
		stem.label = "绒伞菇"
		stem.meal = "cap"
		stem.height = 15
	elif form >= 8:
		stem.label = "星瓣花"
		stem.meal = "spice"
		stem.height = 17
	elif form >= 5:
		stem.label = "卷叶蕨"
		stem.height = 14
	else:
		stem.label = "风纹草"
		stem.height = 10 if form in [0,2] else 14
	if not _standing(mine, stem):
		return
	for i in stem.cells():
		if _occupied.has(cell+Vector2i(0,i if hanging else -i)):return
	plants.append(stem)
	var patch := Vector2i((stem.root / PATCH).floor())
	if not _patches.has(patch):
		_patches[patch] = []
	_patches[patch].append(stem)
	for i in stem.cells():
		var axis:=cell+Vector2i(0,i if hanging else -i)
		_occupied[axis]=stem
		_by_index[axis.y*mine.width+mine.half_width+axis.x]=stem
	if record:
		_day.stems.append((key << 5) | form)


func _within(area: Rect2) -> Array[Plant]:
	# One shared spatial index for render, contact and every weapon type.
	# floor(), rather than integer division, is essential west of x = 0.
	var start := Vector2i((area.position / PATCH).floor())
	var end := Vector2i((area.end / PATCH).floor())
	var local: Array[Plant] = []
	for y in range(start.y, end.y+1):
		for x in range(start.x, end.x+1):
			var patch := Vector2i(x,y)
			if _patches.has(patch):
				for stem: Plant in _patches[patch]:
					if not stem.broken and area.has_point(stem.root):
						local.append(stem)
	return local


static func _standing(mine, plant: Plant) -> bool:
	if plant.broken or not _rooted(mine, plant.support):
		return false
	for i in plant.cells():
		var cell:=plant.cell+Vector2i(0,i if plant.hanging() else -i)
		if mine.solid(cell.x, cell.y) or mine.falling_at(cell.x, cell.y) != "air":
			return false
	return true


func tick(dive, dt: float) -> void:
	_motion = bool(Game.settings.get("motion", true))
	decay.tick(dt)
	_scorch(dive)
	grove.tick(dive,dt)
	var delta: Vector2 = dive.actor - _last
	var speed := delta.x / maxf(dt,.001)
	_last = dive.actor
	var foot: Vector2 = dive.actor + dive.FOOT
	var tile: Vector2i = dive.tile_at(foot)
	if _motion:
		for mob in dive.fauna.mobs:
			if mob.kind == "boss" or not mob.get("wake",false) or absf(mob.vel.x) < 6 or dive.actor.distance_squared_to(mob.p) > 320.0*320.0:
				continue
			var brush: Plant = _occupied.get(dive.tile_at(mob.p))
			if brush and not brush.broken and absf(brush.point().y - mob.p.y) < 14:
				brush.force = clampf(mob.vel.x / 52.0, -.75, .75)
				if not _stirred.has(brush):
					_stirred.append(brush)
	# Only touchable stems and springs already in motion are simulated.
	for y in range(tile.y - 2, tile.y + 2):
		for x in range(tile.x - 1, tile.x + 2):
			var plant: Plant = _occupied.get(Vector2i(x,y))
			if plant and not plant.broken and not _stirred.has(plant):
				if not plant.woody() and absf(plant.point().x - foot.x) < 17 and absf(plant.point().y - dive.actor.y) < 28:
					_stirred.append(plant)
	for i in range(_stirred.size()-1,-1,-1):
		var stem := _stirred[i]
		if stem.broken or not _standing(dive.cave, stem):
			_stirred.remove_at(i)
			continue
		var dx := foot.x - stem.root.x
		var target := stem.force
		stem.force = 0.0
		if not stem.woody() and absf(dx) < 15 and absf(stem.point().y - dive.actor.y) < 22:
			var direction := signf(speed) if absf(speed) > 3 else signf(stem.lean)
			if is_zero_approx(direction):
				direction = -signf(dx)
			var force := .42 + .58 * minf(1.0, absf(speed) / 62.0)
			target = direction * force * (1.0 - smoothstep(7, 15, absf(dx)))
		_flex(stem, target, dt)
		if is_zero_approx(target) and absf(stem.velocity) < .05 and absf(stem.lean) < .012:
			stem.lean = 0.0
			stem.velocity = 0.0
			_stirred.remove_at(i)
	_drift(dive.cave, dt)


func _flex(stem: Plant, target: float, dt: float) -> void:
	if not _motion:
		stem.lean = target * .42
		stem.velocity = 0.0
		return
	var k := 17.0 if stem.form >= HANGING else (22.0 if stem.form >= 8 else 25.0)
	var remain := minf(dt, .15)
	while remain > 0.0:
		var step := minf(remain, 1.0/120.0)
		stem.velocity += ((target - stem.lean) * k*k - stem.velocity * k*.84) * step
		stem.lean = clampf(stem.lean + stem.velocity * step, -1.15, 1.15)
		remain -= step


func _drift(mine, dt: float) -> void:
	for i in range(_bits.size()-1,-1,-1):
		var bit := _bits[i]
		bit.life -= dt
		bit.vel.y += 98.0 * dt
		bit.at += bit.vel * dt
		var cell := Vector2i((bit.at / TILE).floor())
		if bit.life < 0 or mine.solid(cell.x,cell.y):
			_bits.remove_at(i)
		elif mine.fluid_level(cell.x,cell.y) > .3:
			bit.vel *= exp(-dt*6)


func _shake(dive,stem:Plant,hand:bool)->void:
	if not _stirred.has(stem):_stirred.append(stem)
	stem.velocity=16 if dive.actor.x<stem.root.x else -16
	if stem.meal.is_empty():return
	if not _day.has("shaken"):_day.shaken={}
	_day.shaken[str(stem.key)]=true
	var id:=stem.meal
	stem.meal=""
	dive.view.burst(stem.point(),FRUIT[stem.band],9,32)
	if hand:
		dive.award(id,1,stem.point())
	else:
		dive._store(stem.root-Vector2(0,5),"fruit",{id:1})
		for cache in dive.caches:
			if cache.kind=="fruit" and cache.x==stem.cell.x and cache.y==stem.cell.y:
				cache.band=stem.band
				cache.released=dive.elapsed
				cache.direction=signf(stem.root.x-dive.actor.x)
				cache.drop=stem.height*.63
				break
	Sound.fx("bell")


func _cut(stem:Plant)->void:
	stem.broken=true
	_day.cut[str(stem.key)]=int(_day.day)+(2 if stem.meal.is_empty() and stem.form<8 else 3)
	for i in stem.cells():
		var axis:=stem.cell+Vector2i(0,i if stem.hanging() else -i)
		_occupied.erase(axis)
		_by_index.erase(axis.y*int(_day.width)+int(_day.width)/2+axis.x)


func _scorch(dive)->void:
	# Flow wakes both arriving parcels and newly tainted neighbours. On
	# load sample resting pools once too. Never traverse the whole planet.
	var mine=dive.cave
	var changed:Dictionary=mine.physics.liquid if _loaded else mine.physics._awake
	_loaded=false
	for i:int in changed:
		var stem:Plant=_by_index.get(i)
		if not stem or stem.woody() or stem.broken:continue
		var cell:=Vector2i(i%mine.width-mine.half_width,i/mine.width)
		var hit:=Decay.contact(mine,cell,stem.root,stem.height,stem.hanging())
		if not hit.is_finite():continue
		# Consume the original claim before any effects. No edible yield,
		# quest progress, journal discovery or reward for an ambient kill.
		_cut(stem)
		var hot:bool=mine.tile(cell.x,cell.y)=="lava"
		if stem.hanging():
			decay.start(dive,hit,stem.root,stem.height,true,hot,stem.variation)
		else:
			var pose:=clampi(roundi(stem.lean*4.0)+4,0,8)
			var frame:=Vector2i((stem.form%4)*9+pose,stem.band*5+stem.form/4)
			var src:=Rect2(Vector2(frame*Vector2i(56,48))+BIAS,Vector2(56,44))
			decay.start(dive,hit,stem.root,stem.height,false,hot,stem.variation,BLOOM,src,Vector2(28,22))


func _sever(dive, stem: Plant, point: Vector2, collect: bool,hand:=false,crushed:=false) -> void:
	if stem.broken:
		return
	grove.rouse(dive,"root"+str(stem.key))
	if stem.woody() and not crushed:
		_shake(dive,stem,hand)
		return
	# Record the cut before issuing an award. A full pack makes a crate
	# and still consumes the same bloom. Removing the ledge has no yield.
	_cut(stem)
	var tint: Color = LEAF[stem.band]
	var close: bool = dive.actor.distance_squared_to(point) <= 340.0*340.0
	if _motion and close:
		for i in range(9):
			if _bits.size() >= 72:
				break
			var direction := float((stem.variation+i*157)%100) / 100 * PI - PI
			var col: Color = FRUIT[stem.band] if i%3==0 and not stem.meal.is_empty() else tint
			_bits.append({"at":point, "vel":Vector2.from_angle(direction)*(24 + (i*7)%32),
					"life":.27 + (i%4)*.079, "tint":col, "spin":float(i * 7)})
	elif close:
		dive.view.burst(point, tint, 3, 14)
	if collect and not stem.meal.is_empty():
		dive.award(stem.meal,1,point)


func _touch(dive, stem: Plant, cell: Vector2i) -> Vector2:
	var point := stem.point()
	if stem.height > TILE and cell != dive.NONE:
		point.y = clampf(point.y,cell.y*TILE+2,(cell.y+1)*TILE-2)
	elif stem.height > TILE:
		point.y=clampf(dive.actor.y,stem.root.y+2,stem.root.y+stem.height-1) if stem.hanging() else clampf(dive.actor.y,stem.root.y-stem.height+1,stem.root.y-2)
	return point


func _reachable(dive, plant: Plant, point: Vector2) -> bool:
	return _standing(dive.cave,plant) and dive.actor.distance_squared_to(point) <= REACH*REACH and dive.rope.clear(dive.actor, point, Vector2.ONE*.45)


func use(dive, cell: Vector2i) -> bool:
	var choice: Plant
	var best := INF
	var nearest: bool = cell == dive.NONE
	for stem in _within(Rect2(dive.actor, Vector2.ZERO).grow(REACH+60.0)):
		if nearest and stem.woody() and stem.meal.is_empty():continue
		if not nearest and stem != _occupied.get(cell):
			continue
		var point := _touch(dive,stem,cell)
		var distance: float = point.distance_squared_to(dive.actor)
		if distance > REACH*REACH or not _reachable(dive,stem,point):
			continue
		var score := distance + (1800.0 if stem.meal.is_empty() else 0.0)
		if score < best:
			choice = stem
			best = score
	if not choice:
		return false
	_sever(dive,choice,_touch(dive,choice,cell),true,true)
	Sound.fx("swing")
	return true


func tip(cell: Vector2i) -> String:
	var dive = _owner.get_ref()
	var stem: Plant = _occupied.get(cell)
	if not dive or not stem or not _standing(dive.cave,stem):
		return ""
	if stem.woody():
		return stem.label+"\n"+("按 E 采摘或攻击摇落  ·  "+Game.item_name(stem.meal) if not stem.meal.is_empty() else "果实未熟  ·  无法砍倒")
	var note := "靠近按 E 或左键剪取" if not stem.meal.is_empty() else "近身挥刃或左键割除"
	var reward := "  ·  "+Game.item_name(stem.meal) if not stem.meal.is_empty() else ""
	return stem.label + reward + "\n" + note


func strike(dive, origin: Vector2, tip_point: Vector2, ranged: bool, assisted:=false) -> void:
	# Pulse range ends at the first monster or solid. A blade checks each
	# plant in the rendered fan independently against the actual rock.
	var reach := origin.distance_to(tip_point)
	if reach < .01:
		return
	var direction := (tip_point-origin)/reach
	var extent := Rect2(origin, Vector2.ZERO).expand(tip_point).grow(61.0 if ranged else reach + 61.0)
	if not assisted and dive.life and not dive.fauna.boss_active:
		_specimens(dive,origin,direction,reach,ranged,false)
	for stem in _within(extent):
		var samples:=ceili(stem.height/8.0)
		for i in samples:
			var point:=stem.point((i+.5)/samples)
			if _hits(dive,origin,direction,reach,ranged,point,stem.radius) and _standing(dive.cave,stem):
				_sever(dive,stem,point,true)
				break


static func _hits(d,origin:Vector2,axis:Vector2,reach:float,ranged:bool,point:Vector2,radius:float)->bool:
	var v:=point-origin
	if ranged:
		if v.dot(axis)<-2 or v.dot(axis)>reach or absf(v.cross(axis))>radius*.74:return false
	else:
		var spoke:=axis.rotated(clampf(axis.angle_to(v),-Weapons.BLADE_HALF,Weapons.BLADE_HALF))
		var nearest:=spoke*clampf(spoke.dot(v),0,reach)
		if v.distance_squared_to(nearest)>radius*radius or not d.rope.clear(origin,origin+nearest,Vector2.ONE*.45):return false
	return d.rope.clear(origin,point,Vector2.ONE*.45)


static func _specimens(d,origin:Vector2,axis:Vector2,reach:float,ranged:bool,explosion:bool)->void:
	for j in range(d.life.actors.size()-1,-1,-1):
		var m:Dictionary=d.life.actors[j]
		if not m.awake or m.kind!=0 or not d.surveyed(d.tile_at(m.p)):continue
		if explosion:
			if m.p.distance_squared_to(origin)<reach*reach and d.fauna._visible(origin,m.p):d.life.take(d,j,false)
		elif _hits(d,origin,axis,reach,ranged,m.p,m.size.x*.5):
			d.life.take(d,j,true)


func blast(dive, center: Vector2, radius: float) -> void:
	if dive.life and not dive.fauna.boss_active:_specimens(dive,center,Vector2.ZERO,radius,false,true)
	for plant in _within(Rect2(center,Vector2.ZERO).grow(radius+60.0)):
		if center.distance_squared_to(plant.point()) < radius*radius and dive.rope.clear(center,plant.point(),Vector2.ONE*.45):
			_sever(dive,plant,plant.point(),false)


func crush(dive, cell: Vector2i) -> void:
	var plant: Plant = _occupied.get(cell)
	if plant and not plant.broken:
		_sever(dive,plant,plant.point(),false,false,true)


## Gather just the living blooms already visited for this camera pass.
## The dimmer and layered foreground remain above the reflected light.
var _lights:Array[Plant]=[]


func illuminate(c:CanvasItem,cam:Vector2,t:float)->void:
	for stem in _lights:
		Bloom.plant(c,stem.root-cam,stem,t if _motion else 0.0)


func paint(c: CanvasItem, cam: Vector2, t: float) -> void:
	_lights.clear()
	var dive = _owner.get_ref()
	if not dive:
		return
	var box := Rect2(cam - Vector2(20,60),Vector2(520,375))
	for stem in _within(box):
		if not _standing(dive.cave,stem):
			continue
		var root := stem.root - cam
		if stem.form>=8:_lights.append(stem)
		if stem.form>=GroveArt.WOOD:
			GroveArt.paint(c,root,stem,t if _motion else 0.0)
			continue
		if stem.form >= HANGING:
			Ledge.sprig(c, root - Vector2(10,0), stem, stem.form-HANGING, t, stem.lean)
			continue
		var tint := Color("bccbd1") if dive.cave.fluid_level(stem.cell.x,stem.cell.y) > .28 else Color("f4f8f4")
		_sprite(c,root,stem,tint,false)
	decay.paint(c,cam,_motion)


static func _sprite(c: CanvasItem, root: Vector2, stem: Plant, tint: Color, front: bool) -> void:
	var pose := clampi(roundi(stem.lean*4.0)+4,0,8)
	var cell := Vector2i((stem.form%4)*9+pose,stem.band*5+stem.form/4)
	var source := Vector2(cell*Vector2i(56,48)) + BIAS
	if front:
		c.draw_texture_rect_region(BLOOM,Rect2(root-Vector2(14,6),Vector2(28,6)),Rect2(source+Vector2(0,32),Vector2(56,12)),tint)
	else:
		c.draw_texture_rect_region(BLOOM,Rect2(root-Vector2(14,22),Vector2(28,24)),Rect2(source,Vector2(56,48)),tint)


func foreground(c: CanvasItem, cam: Vector2, t: float) -> void:
	var dive = _owner.get_ref()
	if not dive:
		return
	grove.paint(c,cam,t)
	# Only the near blades cross the boots. Keep the dashboard, rope and
	# creature telegraphs clear. The water and fog passes still cover them.
	for stem in _stirred:
		if stem.form >= 8 or stem.broken or not _standing(dive.cave,stem):
			continue
		if absf(stem.root.x-dive.actor.x)<16 and absf(stem.root.y-dive.actor.y-9)<6:
			_sprite(c,stem.root-cam,stem,Color("d1dbd9"),true)
	for bit in _bits:
		var p: Vector2 = (bit.at-cam).snapped(Vector2.ONE*.5)
		var a := Vector2.from_angle(t*12+bit.spin).snapped(Vector2.ONE*.5)
		c.draw_line(p-a*1.5,p+a*1.5,Color("152633"),1.6)
		c.draw_line(p-a,p+a,bit.tint,1.0)
