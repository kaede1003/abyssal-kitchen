extends Node
## Record two controlled immersion trials in actual generated basins.
## Isolate liquid response by disabling hostile spawns and rigging a local winch.
const Dive=preload("res://game/world/expedition.gd")
var d
var frame:=0
var folder:String

func _pool(kind:String)->Vector2i:
	var best:=Vector2i.ZERO
	var high:=-1
	for y in range(10,44):
		for x in range(-42,43):
			if d.cave.tile(x,y)!=kind or d.cave.tile(x,y-1)!="air":continue
			var score:=0
			for dx in range(-5,6):
				for dy in range(-4,3):
					if d.cave.tile(x+dx,y+dy)==("air" if dy<0 else kind):score+=1
			for dy in [-1,-2,-3]:
				if d.cave.tile(x,y+dy)!="air":score-=100
			for dy in [1,2]:
				if d.cave.tile(x,y+dy)==kind:score+=30
			if score>high:
				best=Vector2i(x,y)
				high=score
	return best

func _ready()->void:
	Game.test_mode=true
	folder=OS.get_environment("SHOTS")
	if folder.is_empty():folder="user://liquids"
	DirAccess.make_dir_recursive_absolute(folder)
	for kind in ["water","lava"]:
		Game.new_game("story")
		Game.go("base")
		Game.s.protection={"bit":5,"lamp":3,"shell":3}
		Game.start_dive()
		d=Dive.new()
		d.size=Vector2(1440,810)
		add_child(d)
		d.set_physics_process(false)
		d.fauna.mobs.clear()
		var cell:=_pool(kind)
		print("Trial ",kind," at ",cell)
		var start:Vector2=d.center_of(cell+Vector2i.UP*3)
		d.rope.setup(d.cave,start,84,[])
		d._update_position()
		d.view._focus=d.view._target()
		d._braked=false
		d.suspended=true
		for tick in (300 if kind=="water" else 180):
			var down:bool=tick>=24 and tick<(88 if kind=="water" else 54)
			var reel:bool=tick>=(246 if kind=="water" else 119)
			d.advance(1.0/60,0,down,reel)
			if tick%30==0:print(tick," ",d.exposure," ",d.actor.y," ",d.hp)
			if (tick%5) in [0,2] and DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				var img:=get_viewport().get_texture().get_image()
				img.save_png(folder.path_join("fluid%04d.png"%frame))
				frame+=1
		d.free()
	await Sound.shutdown()
	get_tree().quit()
