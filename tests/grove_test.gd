extends Node
## Exercise real generated plants with a test winch. No hand-placed crops or
## enemy spawns. Optional --shots=PATH for native frames.
const Dive=preload("res://game/world/expedition.gd")
const Art=preload("res://game/world/grove_art.gd")
const DT:=1.0/60.0
var d
var errors:=0
var checks:=0
var shots:=""


func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(note)


func _enter()->void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func _reload()->void:
	d.sync_save()
	var state:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	check(Game.storage._valid(state),"Snapshot ledger")
	d.free()
	Game.s=state
	_enter()


func _at(cell:Vector2i)->void:
	d.rope.setup(d.cave,d.center_of(cell),220,[])
	d._update_position()
	d.life.tick(d,DT)
	d.view._focus=d.view._target()
	d.view.tick(DT)
	d.hud.tick(DT)


func _photo(label:String)->void:
	if shots.is_empty():return
	for i in 2:await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	check(img.save_png(shots.path_join(label+".png"))==OK,"Capture "+label)


func _garden()->void:
	var home:=Vector2i(-2,6)
	_at(Vector2i(-1,6))
	check(d.life.tip(home).contains("提灯菇"),"Exact C001 at the west ledge")
	d.flora.strike(d,d.actor,d.actor+Vector2.LEFT*36,false,true)
	check(not Game.s.world.life.taken.has("C001"),"Enemy assist spares the specimen")
	await _photo("before")
	d.advance(DT,0,false,false,Vector2.ZERO,Vector2.LEFT)
	for i in 3:d.advance(DT)
	check(Game.s.world.life.taken.has("C001") and Game.count("D001",true)==1,"Real blade cuts C001")
	await _photo("after")
	d.fauna.attack(Vector2.LEFT,false,false)
	check(Game.count("D001",true)==1,"No duplicate sample")
	_reload()
	check(Game.s.world.life.taken.has("C001") and Game.count("D001",true)==1,"No reroll")


func _fruit()->void:
	var bush
	var tree
	var vine
	var best:=-1
	var forms:={}
	var fertile:=0
	var plain:=0
	var neighbors:=0
	for plant in d.flora.plants:
		forms[plant.form]=int(forms.get(plant.form,0))+1
		if plant.form>=30:
			if plant.meal.is_empty():plain+=1
			else:fertile+=1
			var next=d.flora._occupied.get(plant.cell+Vector2i.RIGHT)
			if next and next.form>=30:neighbors+=1
			if plant.form==31 and not plant.meal.is_empty():vine=plant
		elif plant.form==Art.WOOD and not plant.meal.is_empty():
			bush=plant
		elif plant.form==Art.TREE and not plant.meal.is_empty():
			var count:=0
			for stem in d.flora._within(Rect2(plant.root-Vector2(105,96),Vector2(210,112))):
				if stem.form>=30:count+=1
			if count>best:
				best=count
				tree=plant
	print("Garden ",forms," ripe vines ",fertile," plain ",plain," adjacent ",neighbors)
	check(tree!=null and bush!=null and vine!=null and plain>fertile and neighbors>50,"Clustered curtains and fruiting crowns")
	if not tree or not bush or not vine:return
	for stem in [tree,bush]:
		var cell:Vector2i=stem.cell
		var place:=cell+Vector2i.LEFT if not d.cave.solid(cell.x-1,cell.y) else cell+Vector2i.RIGHT
		_at(place)
		var pick:String=stem.meal
		var label:String="tree" if stem==tree else "bush"
		print(label," ",cell," ",pick," score ",best)
		await _photo(label)
		d.flora.strike(d,d.actor,stem.point(.43),true)
		check(not stem.broken and stem.meal.is_empty(),"Crown survives harvest")
		var n:=0
		for cache in d.caches:
			if cache.x==cell.x and cache.y==cell.y:
				check(cache.kind=="fruit" and cache.has("released"),"Real fruit at the foot of the plant")
				n+=cache.items.get(pick,0)
		check(n==1,"One fruit lands at root")
		d.flora.blast(d,stem.point(),49)
		check(not stem.broken and stem.meal.is_empty(),"Repeated blast cannot remove trunk or roll fruit")
	var lower:Vector2i=vine.cell+Vector2i.DOWN*2
	_at(lower+Vector2i.LEFT if not d.cave.solid(lower.x-1,lower.y) else lower+Vector2i.RIGHT)
	print("Vine ",vine.cell," ",vine.meal)
	await _photo("curtain")
	var item:String=vine.meal
	var before:=Game.count(item,true)
	d.flora.strike(d,d.actor,vine.point(.86),true)
	check(vine.broken and Game.count(item,true)>before,"Bottom of the curtain is cuttable")
	for j in 3:check(not d.flora._occupied.has(vine.cell+Vector2i.DOWN*j),"Whole strand is gone")
	_reload()
	for stem in [tree,bush]:
		var again=d.flora._occupied.get(stem.cell)
		check(again!=null and again.meal.is_empty(),"Woody claim survives reload")
	check(not d.flora._occupied.has(lower),"Cut vine persists")


func _guard()->void:
	var grove=d.flora.grove
	print("Guards ",grove.guards.keys()," spores ",grove.traps.keys())
	check(not grove.guards.is_empty() and not grove.traps.is_empty(),"Companions and trapped rare blossoms")
	var count:int=grove.guards.size()
	if grove.traps.is_empty():return
	var id:String=grove.traps.keys()[0]
	for name_:String in grove.traps:
		if grove.guards.has(name_):id=name_
	var plant:Dictionary=grove._plants[id]
	var home:Vector2i=plant.home
	_at(home)
	check(d.life.use(d,home) and not Game.s.world.life.taken.has(id),"Brushing a rare plant wakes its defenses")
	await _photo("trap")
	for i in 15:grove.tick(d,DT)
	_reload()
	grove=d.flora.grove
	check(grove.guards.size()==count,"No duplicate guardian")
	check(grove.traps[id].state=="primed" and grove.traps[id].timer<grove.WINDUP,"Fuse survives load")
	_at(home)
	var hp:float=d.hp
	for i in 75:grove.tick(d,DT)
	check(d.hp<hp and grove.traps[id].state=="open","Telegraphed spike hit")
	if grove.guards.has(id):
		var guard:Dictionary=grove.guards[id]
		check(guard.guard_bloom and guard.wake,"Rare blossom rouses its champion")
		check(d.life.use(d,home) and not Game.s.world.life.taken.has(id),"Ward blocks early harvest")
		d.fauna._damage(guard,999,false)
	check(d.life.use(d,home) and Game.s.world.life.taken.has(id),"After the trap, the plant is harvestable")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for option in OS.get_cmdline_user_args():
		if DisplayServer.get_name()=="headless":break
		if option.begins_with("--shots="):shots=option.trim_prefix("--shots=")
	if not shots.is_empty():DirAccess.make_dir_recursive_absolute(shots)
	Game.new_game("story")
	Game.go("base")
	Game.s.protection={"bit":8,"lamp":3}
	Game.start_dive()
	_enter()
	await _garden()
	await _fruit()
	await _guard()
	d.free()
	await Sound.shutdown()
	print("GROVE · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
