extends Node
const Dive=preload("res://game/world/expedition.gd")
var errors:=0
var checks:=0
var d
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		errors+=1

func pool(kind:String,depth:float)->void:
	var cave=d.cave
	for y in range(10):
		for x in range(-1,2):
			var i:int=y*cave.width+x+cave.half_width
			if y>=3:cave.physics.liquid[i]=240
			else:cave.physics.liquid.erase(i)
			cave._grid[i]=kind if y>=3 else "air"
	d.rope.setup(cave,Vector2(10,-9),24,[])
	d.rope.move_axis(1,depth+9)
	d.vel=Vector2.ZERO
	d._braked=false
	d._update_position()

func move(frames:int,down:=false)->void:
	for i in frames:
		d._step_body(1.0/60,0,down,false)
		d._update_position()

func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://liquids-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.new_game("story")
	Game.go("base")
	Game.start_dive()
	d=Dive.new()
	add_child(d)
	d.set_physics_process(false)
	pool("water",125)
	check(d.submerged and d.immersion==1,"Head and boots submerged")
	d._breathe(.5)
	check(is_equal_approx(d.oxygen,d.air_max-1),"Submerged breathing")
	move(180)
	print("Water rest ",d.actor," v ",d.vel," displacement ",d.immersion)
	check(absf(d.actor.y-60)<3 and absf(d.vel.y)<5 and not d.submerged,"Float at surface")
	move(60,true)
	check(d.actor.y>112 and d.submerged,"Powered descent")
	var y:float=d.actor.y
	d.jet_held=true
	move(25)
	check(d.actor.y<y-20 and d.jet_fuel<1.5,"Submerged thrust")
	d.jet_held=false
	pool("swamp",125)
	move(60)
	check(d.actor.y>95 and d.actor.y<125,"Viscous lift")
	pool("lava",51)
	d._breathe(.02)
	check(d.hp==d.hp_max and d.exposure=="air","Dry feet")
	d.rope.move_axis(1,.5)
	d._update_position()
	d._breathe(.02)
	check(d.hp==d.hp_max-13 and not d.submerged,"Boot contact burns")
	d._breathe(.02)
	check(d.hp==d.hp_max-13,"No per-frame burn")
	d._tick_timers(.82)
	d._breathe(.02)
	check(d.hp==d.hp_max-26,"Sustained damage")
	_filter()
	_starvation()
	d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("IMMERSION · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))


func _filter()->void:
	d.invincible=0.0
	d.hp=d.hp_max
	pool("swamp",54)
	check(d.exposure=="swamp" and not d.submerged,"Boots in poison, intake above water")
	_breaths(70)
	check(d.hp==d.hp_max-5 and d.ambience.poisoned,"Boots corrode even with a dry intake")
	check(not d.submerged and d.ambience.corrosion==5,"Skin contact uses half dose")
	d.ambience._dose=0.
	d.invincible=99.
	for level in 4:
		Game.s.protection.mask=level
		d.oxygen=150.0
		d.hp=d.hp_max
		var hp:float=d.hp
		pool("swamp",125)
		_breaths(300)
		var rate:float=2.0+d.Outfit.FILTER[level]
		check(is_equal_approx(d.oxygen,150.0-5.0*rate),"Toxic oxygen rate at mask "+str(level))
		check(d.ambience.poisoned and d.ambience.filtering==(level>0),"Filter detects liquid")
		check(d.hp==hp-[45,25,10,0][level],"Graded liquid protection during combat immunity")
		check(d.invincible>0,"Poison cannot reset combat immunity")
		print("Toxin L",level," · HP ",d.hp," O2 ",snappedf(d.oxygen,.01))
	pool("water",125)
	_breaths(70)
	check(not d.ambience.poisoned and not d.ambience.filtering,"Clear water purges toxin")
	Game.s.protection.mask=0
	d.hp=9
	pool("swamp",125)
	_breaths(61)
	check(d.hp==0 and d.death_cause=="毒水侵蚀","Toxin is lethal under sustained exposure")


func _breaths(n:int)->void:
	for i in n:
		d._tick_timers(1.0/60.0)
		d._breathe(1.0/60.0)
		d.field_kit.tick(d,1.0/60.0)
		d.ambience.tick(d,1.0/60.0)


func _starvation()->void:
	d.free()
	Game.new_game("story")
	Game.go("base")
	Game.start_dive()
	_mount()
	for i in 360:
		if d.depth>=5:break
		d.advance(1.0/60,0,true,false,Vector2.DOWN)
	check(d.depth>=5,"Reach dry starter tunnel")
	d.oxygen=0.0
	d.hp=d.hp_max
	d.invincible=0.0
	for i in 36:d._breathe(1.0/60)
	check(is_equal_approx(d._oxygen_starved,.6),"60 hundredths of deprivation")
	d.sync_save()
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Restore oxygen-depleted dive from disk")
	d.free()
	_mount()
	check(is_equal_approx(d._oxygen_starved,.6),"Save retains deprivation timer")
	for i in 10:d._breathe(1.0/60)
	check(d.hp==d.hp_max-11,"First hit arrives on the original schedule")
	d.oxygen=1.0
	d._breathe(1.0/60)
	check(d._oxygen_starved==0,"New oxygen cancels pending damage")
	d.oxygen=0
	d.sync_save()
	Game.s.dive.erase("starved")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Legacy dive without oxygen counter")
	d.free()
	_mount()
	check(d._oxygen_starved==0 and d.hp==d.hp_max-11,"Old saves resume with a fresh timer")


func _mount()->void:
	d=Dive.new()
	add_child(d)
	d.set_physics_process(false)
