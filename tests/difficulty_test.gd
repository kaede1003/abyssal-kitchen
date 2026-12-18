extends Node
## Isolate the change in pressure from map dimensions and expedition number.
const Dive = preload("res://game/world/expedition.gd")
const Fauna = preload("res://game/world/dive_fauna.gd")
var d
var checks := 0
var errors := 0

func check(ok:bool, label:String)->void:
	checks += 1
	if not ok:
		push_error(label)
		errors += 1

func attach()->void:
	d = Dive.new()
	d.size = Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)

func scaling()->void:
	var current = d.fauna
	var reference = Fauna.new()
	reference.dive = d
	reference._map_depth = d.cave.depth
	reference._edge = d.cave.half_width
	check(current._continental and not reference._continental, "New-world tuning only")
	for species in ["crab","bat","mole","golem","slime","boss"]:
		var previous := 0
		var ratio := 1.0
		for metres in [8,12,26,58,92,115,144]:
			var pos := Vector2i(0,metres)
			var mob:Dictionary = current.add(species,pos)
			var prior:Dictionary = reference.add(species,pos)
			var scale:float = mob.damage_scale/prior.damage_scale
			check(mob.hp>=previous and scale>=ratio-.00001, "Pressure progresses with depth")
			if metres<=12:
				check(mob.hp==prior.hp and scale==1.0, "Shallow starter fights unchanged")
			if metres>=115:
				var target:float = prior.hp * (1.22 if species=="boss" else 1.29)
				check(absf(target-mob.hp)<1.2 and is_equal_approx(scale,1.135), "Capped endurance and damage")
				var faster:float = mob.speed_scale/prior.speed_scale
				check(is_equal_approx(faster,1.0 if species=="boss" else 1.095), "Keep boss tells at original speed")
			previous = mob.hp
			ratio = scale
			current.mobs.erase(mob)
		print(species," at 144 m HP ",previous," damage ratio ",ratio)

func supplies()->void:
	d.hp = 20.0
	d.oxygen = 25.0
	Game.s.consumables.med = 2
	Game.s.consumables.air = 1
	d.use_supply("med")
	check(d.hp==75 and d.repair_wait==4.5, "First repair on stock armour")
	d._tick_timers(.3)
	d.use_supply("med")
	check(d.hp==75 and Game.s.consumables.med==1, "Quick second repair blocked without spending it")
	d.use_supply("air")
	check(d.oxygen==115 and Game.s.consumables.air==0, "Oxygen remains usable")
	d.sync_save()
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1), "Save while recharging")
	d.free()
	attach()
	check(is_equal_approx(d.repair_wait,4.2) and d.hp==75, "Remaining time persists")
	d._tick_timers(4.1)
	d.use_supply("med")
	check(d.hp==75 and Game.s.consumables.med==1, "Reload does not bypass cooldown")
	d._tick_timers(.11)
	d.use_supply("med")
	check(d.hp==100 and Game.s.consumables.med==0, "Second pack available after 4.5s")

func _ready()->void:
	Game.test_mode = true
	Game.storage.folder = "user://pressure-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	Game.new_game("story")
	Game.go("base")
	check(Game.start_dive(),"First dive")
	attach()
	scaling()
	supplies()
	d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("PRESSURE · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
