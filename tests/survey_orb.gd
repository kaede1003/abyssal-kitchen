extends "res://tests/depth_events.gd"
## Real dive, isolated tier-3 lamp, open gallery with a low overhang.
const Orb=preload("res://game/world/survey_orb.gd")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0.,0.,0.)
	Game.new_game("endless",43)
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3}
	for id in Game.s.gear:Game.s.gear[id]=4
	Game.go("base")
	check(Game.start_dive(),"Launch")
	mount()
	var movie:="--film" in OS.get_cmdline_user_args()
	for i in 1500:
		if d.depth>=14:break
		d.advance(DT,0,true,false,Vector2.DOWN)
	var cave=d.cave
	for x in range(-14,15):
		for y in range(9,23):
			var kind:="air"
			if y>=18 or (y<11 and x!=0) or abs(x)>=10 or (x>=5 and y<=16):kind="rock"
			var offset:int=y*cave.width+cave.half_width+x
			cave.physics.liquid.erase(offset)
			cave._put(x,y,kind)
			if kind=="air":cave.volume.cut(offset)
			else:cave.volume.place(offset)
			cave._changed(offset)
	for i in 100:d.advance(DT,0,true)
	for i in range(-9,10,3):d._reveal(Vector2i(i,17))
	var light:Orb=d.view.survey_orb
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus
	check(d.view._cable_layer.get_index()<d.view._pilot.get_index(),"Beam must be behind visor")
	var left:=false
	var right:=false
	var top:=false
	var tight:=false
	var stopped:=false
	var old:=d.actor as Vector2
	_rays(light)
	if "--probe" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":await _pixels(light)
	if movie:
		Sound.set_levels(.74,0.,.84)
		await _pan(light)
	for i in 356:
		var steer:=1 if i>=40 and i<133 or i>=284 else (-1 if i>=148 and i<242 else 0)
		d.advance(DT,steer)
		var offset:Vector2=light.position-d.actor
		check(light.active and light.rank==3,"Active underground")
		check(Orb.fits(d,light.position) and offset.length()<=25.1,"Clear lit position")
		check(not Rect2(-8,-11,16,9).has_point(offset),"Lens clear of pilot's face")
		check(absf(light.axis.length()-1.)<.001,"Aim normalized")
		if offset.y< -19.:top=true
		if d.facing<0 and offset.x>12.:left=true
		if d.facing>0 and offset.x< -12.:right=true
		if d.actor.x>=116.:tight=true
		if light.ray_tip(d,Vector2.RIGHT).distance_to(light.position)<94.:stopped=true
		if i%45==0:print("FOLLOW ",i," actor ",d.actor," offset ",offset," camera ",d.view.cam)
		if movie:
			d.view.queue_redraw()
			d.hud.queue_redraw()
			await RenderingServer.frame_post_draw
	check(left and right and top,"Both shoulders and arcing turn")
	check(tight and stopped and d.actor.distance_to(old)>8.,"Low ceiling and stopped cone")
	Game.settings.motion=false
	d.vel=Vector2.ZERO
	light.advance(d,DT)
	var still:=light.position
	d.elapsed+=.65
	light.advance(d,DT)
	check(light.position==still,"Reduced motion holds the lamp")
	d.field_kit.lamp=0
	light.advance(d,DT)
	check(not light.active,"No phantom equipment")
	d.free()
	await Sound.shutdown()
	print("SURVEY ORB · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _point(to:Vector2)->void:
	var event:=InputEventMouseMotion.new()
	event.position=d.get_global_transform_with_canvas()*((to-d.view.cam)*3.)
	d._input(event)


func _set_cell(x:int,y:int,kind:String)->void:
	var cave=d.cave
	var i:int=y*cave.width+cave.half_width+x
	cave._put(x,y,kind)
	if kind=="air":cave.volume.cut(i)
	else:cave.volume.place(i)
	cave._changed(i)


func _rays(orb:Orb)->void:
	var prev:Vector2=orb.position
	var remember:bool=d._cursor_valid
	var old:Vector2=d._cursor
	var survey:PackedByteArray=d.seen.duplicate()
	for target:Vector2 in [d.actor+Vector2(-42,11),d.actor+Vector2(0,-59),d.actor+Vector2(62,-17),d.actor+Vector2(-112,-11)]:
		_point(target)
		orb.advance(d,DT)
		check(orb.axis.is_equal_approx(orb.position.direction_to(target)),"Lens directly follows each mouse event")
	for i in [1,2,3]:
		orb.rank=i
		orb.position=Vector2(10,299)
		check(is_equal_approx(orb.ray_tip(d,Vector2(-5,0)).distance_to(orb.position),32.+21.*i),"Same range for each lamp tier")
	orb.position=Vector2(10.85,318.32)
	check(is_equal_approx(orb.ray_tip(d,Vector2.RIGHT).x,100.),"Exact vertical wall face")
	check(is_equal_approx(orb.ray_tip(d,Vector2.DOWN).y,360.),"Exact ground face")
	orb.position=Vector2(-10.,310.)
	_set_cell(-2,15,"rock")
	_set_cell(-1,14,"rock")
	check(orb.ray_tip(d,Vector2(-1,-1)).is_equal_approx(Vector2(-20,300)),"Closed negative grid corner")
	_set_cell(-1,14,"air")
	check(is_equal_approx(orb.ray_tip(d,Vector2(-1,-1)).distance_to(orb.position),95.),"Only one wall alongside")
	check(is_equal_approx(orb.ray_tip(d,Vector2(-1,-.999)).x,-20.),"Subpixel contact at grazing angle")
	_set_cell(-2,15,"air")
	check(survey==d.seen,"No change to explored territory")
	d._cursor_valid=remember
	d._cursor=old
	orb.position=prev
	orb.aim_at(d)


func _capture(to:Vector2)->Image:
	_point(to)
	d.view.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _change(a:Image,b:Image,at:Vector2)->float:
	var p:=Vector2i((at-d.view.cam)*float(a.get_width())/480.)
	return b.get_pixelv(p).r-a.get_pixelv(p).r


func _pixels(orb:Orb)->void:
	d._reveal(d.tile_at(d.actor))
	for j in 32:await RenderingServer.frame_post_draw
	var previous:Vector2=orb.position
	var old:Vector2=d._cursor
	var valid:bool=d._cursor_valid
	orb.position=Vector2(-6,334)
	var left:=orb.position+Vector2.LEFT*90.
	var right:=orb.position+Vector2.RIGHT*90.
	var dim:=await _capture(left)
	var lit:=await _capture(right)
	var near:=_change(dim,lit,Vector2(32,334))
	var far:=_change(dim,lit,Vector2(75,334))
	var fringe:=_change(dim,lit,Vector2(32,323))
	print("SHAFT ",near," far ",far," edge ",fringe)
	check(near>.12 and far>.01 and far<near and fringe<near*.52,"Feather and distance falloff")
	check(absf(_change(dim,lit,d.actor))<.01,"No wash over helmet")
	_set_cell(2,16,"rock")
	dim=await _capture(left)
	lit=await _capture(right)
	var face:=_change(dim,lit,Vector2(41,334))
	var rear:=_change(dim,lit,Vector2(64,334))
	print("STONE ",face," rear ",rear)
	check(face>.09 and absf(rear)<.005,"Near face catches light, far side stays dark")
	_set_cell(2,16,"air")
	d.caches.append({"kind":"lost","x":2,"y":16,"items":{"ore":2}})
	dim=await _capture(left)
	lit=await _capture(right)
	face=_change(dim,lit,Vector2(43,334))
	rear=_change(dim,lit,Vector2(64,334))
	print("BOX ",face," rear ",rear)
	check(face>.05 and rear<-.005,"Lit chest and projected shadow")
	d.caches.pop_back()
	d._cursor=old
	d._cursor_valid=valid
	orb.position=previous
	orb.aim_at(d)


func _pan(orb:Orb)->void:
	# These are actual mouse events with no mining or firing.
	d.hint_time=0.
	d.caches.append({"kind":"lost","x":2,"y":17,"items":{"ore":2}})
	for tick in 226:
		var u:=tick/225.
		var angle:float=lerpf(-2.95,-.015,smoothstep(.028,.56,u))+.54*smoothstep(.66,.8,u)-1.19*smoothstep(.81,.998,u)
		_point(d.actor+Vector2.from_angle(angle)*80.)
		d.advance(DT)
		check(orb.axis.is_equal_approx(orb.position.direction_to(d.pointer())),"Animated mouse and late camera agree")
		d.view.queue_redraw()
		d.hud.queue_redraw()
		await RenderingServer.frame_post_draw
	d.caches.pop_back()
	d._cursor_valid=false
