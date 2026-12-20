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
	if movie:Sound.set_levels(.74,0.,.84)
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
