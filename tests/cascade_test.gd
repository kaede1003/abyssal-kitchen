extends Node2D
## Controlled chamber. The same production dig(), solver, meshes, foreground
## pass and player contact query are used here as in an ordinary expedition.
## Pass -- --film=/absolute/directory to record the camera at 30 fps.
const Cave=preload("res://game/world/caverns.gd")
const OFFSET:=12
const PLAN:=[
	"rrrrrrrrrrrrrrrrrrrrrrrr",
	"rr..rrrr..rr....rr...rrr",
	"r.........rr..........rr",
	"rwwwwwwwwwrrsssssssssssr",
	"rwwwwwwwwwrrsssssssssssr",
	"rrrrrrrrrrrrssssrrrssrrr",
	"r.rr.rr...rrrrrrrr.rrrrr",
	"r...........r..........r",
	"rr.................r..rr",
	"r...r...........r.....rr",
	"rr.....r...rr..rr......r",
	"rr.........rr.........rr",
	"rrrwwwwwwwrrrrssssssssrr",
	"rrrrrrrrrrrrrrrrrrrrrrrr"]
var cave
var time:=0.0
var errors:=0
var checks:=0
var folder:=""

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		if errors<8:push_error(label)
		errors+=1

func make_field(magma:bool=false)->void:
	cave=Cave.new()
	cave.seed_id=42
	cave.day=1
	cave.gate=Vector2i(34,44)
	cave.vault=cave.gate+Vector2i(0,8)
	cave._grid.resize(cave.width*(cave.depth+1))
	cave._grid.fill("bedrock")
	cave._world={}
	cave._holes={}
	var codes:={".":"air","r":"rock","w":"water","s":"swamp","l":"lava"}
	if magma:codes["s"]="lava"
	for y in PLAN.size():
		check(PLAN[y].length()==24,"Plan width "+str(y))
		for x in PLAN[y].length():cave._put(x,OFFSET+y,codes[PLAN[y][x]])
	cave.volume=Cave.Relief.new(cave._grid,cave.width,cave.gate,cave.seed_id)
	cave.physics=Cave.Strata.new()
	cave.physics.native_roots(cave)
	for cell in [Vector2i(4,9),Vector2i(7,10),Vector2i(15,10),Vector2i(16,10),Vector2i(17,6),Vector2i(6,5),Vector2i(21,6)]:
		cave.physics.mount[(cell.y+OFFSET)*cave.width+cell.x+cave.half_width]=true
	cave.physics.setup(cave,{})

func _draw()->void:
	if cave==null:return
	var cam:=Vector2(0,OFFSET*20+5)
	var light:=cam+Vector2(247,177)
	cave.render(self,cam,light,time)
	cave.foreground(self,cam,light,time)

func mass()->Dictionary:
	var result:={"water":0,"swamp":0,"lava":0}
	for i in cave.physics.liquid:result[cave._grid[i]]+=cave.physics.liquid[i]
	var spent:Dictionary=cave.physics.reaction.measures
	result.water+=spent.tainted+spent.boiled
	result.swamp+=spent.toxic_vapour-spent.tainted
	result.lava+=spent.cooled
	return result

func _ready()->void:
	Game.test_mode=true
	Game.new_scenario("story",42)
	Sound.set_levels(0,0,0)
	scale=Vector2(3,3)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--film="):
			folder=arg.trim_prefix("--film=")
			DirAccess.make_dir_recursive_absolute(folder)
	make_field("--lava" in OS.get_cmdline_user_args())
	var initial:=mass()
	var flights:=0
	var impacts:=0
	for k in 300:
		if k==20:cave.dig(4,OFFSET+5)
		if k==55:cave.dig(15,OFFSET+6)
		if k==120:cave.dig(8,OFFSET+5)
		if k==142:cave.dig(19,OFFSET+6)
		if k==176:cave.dig(15,OFFSET+10)
		cave.step(1.0/60.0)
		time=(k+1)/60.0
		check(initial==mass(),"Fluid conservation "+str(k))
		for i in cave.physics.liquid:
			var span=cave.physics.stream(i)
			if span==null:continue
			var point:=Vector2(i%cave.width-cave.half_width,i/cave.width)*20
			if span.landing:impacts+=1
			if not span.falling:continue
			flights+=1
			for y in [1,9,17]:
				var edges:Vector2i=span.section(y)
				for x in [0,6,10,14,19]:
					var actual:bool=cave.fluid_at(point+Vector2(x+.5,y+.5))==cave._grid[i]
					check(actual==(edges.x<=x and x<edges.y),"Wetted span disagrees with rendered jet")
			if span.free_head or span.free_tip or span.left_lip or span.right_lip:continue
			check(span.section(19).y-span.section(19).x<20,"Drawn shelf in thin air")
			var next=cave.physics.stream(i+cave.width)
			if next and next.end>0:
				check(next.section(0)==span.section(19),"Gap between adjacent stream sections")
		if not folder.is_empty() and k%2==0 and (not "--preview" in OS.get_cmdline_user_args() or k in [2,36,60,80,100,140,162,198,260]):
			queue_redraw()
			await RenderingServer.frame_post_draw
			check(get_viewport().get_texture().get_image().save_png(folder.path_join("flow%04d.png"%(k/2)))==OK,"Capture")
	check(flights>100 and impacts>10,"Continuous jet and surface response")
	print("CASCADES · %d checks, %d falling, %d impacts | %d failed"%[checks,flights,impacts,errors])
	await Sound.shutdown()
	get_tree().quit(int(errors>0))
