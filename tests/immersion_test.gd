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
	d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("IMMERSION · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
