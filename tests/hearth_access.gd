extends "res://tests/planet_sites_test.gd"
## Every vault has its own real collision map. Separate the geometry sweep
## from longer runs which play the puzzle, stove ignition and waves in order.
const Keys=preload("res://tests/district_site_inputs.gd")
const Hearth=preload("res://game/world/hearth.gd")
var planet_id:=0
var total:=0
var lit:=0
var fronts:=0
var played:=0
var unique:Dictionary={}
var rules:Dictionary={}

func start_field(area:int)->void:
	if planet_id:Game.new_game("endless",planet_id)
	else:Game.new_game("story",42)
	Game.go("base")
	Game.s.repaired=3
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":1}
	for key in Game.s.gear:Game.s.gear[key]=4
	if area>0:check(Game.move_district(area),"Move to field %d"%area)
	Game.s.site_x=20
	check(Game.start_dive(),"Start at the east winch")
	_mount()
	d.fauna.mobs.clear()
	check(d.hearth.rooms.size()==32,"32 hearths in field %d"%area)

func winch(cell:Vector2i)->void:
	var p:Vector2=d.center_of(cell)
	check(d.rope.fits(p),"Free approach "+str(cell))
	d.rope.setup(d.cave,p,Game.attr("rope"),[])
	d.vel=Vector2.ZERO
	d.grounded=true
	d._braked=false
	d._update_position()
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()

func click(at:Vector2)->void:
	var e:=InputEventMouseButton.new()
	e.position=d.get_global_transform_with_canvas()*((at-d.view.cam)*3.0)
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	d._input(e)
	d._unhandled_input(e)
	e.pressed=false
	d._input(e)

func _shield(r:Dictionary,label:String)->void:
	# Put one temporary fallen block between the robot and an already
	# surveyed hearth, entirely within ignition range. Both ways in must
	# still use the physical line of sight, even while the map remembers it.
	var p:Vector2i=r.chest-Vector2i(r.dir,0)
	var old:String=d.cave.tile(p.x,p.y)
	var target:Vector2=d.center_of(r.chest)
	winch(p-Vector2i(r.dir,0))
	check(d.fauna._visible(d.actor,target) and d.actor.distance_to(target)<=45,"No obstruction "+label)
	d.cave._put(p.x,p.y,"rock")
	check(not d.fauna._visible(d.actor,target),"Blocked line "+label)
	check(not d.hearth.light(d) and not d.hearth.light(d,target),"No ignition through rock "+label)
	d.cave._put(p.x,p.y,old)

func _clear_path(r:Dictionary,label:String)->void:
	# This sweep starts immediately after the mechanism. Latch the doors
	# and drill only the breakable obstacles on the way to the chest.
	if not r.state.open:d.cave.sites._open(d,r)
	var p:Vector2i=r.entry
	while p!=r.chest:
		if d.cave.solid(p.x,p.y):
			check(d.cave.hardness(p.x,p.y)>0,"Drillable obstacle "+label)
			d.cave.dig(p.x,p.y)
		p.x+=r.dir
	winch(r.chest-Vector2i(r.dir,0))
	check(d.rope.clear(d.center_of(r.entry),d.actor),"Open passage "+label)
	check(d.cave.sites.use(d,r.chest) and r.state.looted,"Physical chest "+label)

func _access(area:int,r:Dictionary)->void:
	var label:="%d %s"%[area,r.id]
	var target:Vector2=d.center_of(r.chest)
	var button:=target-Vector2(0,19)
	var index:int=r.chest.y*d.cave.width+r.chest.x+d.cave.half_width
	total+=1
	var foot:int=index+d.cave.width
	check(d.cave.physics.mount.has(foot) and d.cave.tile(r.chest.x,r.chest.y+1)=="site_wall","Anchored chest plinth "+label)
	check(not r.state.looted and not d.hearth.light(d,target),"Closed chest "+label)
	var from_entry:bool=not planet_id and r.id=="R002" and area in [1,3,7]
	if from_entry:
		winch(r.entry-Vector2i(r.dir,1))
		for i in 820:
			if Keys.step(d,r,i):break
		check(r.state.open and r.state.looted,"Player-driven puzzle "+label)
		played+=1
	else:_clear_path(r,label)
	check(d.surveyed(r.chest) and d.sight.visible[index]!=0,"Discovered and in line of sight "+label)
	check(d.fauna._visible(d.actor,target) and d.rope.fits(target),"Reachable hearth "+label)
	check(d.hearth.tip(d,button).contains("遗灶"),"Hover the raised icon "+label)
	if total%2:press(KEY_Y)
	else:click(button)
	check(d.hearth.task.get("id","")==r.id,"Activate "+label)
	if d.hearth.task.is_empty():return
	lit+=1
	check(not d.hearth.light(d,target),"Only one ignition "+label)
	check(d.hearth.chart.size()==Hearth.ROUNDS,"Full itinerary "+label)
	unique[str(d.hearth.chart)]=true
	for step in d.hearth.chart:rules[step[0]]=true
	if from_entry:
		for i in 42:d.advance(STEP)
	else:d.hearth.tick(d,.65)
	if d.hearth.task.get("waves",0)>0:fronts+=1
	else:print("BLOCKED ",label," ",r.chest)
	d.hearth._clear(d)
	if r.id=="R002":_shield(r,label)
	check(not d.hearth.tip(d,target).is_empty(),"Cancellation keeps hearth "+label)
	# The previous bay is still known, but not actionable from a dark tunnel.
	winch(Vector2i(-40 if r.chest.x>0 else 40,-1))
	check(d.surveyed(r.chest) and not d.sight.visible[index],"Seen but now fogged "+label)
	check(d.hearth.tip(d,button).is_empty() and not d.hearth.light(d,button),"Fog and distance block "+label)
	Game.s.bag={}

func _field(area:int)->void:
	start_field(area)
	for r in d.cave.sites.rooms:_access(area,r)
	print("FIELD ",area," lit ",lit," fronts ",fronts," errors ",errors)
	d.free()

func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://hearth-access-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	var limit:=24
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--planet="):planet_id=arg.trim_prefix("--planet=").to_int()
		if arg.begins_with("--limit="):limit=arg.trim_prefix("--limit=").to_int()+1
	for area in limit:_field(area)
	check(total==limit*32 and lit==total,"Every hearth can be lit")
	check(fronts==total,"A first wave can enter every bay")
	if not planet_id and limit==24:check(played==3,"Three real entrances")
	check(rules.size()==8,"Every hazard family")
	print("Planet ",planet_id if planet_id else 42," · ",lit," chambers, ",fronts," first waves")
	print("HEARTHS ",lit," distinct ",unique.size()," cycle floor seconds ",Hearth.CYCLE*Hearth.ROUNDS*lit)
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("HEARTH ACCESS · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
