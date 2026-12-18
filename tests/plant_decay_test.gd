extends Node
## Controlled room. Two ledges are actually mined, then the ordinary
## solver floods the garden. The clean-water control stays behind rock.
const Dive=preload("res://game/world/expedition.gd")
const Cave=preload("res://game/world/caverns.gd")
const Flora=preload("res://game/world/dive_flora.gd")
const DT:=1.0/60
var checks:=0
var errors:=0
var d
var frames:=0
var folder:=""

func check(value:bool,why:String)->void:
	checks+=1
	if not value:
		push_error(why)
		errors+=1

func _garden()->void:
	Game.new_game("story")
	Game.go("base")
	Game.s.protection={"lamp":3,"bit":8,"mask":1}
	Game.start_dive()
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	var c=d.cave
	c._grid.fill("rock")
	c._put(0,0,"bedrock")
	for x in range(-12,13):
		for y in range(8+absi(x)/4,18):
			c._put(x,y,"air")
	for y in [16,17]:
		for x in [-12,-11,-10,-9]:c._put(x,y,"swamp")
		for x in [9,10,11,12]:c._put(x,y,"lava")
		for x in [-8,-1,0,1,8]:c._put(x,y,"rock")
	c._put(14,17,"water")
	c._put(16,17,"air")
	c._put(16,16,"air")
	c._put(16,15,"air")
	c.volume=Cave.Relief.new(c._grid,c.width,c.gate,c.seed_id)
	c.physics=Cave.Strata.new()
	c.physics.native_roots(c)
	c.physics.setup(c,{})
	c._art=null
	c.sites.rooms.clear()
	c.sites.pieces.clear()
	d.fauna.mobs.clear()
	d.shops.sites.clear()
	d.ambience.vents.clear()
	d.life.actors.clear()
	var entry:Dictionary=Game.Records.row("C001")
	var herb:Dictionary=d.life.Motion.actor({"x":5,"y":17,"phase":137,"side":1},entry)
	d.life.actors.append(herb)
	Game.s.world.flora={"version":1,"seed":c.seed_id,"cut":{},"day":c.day,
		"stems":[],"width":c.width,"depth":c.depth}
	d.flora=Flora.new()
	d.flora.setup(d)
	for x in [-7,-6,-5,-4,-3,-2,2,3,4,6,7,14]:
		var form:int=[1,8,6,12,10,2][absi(x)-2 if x!=14 else 1]
		d.flora._spawn(c,Vector2i(x,18),form,true)
	d.flora._spawn(c,Vector2i(16,14),30,true)
	var point:Vector2=d.center_of(Vector2i(0,15))
	d.rope.setup(c,d.center_of(Vector2i(0,8)),220,[[point.x,point.y]])
	d._update_position()
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	if not folder.is_empty():
		d.view.get_node("SurveyFilter").visible=false
		d.view.get_node("UndergroundFrame").visible=false
		d.seen.fill(1)
		d.sight.visible.fill(1)

func _run()->void:
	var mine=d.cave
	var flower=d.flora._occupied.get(Vector2i(-5,17))
	var vine=d.flora._occupied.get(Vector2i(16,15))
	check(flower!=null and vine!=null and d.flora.plants.size()==13,"Full dry garden")
	var original:Dictionary=Game.s.bag.duplicate()
	var burned:=false
	var etched:=false
	var exposure:={}
	for k in 312:
		if k==36:mine.dig(-8,17)
		if k==131:mine.dig(8,17)
		d.elapsed+=DT
		d._tick_timers(DT)
		d._step_terrain(DT)
		d._update_position()
		d.life.tick(d,DT)
		d.flora.tick(d,DT)
		for event in d.flora.decay.marks:
			if event.hot:burned=true
			else:etched=true
			exposure[event.root]=true
		if k==33:check(d.flora._day.cut.is_empty() and d.life.actors.size()==1,"No damage through a thin wall")
		if k==127:check(etched and not burned and d.life.actors.size()==1,"Only the breached side reacts")
		if not folder.is_empty() and k%5 in [0,2]:
			d.view.tick(DT)
			d.hud.tick(DT)
			await RenderingServer.frame_post_draw
			var shot:=get_viewport().get_texture().get_image()
			check(shot.save_png(folder.path_join("decay%04d.png"%frames))==OK,"Frame capture")
			frames+=1
	print("Exposed ",exposure.size()," cuts ",d.flora._day.cut.size()," records ",Game.s.world.life.get("casualties",{}))
	check(etched and burned and exposure.size()==12,"Two distinct dispersals, one per destroyed plant")
	check(Game.s.world.life.get("casualties",{}).has("C001") and d.life.actors.is_empty(),"Specimen cannot flee the lava")
	check(not Game.s.world.life.taken.has("C001") and not Game.s.book.seen.has("C001"),"No discovery or harvest credit")
	check(not d.flora.use(d,flower.cell) and d.flora.tip(flower.cell).is_empty(),"No loot after corrosion")
	check(d.flora._day.cut.size()==11 and d.flora._occupied.has(Vector2i(14,17)),"Water spares the flower")
	check(Game.s.bag==original and d.caches.is_empty(),"No unsolicited cargo or duplication")
	var slot:int=mine.width*16+mine.half_width+16
	mine._put(16,16,"swamp")
	mine.physics.liquid[slot]=12
	mine._put(16,17,"rock")
	mine.physics._wake(slot)
	mine.physics._falls.clear()
	d.flora.tick(d,DT)
	check(not vine.broken,"Shallow pool does not reach the dangling vine")
	mine.physics.liquid[slot]=108
	d.flora.tick(d,DT)
	check(vine.broken and not d.flora._occupied.has(Vector2i(16,15)),"Rising poison cuts the submerged end of a curtain")
	d.flora=Flora.new()
	d.flora.setup(d)
	check(d.flora.plants.size()==1 and d.flora._occupied.has(Vector2i(14,17)),"No regrowth after restoring the same day")
	for k in 50:d.flora.tick(d,DT)
	check(d.flora.decay.marks.is_empty(),"No orphaned effects")

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	folder=OS.get_environment("DECAY_FILM")
	_garden()
	await _run()
	d.free()
	await Sound.shutdown()
	print("PLANT DECAY · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
