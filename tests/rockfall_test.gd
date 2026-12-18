extends Node2D
## Proof for a mixed, connected overhang. Cut one neck, then sample the
## world renderer after it has started accelerating, before the first impact.
const Cave=preload("res://game/world/caverns.gd")
var cave:=Cave.new()
var time:=0.0
var failures:=0
var count:=0

func check(ok:bool,msg:String)->void:
	count+=1
	if not ok:
		failures+=1
		push_error(msg)

func _draw()->void:
	var cam:=Vector2(0,240)
	cave.render(self,cam,cam+Vector2(205,124),time)
	cave.foreground(self,cam,cam+Vector2(205,124),time)

func _ready()->void:
	Game.test_mode=true
	Game.new_scenario("story",42)
	scale=Vector2(3,3)
	cave.day=1
	cave.seed_id=42
	cave.gate=Vector2i(36,44)
	cave.vault=cave.gate+Vector2i(0,8)
	cave._world={}
	cave._holes={}
	cave._grid.resize(cave.width*(cave.depth+1))
	cave._grid.fill("rock")
	cave._put(0,0,"bedrock")
	for x in range(1,23):
		for y in range(13+absi(x-12)/6,25-absi(x-12)/6):
			cave._put(x,y,"air")
	var mass:=["..rddr.","rrrdrrr","rdrrrrr",".rrrrr.","..rr..."]
	var blocks:=0
	for y in mass.size():
		for x in 7:
			if mass[y][x]==".":continue
			blocks+=1
			cave._put(x+8,y+14,"dense" if mass[y][x]=="d" else "rock")
	cave._put(11,13,"rock")
	cave.volume=Cave.Relief.new(cave._grid,cave.width,cave.gate,42)
	cave.physics=Cave.Strata.new()
	cave.physics.native_roots(cave)
	cave.physics.setup(cave,{})
	var record:=OS.get_environment("ROCK_SHOTS")
	for tick in 130:
		if tick==25:cave.dig(11,13)
		cave.step(1.0/60)
		time+=1.0/60
		if tick==49:
			var center:=cave.width*15+cave.half_width+11
			check(cave.physics.falling.size()==blocks,"One support releases the entire formation")
			var art:=Cave.Artwork.new()
			if not cave.physics.falling.is_empty():
				center=cave.physics.falling.keys()[0]
				var offset:int=cave.physics.falling[center].offset
				for key in cave.physics.falling:
					check(art._joined(cave.physics.falling,key,offset),"Shared outer contour")
					check(not art._joined(cave.physics.falling,key,offset+20),"Sheared rocks get separate rims")
		if not record.is_empty():
			queue_redraw()
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(record.path_join("block%03d.png"%tick))
	check(cave.physics.falling.is_empty(),"No stuck overhang")
	check(cave.physics.placed.size()==4,"Only compact basalt survives")
	await Sound.shutdown()
	print("ROCKFALL · %d checks | %d failed"%[count,failures])
	get_tree().quit(int(failures>0))
