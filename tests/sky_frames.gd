extends Node2D
## Phase-boundary and decoded-sheet checks. With --shots=, use a visible
## rendering driver to capture all major release poses from the live sampler.
const Frames=preload("res://game/world/sky_frames.gd")
const Hunt=preload("res://game/world/wild_crown.gd")
const Den=preload("res://game/world/forge_chapter_dens.gd")
const Crest=preload("res://game/world/forge_chapter_art.gd")
var count:=0
var bad:=0
var exhibit:=false


func check(ok:bool,label:String)->void:
	count+=1
	if ok:return
	bad+=1
	push_error(label)


func _sheet(file:String,columns:int,valid:int,cell:Vector2i)->void:
	var tex:=load(Frames.DIR+file+".png") as Texture2D
	check(tex!=null,file+" imported")
	if tex==null:return
	var data:=tex.get_image()
	check(data.get_size()==cell*Vector2i(columns,ceili(float(valid)/columns)),file+" bounds")
	var hashes:={}
	for i in valid:
		var at:=Vector2i(i%columns,floori(float(i)/columns))*cell
		var cel:=data.get_region(Rect2i(at,cell))
		var bounds:=cel.get_used_rect()
		check(bounds.has_area() and bounds.position.x>0 and bounds.position.y>0 and
			bounds.end.x<cell.x and bounds.end.y<cell.y,file+" clipped "+str(i))
		check(cel.get_pixelv(cell/2).a>.95,file+" unanchored torso "+str(i))
		hashes[hash(cel.get_data())]=true
	check(hashes.size()==valid,file+" duplicate poses")


func _timing()->void:
	var bird:=Hunt.new()
	bird.site={"variant":2}
	bird.task={"crown":74,"span":80,"rise":0,"aim":80.,"side":1,
		"clock":0.,"duration":1.15,"age":.0,"phase":"pounce","sac":154}
	var m:Dictionary=bird.task
	for way in [-1,1]:
		m.side=way
		m.phase="pounce"
		m.aim=80.
		m.duration=1.15
		m.clock=.509*m.duration
		check(Frames.owl_frame(m,true)==19 and is_equal_approx(bird.hunter().x,bird.at(8.).x),"Perch before launch")
		m.clock=m.duration-.001
		check(Frames.owl_frame(m,true)==29 and bird.hunter().distance_to(bird.target())<.01,"Pounce contact")
		m.phase="return"
		m.aim=.0
		m.duration=1.
		m.clock=.16
		check(Frames.owl_face(m,Frames.owl_frame(m,true))==way,"Bank entering")
		m.clock=.18
		check(Frames.owl_face(m,Frames.owl_frame(m,true))==-way,"Bank exiting")
		m.clock=.999
		check(Frames.owl_frame(m,true)==45 and bird.hunter().distance_to(bird.target())<.01,"Return contact")
		m.phase="break"
		m.clock=.01
		check(Frames.owl_frame(m,true)==46 and bird.weak()-bird.hunter()==Vector2(-way*13,-3),"Crown exact socket")
	m.crown=0
	m.phase="quill"
	m.duration=1.12
	m.clock=1.119
	check(Frames.owl_frame(m,true)==73,"Quill release")
	m.phase="sac"
	m.clock=0.
	check(Frames.owl_frame(m,true)==94 and Frames.owl_frame(m,false)==55,"Recovery and reduced motion")
	var ray:={"phase":"wind","timer":.001,"duration":1.03,"fins":[88,88],"elapsed":.5,
		"left":75.,"right":78.,"side":1,"down":1.,"up":1.,"p":Vector2(90,102)}
	for k in 3:
		ray.fins=[[88,88],[0,88],[88,0]][k]
		check(Frames.forge_frame(ray,true)==k*36+15,"Hammer release "+str(k))
		ray.phase="stagger"
		ray.timer=ray.duration
		var socket:=Den.socket(ray,k%2)
		check(Frames.forge_frame(ray,true)==k*36+16 and Den.socket(ray,k%2)==socket,"Recoil preserves fin "+str(k))
		ray.phase="wind"
		ray.timer=.001
	ray.fins=[0,0]
	ray.phase="blast"
	check(Frames.forge_frame(ray,true)==119,"First shock")
	ray.phase="echo"
	ray.duration=.74
	ray.timer=.30
	check(Crest.can_parry(ray) and Frames.forge_frame(ray,true)==127,"Echo parry timing")
	ray.timer=.001
	check(Frames.forge_frame(ray,true)==131,"Echo release")
	ray.phase="heart"
	ray.duration=1.32
	ray.timer=1.32
	check(Frames.forge_frame(ray,true)==132 and Frames.forge_frame(ray,false)==140,"Open core and reduced motion")


func _draw()->void:
	if not exhibit:return
	draw_rect(Rect2(0,0,720,405),Color("121524"))
	var script_owl:=[["pounce",.12],["pounce",.47],["pounce",.72],["pounce",.995],["return",.16],["return",.96]]
	var script_bloom:=[["quill",.18],["quill",.65],["quill",.97],["sac",.03],["feed",.31],["feed",.94]]
	var script_ray:=[["wind",.05],["wind",.43],["wind",.80],["wind",.997],["stagger",.08],["cross",.55]]
	var script_core:=[["blast",.2],["blast",.79],["blast",.997],["echo",.51],["echo",.99],["heart",.54]]
	for row in 4:
		for col in 6:
			var key:Array=[script_owl,script_bloom,script_ray,script_core][row][col]
			var at:=Vector2(60+120*col,50+101*row)
			var m:={"phase":key[0],"clock":key[1],"duration":1.,"timer":1.-key[1],"age":0.,
				"side":1,"crown":74 if row==0 else 0,"fins":[88,88] if row==2 else [0,0]}
			draw_rect(Rect2(at-Vector2(58,48),Vector2(116,96)),Color("20263a"))
			if row<2:Frames.paint_owl(self,m,at,0 if row==0 else 1,Color.WHITE)
			else:Frames.paint_forge(self,m,at,1.,Color.WHITE)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0.,0.,0.)
	_timing()
	_sheet("sky_forge",12,144,Frames.RAY_CELL)
	for k in 3:
		_sheet("sky_owl_%d_crest"%k,10,58,Frames.OWL_CELL)
		_sheet("sky_owl_%d_bloom"%k,10,100,Frames.OWL_CELL)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			var folder:=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
			exhibit=true
			scale=Vector2.ONE*2.
			queue_redraw()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var pixels:=get_viewport().get_texture().get_image()
			for row in 4:
				for col in 6:
					# A freed RID appears as a white rectangle in the renderer.
					var fraction:=Vector2(60+120*col-37,50+101*row-36)/Vector2(720,405)
					var place:=Vector2i(fraction*Vector2(pixels.get_size()))
					check(pixels.get_pixelv(place).r<.55,"Sheet still resident at draw submission")
			check(pixels.save_png(folder.path_join("sky-poses.png"))==OK,"Rendered pose sheet")
	await Sound.shutdown()
	print("SKY FRAMES · ",count," checks | ",bad," failed")
	get_tree().quit(int(bad>0))
