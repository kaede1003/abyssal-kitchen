extends Node
## Visual probe for naturally generated halls. No items, terrain, plants,
## roofs or enemies are mocked. The cutaway bypasses the fog and HUD to
## inspect all four room silhouettes at native game resolution.
const Dive=preload("res://game/world/expedition.gd")
const Frame=preload("res://game/field/ruin_frame.gd")
const Finish=preload("res://game/world/cavern_finish.gd")
const Patina=preload("res://game/world/weathering.gd")
const Habitats=preload("res://game/world/habitats.gd")
var d
var errors:=0
var checks:=0

func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<=8:push_error(msg)

func _capture(dir:String,center:Vector2i,tag:String)->void:
	d.view.cam=Vector2(center)*20-Vector2(240,135)
	d.view.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(dir.path_join(tag+".png"))==OK,"Write "+tag)

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.new_game("story")
	Game.go("base")
	Game.start_dive()
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	var cave=d.cave
	var room_centers:Dictionary={}
	var tribe:Dictionary={}
	for room in cave.sites.rooms:
		if room.micro:continue
		var at:Vector2i=room.area.get_center()
		if not room_centers.has(room.culture):room_centers[room.culture]=at
		if room.culture==2 and room.mode=="lamps":
			room_centers[room.culture]=at
			tribe=room
		for part in room.parts:
			if part.kind in Frame.FRAME:
				check(Frame.has_frame(cave,part.p),"Missing intact piece")
			elif part.kind in ["door","floor","pot","chest","lever"]:
				check(not Frame.has_frame(cave,part.p),"Interactive surface painted over")
	check(room_centers.size()==4,"Four material palettes")
	Finish._forge()
	check(Finish._frieze.get_size()==Vector2(240,40),"Six joined metal courses")
	check(Finish.strata().get_size()==Vector2(320,240),"Eight by six seamless mineral wash")
	Frame._bake()
	check(Frame._texture.get_size()==Vector2(160,800),"Joint atlas")
	Patina._init_sheet()
	var ink:Dictionary={}
	for zone in range(1,17):
		for face in [false,true]:
			var img:=Patina._bake(zone,0,face)
			check(img.get_used_rect().has_area(),"Empty stamp")
			var key:=hash(img.get_data())
			check(not ink.has(key),"Unvaried stamp")
			ink[key]=true
			check(hash(Patina._bake(zone,0,face).get_data())==key,"Unstable stamp")
	check(ink.size()==32,"Trim and rock-face detail for each habitat")
	var dir:=""
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		dir=args[0]
		DirAccess.make_dir_recursive_absolute(dir)
		d.hud.visible=false
		d.view.get_node("SurveyFilter").visible=false
		d.view.get_node("UndergroundFrame").visible=false
		d.seen.fill(1)
		d.sight.visible.fill(1)
		for i in room_centers:
			await _capture(dir,room_centers[i],"room%d"%i)
		for zone in range(1,17):
			await _capture(dir,Habitats.anchor(zone,42,0),"ecology%02d"%zone)
	check(not tribe.is_empty(),"Tribal lamp hall")
	if not tribe.is_empty():
		var removed:Vector2i=tribe.origin+Vector2i(13*tribe.dir,3)
		var above:=removed+Vector2i.UP
		var below:=removed+Vector2i.DOWN
		check(Frame.has_frame(cave,removed),"Unbroken stanchion")
		cave.dig(removed.x,removed.y)
		check(not Frame.has_frame(cave,removed),"Destruction clears stale room record")
		check(Frame.has_frame(cave,above) and Frame.has_frame(cave,below),"Remaining wood stays anchored")
		if not dir.is_empty():await _capture(dir,tribe.area.get_center(),"damaged")
		var upper:Vector2i=tribe.origin+Vector2i(2*tribe.dir,2)
		var lower:=upper+Vector2i.DOWN
		check(Frame.suspended(cave,upper) and Frame.suspended(cave,lower),"Two parts of the carved pendant")
		check(not Frame.suspended(cave,above),"A wall must never draw chains")
		cave.dig(upper.x,upper.y)
		check(not Frame.suspended(cave,upper),"Remove chain with the damaged block")
		check(Frame.suspended(cave,lower),"Loose lower ornament independently attaches to a support")
		cave.dig(lower.x,lower.y)
		check(not Frame.suspended(cave,lower),"No detached ropes after both cells are gone")
	d.free()
	await Sound.shutdown()
	print("RUIN FINISH · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
