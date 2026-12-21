extends "res://tests/depth_events.gd"
## Only the hull and tools are pre-configured. Play through the actual
## drill columns: no edited terrain, temporary winches or disabled damage.
const Legacy=preload("res://tests/blind17/legacy.gd")
const Observe=preload("res://tests/blind17/observe.gd")
const Runner=preload("res://tests/blind17/runner.gd")
const Boats=preload("res://game/world/lifeboats.gd")
const Camp=preload("res://game/screen/camp.gd")
const UI=preload("res://game/ui/ui.gd")


func descend(index:int)->bool:
	var p:Vector2=d.lifeboat.anchor
	check(not d.lifeboat.use(d,p),"Not reachable from the surface")
	for i in 4800:
		if d.hp<=0:break
		if d.hp<d.hp_max*.4:key(KEY_1)
		if d.oxygen<24:key(KEY_2)
		if not d.cave.solid(Boats.X[index],Boats.Y[index]) and d.actor.distance_to(p)<15.0:break
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if foe.wake and foe.kind!="boss" and foe.p.distance_to(d.actor)<40 and d.fauna._target_visible(foe,foe.p):
					shot=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
	print(Boats.IDS[index]," actor ",d.actor," goal ",p," hp ",d.hp," air ",d.oxygen," exposure ",d.exposure," t ",d.elapsed)
	if not check(d.actor.distance_to(p)<18.0 and d.hp>0,"Reach life pod "+str(index)):return false
	check(d.lifeboat.tip(d,p).contains(Boats.NAMES[index]),"Identifiable in view")
	key(KEY_E)
	return check(d.lifeboat.phase==1,"Connect to life pod")


func settle(p:Vector2)->void:
	var delta:Vector2=p-d.actor
	var steer:=signi(roundi(delta.x)) if absf(delta.x)>4 else 0
	var reel:=delta.y< -12 and absf(delta.x)<12
	var cut:=Vector2(steer,0.0) if steer else (Vector2.DOWN if delta.y>15 else Vector2.ZERO)
	if delta.y< -14 and not reel:d.jet_tap()
	d.advance(DT,steer,delta.y>16,reel,cut)


func recover(index:int)->bool:
	var p:Vector2=d.lifeboat.anchor
	var snap:Dictionary=d.lifeboat.packed()
	read_back()
	check(d.lifeboat.packed()==snap,"Rescue procedure survives disk")
	if index==0:
		var before:float=d.oxygen
		key(KEY_E)
		check(is_equal_approx(before-d.oxygen,35.0),"Actual oxygen transfer")
	if index==2:
		d.advance(DT,0,false,false,Vector2.ZERO,Vector2.RIGHT)
		d.advance(DT,0,false,false,Vector2.ZERO,Vector2.UP)
		check(d.firing>0 and d.lifeboat.phase==1,"Aiming up after a horizontal shot cannot break a jammer")
	var relays:=Legacy.new()
	for tick in 960:
		var pod=d.lifeboat
		if pod.returning or d.hp<=0:break
		match index:
			1:
				if not pod.lifted:d.jet_tap()
				d.advance(DT,0,pod.lifted)
			2:
				if absf(p.y-d.actor.y)>18:settle(p)
				else:d.advance(DT,0,false,false,Vector2.ZERO,Vector2.UP)
			3:
				# A side overhang can trap the old horizontal drill and
				# winch loop. Follow the two M16 panel hints and aim up
				# through the lip, just as on the campaign route.
				var screen:=Observe.screen(d,181,0,Boats.Y[index],Observe.legacy(d,181))
				Runner.apply(d,relays.step(screen))
		if trace and tick%90==0:print(tick," phase ",pod.phase," at ",d.actor," mark ",pod.marker()," ",d.exposure)
	print("Rescued ",index," phase ",d.lifeboat.phase," actor ",d.actor," air ",d.oxygen," hp ",d.hp)
	if not check(d.lifeboat.returning,"Mechanical release "+str(index)):return false
	d.lifeboat.land(Game,true)
	check(not Game.s.get("crew",{}).has(Boats.IDS[index]),"Death cannot bank a crew member")
	key(KEY_R)
	key(KEY_ENTER)
	for t in 60:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	return check(Game.s.phase=="base" and Game.s.get("crew",{}).has(Boats.IDS[index]),"Recall boards the rescued crew")


func voyage(index:int)->void:
	var c:=Camp.new()
	c.theme=UI.make_theme()
	c.size=UI.RECT.size
	add_child(c)
	c.open_device("journey")
	c.overlay._open(5,index)
	c.overlay._enter()
	check(Game.s.site_x==Boats.X[index] and Game.s.world.district==Boats.PORTS[index],"Fly to legal rescue winch")
	c.free()
	check(Game.start_dive(),"Launch")
	mount()
	if descend(index):
		await photo("crew"+str(index))
		recover(index)
	d.free()
	if Game.s.phase=="base":
		Game.start_dinner()
		var shift:=preload("res://game/food/shift.gd").new()
		shift.begin()
		for t in 1300:
			if shift.d.stage=="report":break
			shift.choose()
			shift.advance(.1)
		Game.finish_dinner(shift.d.report)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://crew-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	Game.new_game("story",42)
	# Preserve the M16 straight-shaft save and its original controls.
	# The alternate layouts and blind inputs run in terminal_crosscut.
	Game.s.world.atlas.erase("gulf")
	Game.s.world.atlas.erase("crosscut")
	Game.go("base")
	Game.s.repaired=3
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3}
	for k in Game.s.gear:Game.s.gear[k]=4
	Expedition.Arsenal.fit(Game.s,"pulse",["ward","overdrive"],4)
	for index in 4:
		if only.is_empty() or only==str(index):
			await voyage(index)
			if failures:break
		else:Game.s.get_or_add("crew",{})[Boats.IDS[index]]=Game.s.total_days
	if not failures:
		check(Boats.full(Game.s) and Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Boats.full(Game.s),"Rescue ending persists")
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("CREW RESCUE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
