extends "res://tests/depth_events.gd"
## A matched exposure experiment, not a story scene. Only the basin and
## initial deployment are fixtures. The same walk, dive and powered exit
## use real 60 Hz physics, finite liquid, suit wear, lighting and HUD.
const Recorder=preload("res://tests/story_recorder.gd")
const WATERLINE:=35
const SURFACE:=WATERLINE*20.
const TOTAL:=580
var film:=Recorder.new()
var level:=0


func _rock(x:int,y:int)->String:
	# A shaft and a pair of shallow banks around a bowl-shaped, sealed pool.
	if x==0 and y<WATERLINE-1:return "air"
	if y<WATERLINE-8+int(absf(sin(x*.51))*2.):return "rock"
	var bed:=WATERLINE-1
	if x in range(2,11):
		bed=WATERLINE+6-maxi(0,absi(x-6)-2)
	elif x< -2:bed-=mini(5,(-x-1)/3)
	elif x>15:bed-=mini(5,(x-13)/3)
	if y<bed:
		return "swamp" if y>=WATERLINE else "air"
	if y in [bed+1,bed+2] and (x in [-4,-3,-2,14,15,16]):return "crystal"
	if y==bed+2 and x in range(4,8):return "ore"
	return "rock"


func _basin()->void:
	var c=d.cave
	# Clear unrelated combat and interactables from the lab, keeping the
	# real habitat, atmospheric layers, physics solver and cable in place.
	d.fauna.mobs.clear()
	d.life.actors.clear()
	c.sites.rooms.clear()
	c.sites.pieces.clear()
	d.shops.sites.clear()
	d.ambience.vents.clear()
	for x in range(-16,30):
		for y in range(0 if x==0 else WATERLINE-12,WATERLINE+10):
			var cell:int=y*c.width+x+c.half_width
			var kind:=_rock(x,y)
			c._grid[cell]=kind
			c.physics.liquid.erase(cell)
			c.physics.falling.erase(cell)
			if kind=="swamp":c.physics.liquid[cell]=c.physics.FULL
			if kind in ["air","swamp"]:c.volume.cut(cell)
			else:c.volume.place(cell)
			c._changed(cell)
	d.rope.setup(c,Vector2(10,-9),Game.attr("rope"),[])
	d.rope.move_axis(1,SURFACE-20.)
	d._braked=false
	d._update_position()
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	d.rope.hose.advance(d.rope,0.,d.facing,false,false)
	check(d.rope.fits(d.actor) and not d.wet(),"Standing on the near bank")


func _swim(tick:int)->void:
	var x:float=d.actor.x
	var y:float=d.actor.y-SURFACE
	d.jet_held=false
	if tick<45:d.advance(DT)
	elif tick<238:
		d.advance(DT,1 if x<170. else 0,x>46. and y<55.)
	elif tick<322:
		d.advance(DT,-1 if x>107. else 0,y<32.)
	elif tick<428:
		d.advance(DT,1 if x<199. else 0,y<39.)
	else:
		d.jet_held=tick<487 and y> -59.
		d.advance(DT,1 if x<287. else 0)


func _watch()->void:
	Game.new_game("story",42)
	Game.go("base")
	Game.s.protection={"bit":3,"lamp":2,"jet":3,"mask":level}
	Game.s.gear.rope=4
	Game.s.gear.oxygen=2
	Game.s.site_x=0
	if not check(Game.start_dive(),"Deploy"):return
	mount()
	_basin()
	film.mark("Swamp · filter "+str(level))
	var hits:=0
	var wet_ticks:=0
	var breathing:=0
	var bubbles:=0
	var stray:=0
	var dry_since:=-1
	var on_shore:=-1
	var lost:=0.
	for tick in TOTAL:
		var hp:float=d.hp
		var wet:bool=d._vent_wet
		var touching:bool=d.wet()
		_swim(tick)
		if d.hp<hp:
			hits+=1
			lost+=hp-d.hp
			print("TOXIN ",level," hit ",tick," HP ",d.hp)
		if d.wet():wet_ticks+=1
		if d._vent_wet:breathing+=1
		elif wet:
			dry_since=tick
			film.mark("Intake clears the surface")
		if touching and not d.wet():on_shore=tick
		if dry_since>=0 and not d._vent_wet and d._bubble_time>0.:stray+=1
		for bit in d.view._pieces:
			if not bit.has("fluid"):continue
			if d._vent_wet:bubbles+=1
			# View.tick has already aged a newly emitted bubble by one DT.
			# Older bubbles may finish rising under the surface after exit.
			if dry_since>=0 and bit.life>.7-1.5*DT:stray+=1
		if trace and tick%30==0:print("SWIM ",tick," ",d.actor," ",d.vel," ",d.intake," jet ",d.jet_fuel," hp ",d.hp)
		if film.due(DT):
			await film.sample()
			if film.recording and not shots.is_empty() and tick in [59,199,395,455]:
				check(get_viewport().get_texture().get_image().save_png(shots.path_join("mask%d-%03d.png"%[level,tick]))==OK,"Review image")
		if d.hp<=0 or film.done():break
	check(wet_ticks>270 and breathing>230 and bubbles>0,"Real immersion and exhalation")
	check(stray==0 and dry_since>0 and on_shore>=dry_since,"No new bubbles after leaving")
	check(not d.wet() and d.grounded and d.actor.x>=260. and not d.ambience.poisoned,"Rest on far bank")
	check(hits==0 and lost==0. if level==3 else hits>=4 and lost>=36.,"Mask changes the actual dose")
	print("TOXIN RESULT ",JSON.stringify({"level":level,"hp":d.hp,"hits":hits,"air":snappedf(d.oxygen,.01),"wet":wet_ticks,"vent":breathing,"exit":dry_since,"shore":on_shore,"stray":stray,"pos":str(d.actor),"frames":film.frames}))
	d.free()


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://toxin-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mask="):level=arg.trim_prefix("--mask=").to_int()
		if arg=="--trace":trace=true
		if arg.begins_with("--shots="):
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	if check(level in [0,3] and film.open(self),"Open recorder "+film.error):
		await _watch()
		check(await film.close(),"Finalize clip "+film.error)
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("TOXIN WATCH · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
