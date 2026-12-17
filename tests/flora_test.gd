extends Node
## Exercise the ordinary seed-42 shaft and deterministic contact physics.
## Run headless or append -- /absolute/directory on a display for captures.
const Dive = preload("res://game/world/expedition.gd")
const Flora = preload("res://game/world/dive_flora.gd")
const STEP := 1.0/60.0
var d
var checks := 0
var errors := 0
var shots := ""


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 12:
			push_error(what)


func _enter() -> void:
	d = Dive.new()
	d.size = Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func _start(seed_id := 42) -> void:
	if seed_id == 42:
		Game.new_game("story",seed_id)
	else:
		Game.new_scenario("story",seed_id)
	_check(Game.s.seed_id==seed_id,"Actual requested planet")
	Game.go("base")
	_check(Game.start_dive(),"New cave")
	_enter()


func _reload() -> void:
	d.sync_save()
	var copy: Dictionary = Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	_check(Game.storage._valid(copy),"Snapshot passes the real save validator")
	d.free()
	Game.s = copy
	_enter()


func _shot(file: String) -> void:
	if shots.is_empty():
		return
	d.view.queue_redraw()
	d.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_check(img.save_png(shots.path_join(file+".png")) == OK,file)


func _at(x: int,y: int):
	return d.flora._occupied.get(Vector2i(x,y))


func _day() -> void:
	d._finish(false)
	d.free()
	_check(Game.start_dinner(),"Surface service")
	Game.finish_dinner({"served":1})
	_check(Game.start_dive(),"Another day")
	_enter()


func _down() -> void:
	for i in 140:
		d.advance(STEP,0,true,false,Vector2.DOWN)
		if d.grounded and d.depth>=6:
			break
	for i in 105:
		d.advance(STEP,0,false,false,Vector2.ZERO,d.fauna.assist(Vector2.LEFT),true)


func _meadow() -> void:
	_start()
	_down()
	print("Intro garden total ",d.flora.plants.size(),"   day ",Game.s.day)
	for plant in d.flora.plants:
		if absi(plant.cell.x)<8 and plant.cell.y < 9:
			print(plant.cell, " ",plant.label," active ",not plant.broken)
	await _shot("01-before")
	var grass = _at(1,6)
	var cap = _at(2,6)
	_check(grass!=null and grass.form==1,"First brush appears beside the winch")
	_check(cap!=null and cap.meal=="cap","First edible mushroom appears near the sluice")
	if not grass or not cap:
		d.free()
		return
	_check(d.flora.tip(cap.cell).contains(Game.item_name("cap")),"Hover names the harvest")
	var bent := 0.0
	for i in 40:
		d.advance(STEP,1)
		if grass.lean>bent:
			bent=grass.lean
		if i==11:
			await _shot("02-bend")
		if d.actor.x > 49:
			break
	_check(bent>.65 and not grass.broken,"Crossing bends grass without cutting it")
	var recoil := 0.0
	for i in 58:
		d.advance(STEP)
		recoil=minf(grass.lean,recoil)
		if i==6:await _shot("03-recoil")
	_check(recoil<-.08 and absf(grass.lean)<.022,"Grass springs past rest then settles")
	print("Blade bend ",bent," recoil ",recoil," settled ",grass.lean)
	var before := Game.count("cap",true)
	var terrain: String = d.cave.tile(2,7)
	d._cursor = (cap.point()-d.view.cam)*3.0
	d._cursor_valid = true
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed=true
	d._unhandled_input(click)
	_check(cap.broken and Game.count("cap",true)==before+1,"Left click harvest reaches the bag")
	_check(d.cave.tile(2,7)==terrain and not d._left_held,"Harvest spares the floor")
	_check(not d.flora.use(d,cap.cell),"One drop per root")
	_check(d.flora.tip(cap.cell).is_empty(),"Cut plant leaves no tooltip")
	await _shot("04-cut")
	d.advance(STEP,0,false,false,Vector2.ZERO,Vector2.LEFT)
	_check(grass.broken,"Weapon contact cuts grass")
	await _shot("05-sweep")
	var expected:Dictionary=Game.s.bag.duplicate(true)
	var roster:Array=Game.s.world.flora.stems.duplicate()
	_reload()
	_check(Game.s.world.flora.stems==roster and Game.s.bag==expected,"Same-day roster and inventory round-trip")
	_check(not _at(1,6) and not _at(2,6),"Reload cannot restore claims")
	var controls := []
	# A returning journal plant has priority over ordinary brush. Follow
	# additional unoccupied stems so regrowth itself remains mandatory.
	for plant in d.flora.plants:
		if plant.form < 5 and plant.support.y < 40 and controls.size() < 9:
			controls.append(plant)
			d.flora.crush(d,plant.cell)
	_check(controls.size()==9,"Independent grass regrowth cohort")
	for i in 2:
		_day()
		_check(not _at(2,6),"No fresh mushroom before day four")
		if i==0:
			for plant in controls:
				_check(not d.flora._occupied.has(plant.cell),"Cut groundcover remains dormant after one night")
	_check(not Game.s.world.flora.cut.has(str(grass.key)) and Game.s.world.flora.cut.has(str(cap.key)),"Grass dormancy ends before edible fruit")
	var sites := {}
	for slot in Game.s.world.life.roster:
		sites[Vector2i(int(slot.x),int(slot.y))]=slot.id
	var grown := 0
	for plant in controls+[grass]:
		var present = d.flora._occupied.get(plant.cell)
		if sites.has(plant.cell):
			_check(not present,"No clipping or duplicated harvest under a journal species")
		else:
			_check(present and present.key==plant.key and present.form==plant.form,"Two-night grass regrowth at the original root")
			grown+=1
	_check(grown>=5,"Multiple grass roots actually regrew")
	_day()
	_check(_at(2,6)!=null,"Harvestable mushrooms recover after three nights")
	d.free()


func _contacts() -> void:
	_start()
	_down()
	var cap = _at(2,6)
	if not cap:
		_check(false,"Missing fixture mushroom")
		d.free()
		return
	var grass = _at(1,6)
	var before:Dictionary=Game.s.bag.duplicate(true)
	d.cave._put(1,6,"rock")
	d.flora.strike(d,d.actor,d.actor+Vector2(145,0),true)
	_check(not cap.broken and not d.flora.use(d,cap.cell),"Rock blocks guns and harvest")
	d.cave._put(1,6,"air")
	d.flora.strike(d,d.actor,d.actor+Vector2(28,0),true)
	_check(not cap.broken and grass and grass.broken,"A pulse stops at its true endpoint")
	_check(Game.s.bag==before,"Cutting grass yields no rock or food")
	d.flora.strike(d,d.actor,d.actor+Vector2(58,0),true)
	_check(cap.broken and Game.count("cap",true)==int(before.get("cap",0))+1,"Fruit drops once along a real beam")
	d.free()
	_start()
	_down()
	cap = _at(2,6)
	before = Game.s.bag.duplicate(true)
	d.fauna.explode()
	_check(cap and cap.broken and Game.s.bag==before,"Blast shreds nearby plants without free resources")
	_reload()
	_check(not _at(2,6),"Exploded blooms stay gone")
	d.free()
	_start()
	_down()
	cap = _at(2,6)
	before=Game.s.bag.duplicate(true)
	d.cave.dig(2,7)
	_check(d.flora.tip(Vector2i(2,6)).is_empty(),"No dangling harvest after removing support")
	_check(not d.flora.use(d,Vector2i(2,6)) and Game.s.bag==before,"Mined support never awards flora")
	_reload()
	_check(not _at(2,6),"Unsupported vegetation is gone after reload")
	d.free()


func _press_e() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.pressed = true
	d._unhandled_input(event)


func _capacity() -> void:
	_start()
	_down()
	var cap = _at(2,6)
	_press_e()
	_check(cap and not cap.broken and Game.s.book.seen.has("C001"),"Journal specimen takes priority on E")
	Game.carry("cap",100)
	var before := Game.count("cap",true)
	_press_e()
	_check(cap and cap.broken and Game.count("cap",true)==before,"Full bag does not accept the mushroom twice")
	_check(d.caches.size()==1 and d.caches[0].items.get("cap",0)==1,"One overflow crate at the harvested stem")
	_reload()
	_check(not _at(2,6) and d.caches.size()==1 and d.caches[0].items.get("cap",0)==1,"Crate and claim persisted together")
	var vine = _at(-2,3)
	_check(vine and vine.form>=Flora.HANGING,"Vine present before beam")
	if vine:
		var at: Vector2 = vine.point(.75)
		d.flora.strike(d,d.actor,at,true)
		_check(vine.broken and not d.flora._occupied.has(vine.cell),"The same pulse cuts a hanging runner")
		_reload()
		_check(not _at(-2,3),"Vine remains cut on reload")
	d.free()


func _continent() -> void:
	var seed_id := 1
	while seed_id < 1000 and Dive.Caverns.dimensions(seed_id,false) != Vector2i(353,192):
		seed_id += 1
	_check(seed_id < 1000,"Find a maximum-width and maximum-depth endless map")
	Game.new_game("endless",seed_id)
	Game.go("base")
	_check(Game.start_dive(),"Continuous endless map")
	_enter()
	_check(d.cave.width == 353 and d.cave.depth == 192,"Maximum playable bounds active")
	var west := false
	var east := false
	var deep := false
	var items := []
	for stem in d.flora.plants:
		if stem.cell.x < -75 and not west:
			west = true
			items.append(stem)
		elif stem.cell.x > 75 and not east:
			east = true
			items.append(stem)
		elif stem.cell.y > 120 and not deep and not stem.meal.is_empty():
			deep = true
			items.append(stem)
	_check(west and east and deep,"Vegetation reaches both flanks and below the old bedrock")
	for item in items:
		var local:Array=d.flora._within(Rect2(item.root-Vector2(32,32),Vector2(64,64)))
		_check(item in local and local.size() < 25,"Local spatial lookup at "+str(item.cell))
		d.flora.crush(d,item.cell)
		_check(not d.flora._occupied.has(item.cell),"Cleared a remote root")
	_reload()
	for item in items:
		_check(not d.flora._occupied.has(item.cell) and Game.s.world.flora.cut.has(str(item.key)),"Remote root survived a full-map reload")
	_check(Game.s.world.flora.width == d.cave.width and Game.s.world.flora.depth == d.cave.depth,"Correct save stride")
	_check(d.flora.plants.size() > 300,"Full map has a richer population than the legacy basin")
	print("Endless ",d.cave.width," × ",d.cave.depth,"   stems ",d.flora.plants.size(),"   old and deep claims ",items.size())
	d.free()


func _range_check() -> void:
	var observed := {}
	for seed_id in [1,42,193,1225,18031]:
		_start(seed_id)
		var living := 0
		var edible := 0
		var clusters := {}
		for plant in d.flora.plants:
			living+=1
			edible+=int(not plant.meal.is_empty())
			observed[plant.form]=true
			clusters[plant.habitat]=true
			_check(Flora._standing(d.cave,plant),"Plant footprint and support")
			_check(not d.cave.sites.pieces.has(plant.cell),"No ornament on a lever, door or chest")
			_check(not (plant.cell.y>=d.cave.gate.y and plant.cell.y<=d.cave.vault.y+1 and absi(plant.cell.x-d.cave.gate.x)<=9),"No brush in the guardian arena")
			_check(plant.cell.x!=3 or plant.cell.y!=6,"No plant in the cracked sluice")
		_check(living>60 and edible>4 and edible*3<living,"Vegetation density and rarity")
		print("Planet ",seed_id,"   stems ",living,"   edible ",edible,"   habitats ",clusters.size())
		d.free()
	_check(observed.size()>=24,"Visible variety of grass, flowers, fungus and vines")


func _ready() -> void:
	Game.test_mode=true
	Game.settings.motion=true
	Sound.set_levels(0,0,0)
	if not OS.get_cmdline_user_args().is_empty() and DisplayServer.get_name()!="headless":
		shots=OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(shots)
	await _meadow()
	_contacts()
	_capacity()
	_continent()
	_range_check()
	await Sound.shutdown()
	print("FLORA ",checks," checks, ",errors," failures")
	get_tree().quit(int(errors>0))
