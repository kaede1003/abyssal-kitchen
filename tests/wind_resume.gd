extends "res://tests/depth_events.gd"


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://glide-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.new_game("story",107)
	Game.s.site_x=-100
	Game.s.gear.rope=4
	Game.go("base")
	check(Game.start_dive(),"Launch")
	mount()
	var side:=0
	for i in 1100:
		side=d.current.flow(d)
		if side:break
		d.advance(DT,0,true,false,Vector2.DOWN)
	check(side!=0,"Find a real, illuminated current")
	if side:
		for i in 46:
			var old:Vector2=d.actor
			d.advance(DT,side)
			check(d.rope.clear(old,d.actor) and old.distance_to(d.actor)<7.,"Body sweep without teleport")
			check(d.rope.length<=d.rope.max_length+.01 and d.rope.anchor.distance_to(d.actor)<=d.rope.reach+.01,"Tether")
		d.sync_save()
		check(d.current.riding() and Game.s.dive.has("wind"),"A current is active at save time")
		var position:Vector2=d.actor
		var motion:Dictionary=d.current.packed()
		var disk:=Game.storage.write(1,Game.s,true)
		d.advance(DT,side)
		var expected:Vector2=d.actor
		if check(disk and Game.read_slot(1),"Slot round trip"):
			d.free()
			mount()
			check(d.actor.is_equal_approx(position),"Same position at bend")
			check(d.current.packed()==motion,"Same heading and cursor")
			d.advance(DT,side)
			check(d.actor.is_equal_approx(expected),"Same next tick")
			d.advance(DT)
			check(not d.current.riding(),"Release control to drop out")
			d.sync_save()
			check(not Game.s.dive.has("wind"),"No stale cursor")
			for row in [{},{"x":0,"y":1,"next":-1},{"x":[],"y":1,"next":1},{"x":1,"y":2,"next":3,"brace":INF}]:
				Game.s.dive.wind=row
				check(not Game.storage._valid(Game.s),"Reject malformed current state")
	d.free()
	await Sound.shutdown()
	print("WIND RESUME · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
