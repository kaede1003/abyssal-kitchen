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
	check(not d.cave.hollows.is_empty(),"Story hollows exist for compatibility")
	if not d.cave.hollows.is_empty():
		var arc:Dictionary=d.cave.hollows[0]
		for cand in d.cave.hollows:
			if int(cand.well)==int(Game.s.site_x) and int(cand.mouth.y)<int(arc.mouth.y) or int(arc.well)!=int(Game.s.site_x):
				arc=cand
		var mouth:Vector2i=arc.mouth
		Game.s.site_x=mouth.x
		for ry in range(0,mouth.y+1):
			if d.cave.solid(mouth.x,ry):d.cave.dig(mouth.x,ry)
		var surface:=Vector2((mouth.x+0.5)*d.TILE,-d.FOOT.y)
		d.rope.setup(d.cave,surface,Game.attr("rope"),[[d.center_of(mouth).x,d.center_of(mouth).y]])
		d.current.setup(d,{})
		check(d.current.flow(d)==0 and not d.current.riding(),"No wind current active on hollow mouth")
		for i in 20:
			d.advance(DT,int(arc.side))
		check(not d.current.riding() and d.current.packed().is_empty(),"Steering never enters wind ride")
		d.sync_save()
		check(not Game.s.dive.has("wind"),"sync_save never writes wind state")
		var position:Vector2=d.actor
		Game.s.dive.wind={"x":mouth.x,"y":mouth.y,"next":1,"brace":0.0,"steer":int(arc.side)}
		var disk:=Game.storage.write(1,Game.s,true)
		if check(disk and Game.read_slot(1),"Legacy wind save slot round trip"):
			d.free()
			mount()
			check(d.actor.is_equal_approx(position),"Same position after reload")
			check(not d.current.riding() and d.current.packed().is_empty(),"Legacy wind save never restores a wind ride")
			d.sync_save()
			check(not Game.s.dive.has("wind"),"Resave clears legacy wind key")
			for row in [{},{"x":0,"y":1,"next":-1},{"x":[],"y":1,"next":1},{"x":1,"y":2,"next":3,"brace":INF}]:
				Game.s.dive.wind=row
				check(not Game.storage._valid(Game.s),"Reject malformed current state")
	d.free()
	await Sound.shutdown()
	print("WIND RESUME · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
