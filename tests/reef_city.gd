extends "res://tests/depth_events.gd"
## Arrive from the real western roof of port 8, carrying one or both
## workshop receipts. The two expeditions share a seam, never a reward.
const Drive=preload("res://tests/reef_city_inputs.gd")
const Reef=preload("res://game/world/reef.gd")
var planet:=42
var pick:=0
var kelp:=0
var kiln:=0
var quick:=false


func shot(tag:String)->void:
	if shots.is_empty():return
	for frame in 3:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join("city%d-%d-%s.png"%[planet,pick,tag]))==OK,"Capture "+tag)


func resume()->void:
	d.sync_save()
	var record:Dictionary=d.reef.parts[2].task.duplicate(true)
	check(Reef.valid(Game.s),"Legal city save")
	var bad:Dictionary=Game.s.duplicate(true)
	bad.dive.reef["2"].layer[0]=-999
	check(not Reef.valid(bad),"Reject impossible chamber")
	bad=Game.s.duplicate(true)
	bad.dive.reef["2"].chart=0
	bad.dive.reef["2"].freed=3
	check(not Reef.valid(bad),"No treasure before reading a mural")
	if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Read the expedition"):return
	d.free()
	mount()
	var fresh:Dictionary=d.reef.parts[2].task
	if not check(fresh.size()==record.size(),"Restore all progress"):return
	for k in record:
		if record[k] is float:check(is_equal_approx(fresh[k],record[k]),"Progress "+k)
		else:check(fresh[k]==record[k],"Restore "+k)


func route()->void:
	Game.new_game("story" if planet==42 else "endless",planet)
	Game.go("base")
	Game.s.repaired=2
	Game.s.protection={"bit":7,"lamp":3,"rod":3,"shell":3,"mask":3,"jet":3}
	for k in Game.s.gear:Game.s.gear[k]=4
	Expedition.Arsenal.fit(Game.s,"pulse",[],3)
	check(not Reef.manifest(Game.s)[2].open,"Need the aid of at least one workshop")
	if not check(Game.move_district(Reef.PORT),"Move with two repairs"):return
	var ledger:={}
	if kelp>=0:ledger["0"]={"day":1,"choice":kelp}
	if kiln>=0:ledger["1"]={"day":1,"choice":kiln}
	Game.s.world.atlas.reef=ledger
	var site:Dictionary=Reef.manifest(Game.s)[2]
	site.pick=pick
	Game.s.site_x=site.x
	if not check(Game.start_dive(),"Rope in the city shaft"):return
	mount()
	if not check(d.reef.parts.has(2) and not d.reef.parts.has(3),"King still sealed"):return
	var m=d.reef.parts[2]
	check(not m.use(d,m.anchor) and m.tip(d,m.anchor).is_empty(),"No operation through fog")
	for i in 5800:
		if d.hp<=0 or not d.card.is_empty() or m.live():break
		var aim:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if foe.kind!="boss" and foe.wake and foe.p.distance_to(d.actor)<40 and d.fauna._target_visible(foe,foe.p):
					aim=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if aim.is_zero_approx() else Vector2.ZERO,aim)
	var start:float=d.elapsed
	print("CITY ARRIVE ",planet," ",pick," ",d.actor," rig ",[kelp,kiln]," hp ",d.hp," air ",d.oxygen," t ",d.elapsed," ",m.task)
	if not check(d.hp>0 and m.live() and m.near(d,m.anchor,32.),"Physical arrival"):return
	check(not m.use(d),"Arrival alone yields nothing")
	check(m.tip(d,m.anchor).contains(site.title),"Visible site")
	var times:={}
	var restored:=false
	var peak:=0.
	for i in 2400:
		if not m.live() or d.hp<=0 or not d.card.is_empty():break
		var state:Dictionary=m.task
		var tag:="gate"
		if state.gate>=0:tag="weight"
		if m.charged():tag="gallery"
		if m.known(pick):tag="mural"
		if m.breached(pick):tag="door"
		if state.cargo>=0:tag="return"
		if trace and (not times.has(tag) or i%45==0):print("TRACE ",i," ",tag," ",d.actor-m.anchor," vel ",d.vel," jet ",snappedf(d.jet_fuel,.01)," cut ",d.drill_cell," ",d.exposure," hp ",d.hp," ",state)
		if not times.has(tag):
			times[tag]=snappedf(d.elapsed-start,.001)
			check(m.valid(),"Reachable "+tag)
			await shot(tag)
		if tag=="mural" and not quick and not restored:
			restored=true
			check(not m.use(d,m.true_vault(pick)),"Hidden treasure cannot be claimed remotely")
			resume()
			m=d.reef.parts[2]
		Drive.step(d,site)
		peak=maxf(peak,d.rope.length/20.)
	if not check(d.hp>0 and m.task.returning and m.task.choice==pick,"Deliver at "+str(d.actor)+" "+str(m.task)):return
	check(restored or quick,"Resume the relief")
	check((kelp<0 or kiln<0)==times.has("weight"),"Two workshops bypass the loadstone")
	check(absf(d.actor.x-m.anchor.x)<10 and d.reef.parts.has(3) and d.reef.parts[3].site.city==pick,"Same shaft and live hand-off")
	if not quick:
		resume()
		check(d.reef.parts.has(3) and d.reef.parts[3].site.city==pick,"Restore the carried prize before combat")
	print("CITY TICKS ",planet," ",site.variant," ",pick," ",[kelp,kiln]," ",roundi(start/DT)," ",roundi((d.elapsed-start)/DT)," ",snappedf(d.elapsed,.01)," hp ",d.hp," oxygen ",roundi(d.oxygen)," rope ",snappedf(peak,.01)," ",times)
	d.reef.land(Game,true)
	check(not Reef.manifest(Game.s)[2].done,"No city reward after death")
	key(KEY_R)
	key(KEY_ENTER)
	for i in 100:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	var result:=Reef.manifest(Game.s)
	check(Game.s.phase=="base" and result[2].choice==pick and result[3].open and not result[3].done,"Recall before the boss")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Reef.manifest(Game.s)[3].city==pick,"Carry outcome overnight")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://reef-city-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--quick":quick=true
		if arg.begins_with("--seed="):planet=arg.trim_prefix("--seed=").to_int()
		if arg.begins_with("--pick="):pick=arg.trim_prefix("--pick=").to_int()
		if arg.begins_with("--kelp="):kelp=arg.trim_prefix("--kelp=").to_int()
		if arg.begins_with("--kiln="):kiln=arg.trim_prefix("--kiln=").to_int()
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	await route()
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("REEF CITY · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
