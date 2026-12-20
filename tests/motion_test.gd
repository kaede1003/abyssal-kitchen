extends Node2D
## Rig regression and optional art stage. Run with -- --frames=/directory
## in a 960×540 Godot window for the fixed-camera visual test.
const Cast=preload("res://game/art/cast.gd")
const Robot=Cast.Robot
const Motion=preload("res://game/art/wyrm_motion.gd")
const Stage=preload("res://game/world/warden_stage.gd")
const Body=preload("res://game/world/warden_rig.gd")
const Cave=preload("res://game/world/caverns.gd")
const Warden=preload("res://game/world/dive_wardens.gd")
var failures:=0
var checks:=0
var tick:=0
var field:=Cave.new()
var stage:=Stage.new()
var wardens:={}
var active:=false


func check(flag:bool,label:String)->void:
	checks+=1
	if not flag:
		failures+=1
		push_error(label)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.new_scenario("story",42)
	for i in 6:
		for q in 121:
			var clock:=q/60.0
			var toe:=Motion.stride(i,0,clock,true,0.0)
			var other:=Motion.stride(i,0,clock,false,0.0)
			var knee:=Motion.joint(Vector2.ZERO,toe,14.7,14.8,1.0)
			check(absf(knee.length()-14.7)<.001,"Mounted femur length")
			check(absf(knee.distance_to(toe)-14.8)<.001,"Mounted shank length")
			check(toe.distance_to(other)>6,"Leg pairs cannot march in lock-step")
			check(Motion.stride(i,0,clock,true,1).length()<24,"Fold while tunnelling")
	for id in ["swim","fall","land","jet","walk","climb"]:
		var row:Array=Robot.Atlas.FRAMES[Robot.CLIPS.find(id)*6]
		var poses:={}
		for f in row:poses[f]=true
		check(row.size()==24 and poses.size()>=13,"Distinct source poses "+id+" "+str(poses.size()))
	for i in range(1,17):
		if i==14:continue
		var atlas:="B%03d"%i
		for id in Body.group(i):
			var r := Body.rig(id)
			check(r.bones.size()>=3,"Articulated guardian "+atlas)
			var initial := Body.transforms(r, Body.sample(id,.7,0.,0.,0.,0.))
			var windup := Body.transforms(r, Body.sample(id,.7,1.,0.,1.,0.))
			var stroke := Body.transforms(r, Body.sample(id,.7,0.,1.,1.,1.))
			var bends := 0
			for j in range(1,r.bones.size()):
				var parent:int = r.parent[j]
				var relative := initial[parent].affine_inverse()*initial[j]
				var ready := windup[parent].affine_inverse()*windup[j]
				var hit := stroke[parent].affine_inverse()*stroke[j]
				if not relative.is_equal_approx(ready) or not hit.is_equal_approx(ready): bends+=1
				check(hit.is_finite() and hit.determinant()>.025,atlas+" joint "+r.bones[j])
			check(bends>=2,"At least two independent articulated actions "+atlas)
			for skin in r.skins:
				var rest := Body.deform(skin,Body.transforms(r,{}))
				var points := Body.deform(skin,stroke)
				for j in rest.size():
					check(rest[j].distance_to(skin.rest[j])<.001,atlas+" normalized weights")
					check(points[j].is_finite() and points[j].length()<285.,atlas+" finite skin")
		var w:=Warden.new(atlas)
		w.face=1
		wardens[i]=w
	var folder:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):folder=arg.trim_prefix("--frames=")
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(folder)
		field.setup(42,0,1,{})
		for x in range(-17,18):
			for y in range(16,34):
				field._put(x,y,"air" if y<32 else "rock")
		field.sites=null
		field.physics=Cave.Strata.new()
		field.physics.native_roots(field)
		field.physics.setup(field,{})
		scale=Vector2(3,3)
		active=true
		for frame in 216:
			tick=frame
			queue_redraw()
			await RenderingServer.frame_post_draw
			var image:=get_viewport().get_texture().get_image()
			check(image.save_png(folder.path_join("pose%04d.png"%frame))==OK,"Write motion proof")
	await Sound.shutdown()
	print("MOTION · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _shadow(at:Vector2,w:float)->void:
	draw_set_transform(at,0,Vector2(1,.19))
	draw_circle(Vector2.ZERO,w,Color("0d122478"))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw()->void:
	if not active:return
	var t:=tick/24.0
	var cam:=Vector2(-240,423)
	var light:=cam+Vector2(240,164)
	field.render(self,cam,light,t)
	if tick<96:
		var px:=62+minf(t*129,268)
		var leap:=clampf((t-.85)/1.34,0,1)
		var arc:=4*leap*(1-leap)
		var at:=Vector2(px,216-98*arc)
		_shadow(Vector2(px,216),46-15*arc)
		var action:="walk"
		var local:=t
		if t>=.85 and t<1.58:action="jet"
		if t>=1.58 and t<2.19:action="fall"
		if t>=2.19 and t<2.38:
			action="land"
			local=t-2.19
		if t>=2.38:action="shoot"
		var phase:=fposmod((t-2.38)*1.6,1)
		var foe:="walk" if t<2.1 else "windup" if t<2.9 else "strike"
		_shadow(Vector2(415,216),44)
		Cast.beast(self,Vector2(415,216),t,"crab",-1,foe,3.6)
		Cast.beast(self,Vector2(256+147*cos(t*1.64),73+12*sin(t*4)),t,"bat",-1,"walk",2.5)
		if action=="jet":
			for side in [-1,1]:
				var jet:=at+Vector2(side*12,-5)
				draw_line(jet,jet+Vector2(side*2,32+6*cos(t*31)),Color("40c9fe"),8)
				draw_line(jet,jet+Vector2(side*2,22),Color("c6fdff"),4)
		Cast.Robot.draw(self,at,local,1,action,"blade" if action=="shoot" else "drill",3.5,.15,0,phase)
	else:
		var clear:float=sin(fposmod(t-4,2.5)*PI/2.5)
		var pair:=[7,10] if tick<156 else [3,16]
		for slot in 2:
			var id:int=pair[slot]
			var beast=wardens[id]
			var pos:=Vector2(126+225*slot+sin(t*3)*14,126+sin(t*4+slot)*10)
			beast.face=1 if slot==0 else -1
			var m:={"flow":1,"state":"idle","counter":0.0}
			stage._haze(self,pos,216,t,Stage.tint(id),clear,id)
			var s:={"spin":0.,"walk":.42,"hit":0.,"open":1.,"q":clear}
			var bones:=Body.paint(self,beast,pos,t,s,Color.WHITE)
			stage._detail(self,beast,m,pos,t,216,s,bones)
			stage._front(self,beast,m,pos,t,clear)
	field.foreground(self,cam,light,t)
