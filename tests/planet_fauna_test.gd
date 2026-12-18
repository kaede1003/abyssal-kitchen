extends Node
## Verify actual planet selection, then hold the floor and loadout constant
## to compare each committed attack with its counter in the combat lab.
const Native=preload("res://game/world/planet_fauna.gd")
const Trial=preload("res://tests/combat_lab/trial.gd")
const Dive=preload("res://game/world/expedition.gd")
const Notes=preload("res://game/field/note_records.gd")
const DT:=1.0/60
var checks:=0
var failures:=0
var shots:=""

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func _real(index:int)->void:
	var kind:String=Native.KINDS[index]
	var code:String=Native.SPECIES[kind]
	var seed_id:=42+index
	Game.new_game("endless",seed_id)
	check(Native.native(Game.s)==kind,"Endless selection")
	check(Game.start_dive(),"Begin on "+kind)
	var d:=Dive.new()
	add_child(d)
	d.set_physics_process(false)
	var count:=0
	for m in d.fauna.mobs:
		if m.kind not in Native.KINDS:continue
		var p:=d.tile_at(m.p)
		print("Seed ",seed_id," ",m.kind," at ",p)
		check(m.kind==kind and p.y>=14,"Only local deep encounters")
		check(d.cave.Habitats.zone_at(p.x,p.y,d.cave.seed_id,Game.s.climate)==Game.Records.row(code).zone,"Each native body remains in its habitat")
		check(not d.cave.solid(p.x,p.y) and not d.cave.sites.pieces.has(p),"Open natural den")
		count+=1
	check(count>0 and count<=3,"Local roster")
	check(not Notes.encountered(code),"Native encounter still hidden")
	for animal in d.life.actors:check(animal.id!=code,"No passive double")
	d.sync_save()
	var saved:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	check(Game.storage._valid(saved),"All native combat state serializes")
	Game.s=saved
	d.free()
	d=Dive.new()
	add_child(d)
	d.set_physics_process(false)
	check(d.fauna.mobs.filter(func(m):return m.kind==kind).size()==count,"Restore original actors once")
	d.free()

func _capture(tag:String)->void:
	if shots.is_empty():return
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(tag+".png"))==OK,"Shot "+tag)

func _trial(index:int,dodge:bool)->void:
	var kind:String=Native.KINDS[index]
	var code:String=Native.SPECIES[kind]
	var d:=Trial.new()
	d.configure({"target":"crab","count":1,"distance":3.5,"pilot":"manual","armor":4,"weapon":"pulse","level":4})
	add_child(d)
	d.fauna.mobs.clear()
	Game.s.biome=index
	var p:=d.tile_at(d.target_at)
	var slot:={"id":code,"x":p.x,"y":p.y}
	Game.s.world.continent={"version":1,"routes":2,"story":false}
	Game.s.world.life={"roster":[slot],"taken":{}}
	Native.install(d,slot,kind)
	check(d.fauna.mobs.size()==(3 if kind=="skater" else 1),"Real contact bodies")
	var first:Dictionary=d.fauna.mobs[0]
	var hp:=d.hp
	var vulnerable:=false
	var launched:=false
	var saved:=false
	for i in 235:
		if i==61 and dodge and kind=="sun_tail":
			var wall:=d.tile_at(d.actor.lerp(first.p,.5))
			d.cave._put(wall.x,wall.y,"bedrock")
		if (not saved and first.state=="sight") or (i==111 and kind=="fruit_ape"):
			var record:Array=Game.storage._as_ints(JSON.parse_string(JSON.stringify(d.fauna.packed(),"",false,true)))
			var bodies:=d.fauna.mobs.size()
			var expires:float=first.timer
			var at:Vector2=first.target
			var fruit:Array=first.fruit.duplicate(true)
			d.fauna.mobs.clear()
			d.fauna.setup(d,record,true)
			first=d.fauna.mobs[0]
			check(d.fauna.mobs.size()==bodies and first.target.is_equal_approx(at) and is_equal_approx(first.timer,expires),"Same committed cast after resume")
			if i==111:check(not fruit.is_empty() and first.fruit==fruit,"Airborne fruit survives a reload")
			saved=true
		d.step({"winch":dodge and i>=61 and kind!="sun_tail"})
		launched=launched or first.state in ["sear","throw","skating"]
		vulnerable=vulnerable or first.exposed>0
		if i==63 and not dodge:await _capture(kind+"-mark")
		if i==(107 if kind!="skater" else 98) and not dodge:await _capture(kind+"-cast")
		if i==114 and dodge:await _capture(kind+"-counter")
	check(saved and launched,"Not a harmless idle specimen")
	print(kind," dodged ",dodge," damage ",hp-d.hp," bonus ",first.bonus)
	check((hp==d.hp)==dodge,"Actual counter and contact "+kind)
	if dodge:
		check(vulnerable,"Avoidance opens a weakness")
		if kind=="fruit_ape":
			check(d.caches.size()==1 and d.caches[0].items.get("D039",0)==1,"A volley cannot duplicate its spill")
	else:
		for i in 500:
			if d.fauna.mobs.is_empty():break
			d.step({"shot":d.fauna.assist(Vector2.RIGHT),"assist":true})
		check(d.fauna.mobs.is_empty() and Game.s.world.life.taken.has(code),"Defeat all bodies once")
		check(Game.count("D"+code.substr(1),true)==1 and Game.s.book.seen.has(code),"One species payout")
		check(Notes.build(Game.Records.row(code)).note==Native.INFO[kind],"Counter in the notebook")
	d.free()

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	if DisplayServer.get_name()!="headless":shots=OS.get_environment("NATIVE_SHOTS")
	if not shots.is_empty():DirAccess.make_dir_recursive_absolute(shots)
	Game.new_game("story")
	check(Native.native(Game.s)=="","Keep the crash site intact")
	var old:=Game.s.duplicate(true)
	old.mode="endless"
	old.world.continent={"version":1,"story":false}
	check(Native.native(old)=="","No retrofit into old worlds")
	for i in 3:
		_real(i)
		await _trial(i,false)
		await _trial(i,true)
	await Sound.shutdown()
	print("NATIVE FAUNA · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
