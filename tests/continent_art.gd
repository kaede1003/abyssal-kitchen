extends Node
## Check the actual continent viewport, its chart stride, the old stride
## collision, distant atlas bounds and both axes of the biome transition.
## Pass -- /absolute/directory for unobscured visual inspection captures.
const Dive = preload("res://game/world/expedition.gd")
const Art = preload("res://game/world/cavern_art.gd")
const Atlas = preload("res://game/world/cavern_atlas.gd")
const Zone = preload("res://game/world/habitats.gd")
const Horizon = preload("res://game/world/horizon.gd")
var d
var failures := 0
var checks := 0
var folder := ""


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 9:
			push_error(why)


func _stride(w: int, bottom: int) -> void:
	var half := w / 2
	var chart := PackedByteArray()
	chart.resize(w*(bottom+1))
	var samples := {}
	for y in range(bottom+1):
		for x in range(-half,half+1):
			var b := Art.Block.new()
			b.cell = Vector2i(x,y)
			b.deposit = 4
			b.visible_joints = 255
			var id := Atlas._sample_key(b)
			check(not samples.has(id),"Two world positions alias one cached vein")
			samples[id] = true
		var edge := Vector2i(half,y)
		var index := w*(y+1)-1
		chart[index]=1
		chart[index-1]=1
		check(Art.charted(chart,edge,w),"Chart truncated at far-right edge")
		check(not Art.charted(chart,edge+Vector2i.RIGHT,w),"Chart wrapped right into next row")
		check(not Art.charted(chart,Vector2i(-half-1,y),w),"Chart wrapped left into previous row")
		check(Art.chart_links(chart,edge,3,w)==1,"Unseen west/east connection")
		chart[index]=0
		chart[index-1]=0
	check(not Art.charted(chart,Vector2i(0,bottom+1),w),"Chart exceeds bedrock")
	check(not Art.charted(chart,Vector2i(0,-1),w),"Chart above surface")


func _blends(mine) -> void:
	var sky := Horizon.new()
	sky._seed = mine.seed_id
	sky._sky = int(Game.s.get("climate",0))
	sky.resize(Vector2i(mine.width,mine.depth))
	var span := Vector2(mine.width,mine.depth)*20
	var half: int = mine.half_width
	var n := 0
	var jump := 0.0
	for k in range(1,17):
		var sheet: Texture2D = Horizon.PLATES[(k-1)/4]
		var size := sheet.get_size()*.5
		var panel := Rect2(Vector2((k-1)%2,(k-1)/2%2)*size,size)
		for a: Vector2 in [span,-span,span*Vector2(1,-1),span*Vector2(-1,1)]:
			check(panel.grow(-6).encloses(Horizon.region(k,a,span)),"Overscan failed at far camera extent")
		var anchor := Zone.anchor(k,mine.seed_id,sky._sky)
		check(Zone.zone_at(anchor.x,anchor.y,mine.seed_id,sky._sky)==k,"Illustration is anchored to a different habitat")
	for sweep in 6:
		var point := Vector2(0,0)
		var step := Vector2.ZERO
		var count := 0
		if sweep < 3:
			point.x = (sweep-1)*(half-12)*20
			step = Vector2(0,2)
			count = mine.depth*10
		else:
			point = Vector2(-half*20,[10,82,mine.depth-15][sweep-3]*20)
			step = Vector2(2,0)
			count = half*20
		var previous := {}
		for i in count:
			var weights := sky.weights(point + i * step)
			var sum := 0.0
			for id in weights:
				sum += weights[id]
				if not previous.is_empty():
					jump = maxf(jump,absf(weights[id]-previous.get(id,0.0)))
			for id in previous:
				if not weights.has(id):
					jump = maxf(jump,previous[id])
			check(absf(sum-1.0)<.00001,"Parallax hole in the world")
			n += int(weights.size()>1)
			previous=weights
	check(n>100,"No blended transition found")
	check(jump<.23,"Sudden hard cut over two world pixels")
	print("Mixed horizons ",n," samples, worst two-pixel change ",jump)


func _sweep(mine) -> void:
	var art := Art.new()
	var deep := false
	var west := false
	var east := false
	var old := false
	var widest := 0
	var start := Vector2(-240,0)
	art._cache(mine,start)
	var original := art._mantle
	art.invalidate(mine.half_width-3, mine.depth-6)
	art._cache(mine,start)
	check(art._mantle == original,"An off-camera fluid crossing rebuilt the viewport")
	art.invalidate(2,6)
	art._cache(mine,start)
	check(art._mantle != original,"A local excavation failed to rebuild the viewport")
	for y in range(2,mine.depth,14):
		for x in range(-mine.half_width,mine.half_width,23):
			var cam := Vector2(x,y-2)*20
			art._cache(mine,cam)
			for b in art._land:
				if b.deposit < 0:
					continue
				west = west or b.cell.x < -48
				east = east or b.cell.x > 48
				deep = deep or b.cell.y > 90
				old = old or (absi(b.cell.x)<=48 and b.cell.y<80)
			widest=maxi(widest,art._known.size())
			check(art._known.size()<3800 and art._tints.size()<5000,"Camera retained the entire planet")
			check(art._ledges._labels.size()<7600,"Unbounded substrate label cache")
	check(west and east and deep and old,"A complete band of ore was lost from the camera")
	print("Whole-continent camera sweep, peak cached cell records ",widest)


func _vantage(mine, desired: Vector2i) -> Vector2i:
	var best := -INF
	var at := desired
	for y in range(maxi(6,desired.y-13),mini(mine.depth-6,desired.y+14)):
		for x in range(maxi(-mine.half_width+12,desired.x-10),mini(mine.half_width-11,desired.x+11)):
			if mine.solid(x,y) or mine.tile(x,y)=="lava":
				continue
			var weight := -Vector2i(x,y).distance_to(desired)*1.9
			for i in range(x-9,x+10):
				for j in range(y-4,y+5):
					if not mine.solid(i,j):
						weight+=.85
					elif mine.tile(i,j) in mine.DEPOSITS:
						weight+=.36
			if weight>best:
				best=weight
				at=Vector2i(x,y)
	return at


func _frame(mine, goal: Vector2i, label: String) -> void:
	var at := _vantage(mine,goal)
	d.view.cam = Vector2(at)*20-Vector2(230,125)
	d.view.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	check(image.save_png(folder.path_join(label+".png"))==OK,"Frame not written")
	print(label,"  ",at,"  ",Zone.NAMES[Zone.zone_at(at.x,at.y,mine.seed_id,int(Game.s.get("climate",0)))])


func _ready() -> void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().size():
		folder=OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(folder)
	for dims in [Vector2i(97,80),Vector2i(225,144),Vector2i(257,160),Vector2i(353,192)]:
		_stride(dims.x,dims.y)
	Game.new_game("story",42)
	Game.go("base")
	check(Game.start_dive(),"Start story")
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	var mine=d.cave
	check(mine.width==257 and mine.depth==160,"Story cave dimensions")
	_blends(mine)
	_sweep(mine)
	if not folder.is_empty():
		d.hud.visible=false
		d.view.get_node("SurveyFilter").visible=false
		d.view.get_node("UndergroundFrame").visible=false
		d.seen.fill(1)
		d.sight.visible.fill(1)
		for goal in [Vector2i(-115,26),Vector2i(112,45),Vector2i(-104,96),Vector2i(102,134),Vector2i(34,153)]:
			await _frame(mine,goal,"x%d-y%d"%[goal.x,goal.y])
	d.free()
	await Sound.shutdown()
	print("CONTINENT ART ",checks," checks, ",failures," failures")
	get_tree().quit(int(failures>0))
