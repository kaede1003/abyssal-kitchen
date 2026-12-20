extends "res://tests/immersion_test.gd"
## Keep the immersion fixture's pool and real tether. Compare the visible
## bubble silhouette with both the changing water table and the sound cue.
const DT:=1./60.


func _beads()->Array:
	return d.view._pieces.filter(func(p):return p.has("fluid"))


func _fluid(kind:String)->void:
	pool(kind,85.)
	d.view._pieces.clear()
	Sound._last_time.erase("bubble")
	d._bubble_time=0.
	d.elapsed=0.
	d._breathe(DT)
	check(_beads().size()==1 and _beads()[0].fluid==kind,"Submerged breath uses "+kind)
	check(Sound._breath_voice!=null,"Start diver's exhalation")
	# The muzzle leaves the fluid before the hull. The underwater trail
	# is independent, but neither another breath nor its cue may start.
	d.rope.move_axis(1,-27.)
	d._update_position()
	check(not d.submerged and d.exposure==kind,"Only the boots remain wet")
	check(Sound._breath_voice==null,"Surface cuts the breath voice")
	d._breathe(DT)
	check(_beads().size()==1,"No new breath at the waterline")
	d.view._pieces.clear()
	d.view.bubbles(d.actor,kind)
	d.view.bubbles(Vector2(10,61),kind)
	check(_beads().is_empty(),"Neither a dry point nor a clipped rim emits")
	# Simulate an actual outward stroke. The old submerged flag was true
	# at the start of movement, but is false before the frame is painted.
	pool(kind,66.1)
	d.view._pieces.clear()
	d.vel=Vector2(0,-165.)
	d.wake_delay=0.
	d._step_body(1./30.,0,false,false)
	d._update_position()
	d._breathe(DT)
	check(not d.submerged and _beads().is_empty(),"No stale movement bubbles on exit")
	d.view.bubbles(Vector2(10,66),kind)
	check(_beads().size()==1,"Valid underwater bubble")
	for frame in 18:
		d.view.tick(DT)
		for bit in _beads():check(bit.p.y>=62.5,"Silhouette stays under surface")
	check(_beads().is_empty(),"Bubbles pop before their natural lifetime")
	pool(kind,75.)
	d.view._pieces.clear()
	d.view.bubbles(Vector2(10,74),kind)
	check(_beads().size()==1,"Emit before drainage")
	var at:Vector2=_beads()[0].p
	d.cave.physics.liquid.erase(3*d.cave.width+d.cave.half_width)
	check(not d.view.bubble_fits(at,kind),"Draw rejects a drained tile immediately")
	d.view.tick(DT)
	check(_beads().is_empty(),"Tick removes drained particles")
	var key:int=3*d.cave.width+d.cave.half_width
	d.cave.physics.liquid[key]=120
	check(not d.view.bubble_fits(Vector2(10,71),kind) and d.view.bubble_fits(Vector2(10,75),kind),"Partial depth")
	d.cave.physics.liquid[key]=240
	d.cave.physics.liquid[key+1]=48
	check(not d.view.bubble_fits(Vector2(16,66),kind),"Interpolated bank is lower than physics center")
	pool(kind,80.)
	d.view._pieces.clear()
	d.view.bubbles(Vector2(10,71),kind)
	d.cave._grid[key]="swamp" if kind=="water" else "water"
	d.view.tick(DT)
	check(_beads().is_empty(),"No color carry-over across reacting liquids")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://breath-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.new_game("story")
	Game.go("base")
	Game.start_dive()
	d=Dive.new()
	add_child(d)
	d.set_physics_process(false)
	Sound.set_levels(.5,0.,1.)
	for kind in ["water","swamp"]:_fluid(kind)
	# Water above a toxic layer. Boots and air intake intentionally differ.
	pool("water",76.)
	var bottom:int=4*d.cave.width+d.cave.half_width
	d.cave._grid[bottom]="swamp"
	d._update_position()
	d.view._pieces.clear()
	Sound._last_time.erase("bubble")
	d._bubble_time=0.
	d._breathe(DT)
	check(d.intake=="water" and d.exposure=="swamp","Mixed liquid fixture")
	check(_beads().size()==1 and _beads()[0].fluid=="water","Mouth color takes priority over boots")
	check(Sound._breath_voice!=null,"Own cue is playing")
	d.show_card("return")
	d.start_recall()
	check(Sound._breath_voice==null,"Recall cuts breathing")
	# The same sample is shared with fish and cutscenes. Surfacing should
	# not stop a different voice using it.
	Sound._last_time.erase("bubble")
	Sound.fx("bubble")
	var group:=Sound._voices.filter(func(v):return v.playing and v.stream==Sound._one_shots["bubble"])
	Sound.stop_breath()
	check(not group.is_empty() and group[0].playing,"Keep unrelated wildlife cues")
	d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("BUBBLES · ",checks," checks | ",errors," failed")
	get_tree().quit(int(errors>0))
