extends Node
## Run with -- --film=/absolute/directory to sample the first 19m of the
## live drill with hostiles removed. The material fixture runs separately.
const Dive=preload("res://game/world/expedition.gd")
const DT:=1.0/60
var d
var checks:=0
var errors:=0
var directory:=""
var frame:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		errors+=1


func _rig(x:=0)->void:
	Game.new_game("story",42)
	Game.s.gear.rope=2
	Game.s.site_x=x
	Game.go("base")
	Game.start_dive()
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	d.fauna.mobs.clear()


func _probe()->void:
	_rig()
	var c=d.cave
	var cell:=Vector2i(0,0)
	var index:int=c.half_width
	var soft:float=c.hardness(0,0)
	c._grid[index]="dense"
	var dense:float=c.hardness(0,0)
	check(dense>soft*2,"Distinct compression")
	c._grid[100*c.width+index]="dense"
	check(c.hardness(0,100)>dense,"Depth pressure")
	var seconds:float=d.impact.seconds(d,cell)
	Game.s.gear.drill=3
	var motor:float=d.impact.seconds(d,cell)
	Game.s.protection.bit=3
	var bit:float=d.impact.seconds(d,cell)
	check(seconds>motor and motor>bit,"Motor speed and carbide grade both affect the cut")
	Game.s.gear.drill=1
	Game.s.protection.bit=0
	d.aim=Vector2.DOWN
	d._drill(.12)
	check(d.drill_part>0 and d.impact.pieces.size()>0,"Visible contact")
	check(d.impact._contact.distance_to(Vector2(10,0))<.01,"Debris originates on the surface")
	d._drill(.18)
	check(c.tile(0,0)=="dense","Dense stone resists the same stroke")
	d._drill(seconds)
	check(c.tile(0,0)=="air" and Game.s.bag.is_empty(),"Break without adding blocks to inventory")
	check(d.impact.pieces.size()>=20,"Break spray")
	for i in 50:d.impact.tick(d,DT)
	check(d.impact.pieces.is_empty(),"Transient debris expires")
	c._grid[index]="bedrock"
	for i in 80:
		d.impact.tick(d,DT)
		d._drill(DT)
	check(d.impact._blocked and d.drill_part==0.0 and c.tile(0,0)=="bedrock","Bedrock rejects drilling")
	check(not d.impact.pieces.is_empty(),"Deflection sparks")
	for item in d.impact.pieces:check(item.role==d.impact.SPARK,"No mineral fragments from a denied strike")
	c._grid[index]="gate"
	d._drill(1.0)
	check(d.impact._blocked and c.tile(0,0)=="gate" and d.drill_part==0,"Sealed door resists")
	for y in range(47,51):c._grid[y*c.width+index]="air"
	d.rope.setup(c,Vector2(10,48*20-9),120,[])
	d._drill(.1)
	check(d.impact._blocked and d.drill_cell==Vector2i(0,48),"Air beneath grade barrier still deflects")
	check(is_equal_approx(d.impact._contact.y,960.0),"Deflect at grate plane")
	d.free()


func _descend()->void:
	# Only the crash-site outcrop guarantees copper on a vertical descent.
	_rig(0)
	var took:=0
	var hits:=0
	var peak:=0
	var last:=""
	for tick in 2400:
		var down:=tick>=12
		d.advance(DT,0,down,false,Vector2.DOWN if down else Vector2.ZERO)
		peak=maxi(d.impact.pieces.size(),peak)
		if last!=d.impact._surface:
			last=d.impact._surface
			print("tick ",tick," depth ",d.depth," material ",last)
		if d.impact._blocked:hits+=1
		if not directory.is_empty() and (tick%5 in [0,2]):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(directory.path_join("%04d.png"%frame))
			frame+=1
		took=tick
		if hits>=75:break
	print("Shaft ticks ",took," peak ",peak," chips, hits ",hits," depth ",d.depth)
	check(peak>10 and peak<=d.impact.MAX_PIECES,"Bounded spray")
	check(d.depth==48 and d.impact._blocked and d.drill_part==0.0,"Real first drill grade cannot puncture the lower bed")
	check(Game.s.stats.get("mined",0)>2 and Game.count("ore",true)>0,"Resources still collected")
	d.free()


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--film="):directory=arg.trim_prefix("--film=")
	if directory!="":DirAccess.make_dir_recursive_absolute(directory)
	_probe()
	await _descend()
	await Sound.shutdown()
	print("BIT · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
