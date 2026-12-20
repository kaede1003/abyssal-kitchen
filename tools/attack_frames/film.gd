extends Node
## Offline whole-body renderer. No game playback, time or machine-state input.
const Rig=preload("res://game/world/warden_rig.gd")
const Travel=preload("res://game/world/warden_traversal.gd")
const Reels=preload("res://game/world/warden_reel.gd")
const Strip=preload("res://game/art/keepers/assault/strip.gd")
const DIR:=Reels.Folder
const EXTENT:=1024
const PAGE:=3456
const EDGE:=3
var canvas:SubViewport
var actor:Actor
var output:SubViewport
var amount:=0
var sheets:=0

class Actor extends Node2D:
	var id:int
	var bones:Array[Transform2D]
	var state:Dictionary
	var age:float
	func _draw():
		if id==14:
			preload("res://game/art/wyrm_motion.gd").paint(state,self,Transform2D.IDENTITY,age)
			preload("res://game/art/wyrm.gd").draw_cranium(self,bones[0],age,state.gap,state.heat,state.turn,Color.WHITE)
		elif id:Rig.paint_layers(self,id,Rig.rig(id,true),bones,state,age,Color.WHITE)


func surface()->SubViewport:
	var view:=SubViewport.new()
	view.size=Vector2i(EXTENT,EXTENT)
	view.disable_3d=true
	view.transparent_bg=true
	view.canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	return view


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0.,0.,0.)
	canvas=surface()
	actor=Actor.new()
	actor.position=Vector2.ONE*(EXTENT/2)
	canvas.add_child(actor)
	output=surface()
	var copy:=Sprite2D.new()
	copy.centered=false
	copy.texture=canvas.get_texture()
	var flat:=ShaderMaterial.new()
	flat.shader=Shader.new()
	flat.shader.code="shader_type canvas_item; render_mode unshaded, blend_disabled; void fragment(){vec4 p=texture(TEXTURE,UV); COLOR=vec4(min(p.rgb/max(.00392,p.a),vec3(1.)),p.a);}"
	copy.material=flat
	output.add_child(copy)
	await RenderingServer.frame_post_draw
	var selected:=PackedStringArray()
	var movement_only:="--movement" in OS.get_cmdline_user_args()
	var attack_only:="--attacks" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):selected=arg.trim_prefix("--only=").split(",")
	for n in [1,2,3,4,5,6,7,8,9,10,11,111,12,13,15,16]:
		if not selected.is_empty() and not str(n) in selected:continue
		if not attack_only:
			await bake(n,"stride",0)
			if Reels.Motion.airborne(n):await bake(n,"bound",0)
			for level in (2 if Reels.Motion.overhead(n) else 1):await bake(n,"shatter",level)
		if movement_only:continue
		await bake(n,"fold" if n==2 else "cast",0)
		for move in Reels.STYLES:
			if n!=Reels.STYLES[move]:continue
			for level in (3 if n==3 else 1):await bake(n,move,level)
	if not movement_only and (selected.is_empty() or "14" in selected):await breach()
	print("EXPOSED ",amount," frames on ",sheets," pages")
	await Sound.shutdown()
	get_tree().quit()


func draw_pose(n:int,style:String,level:int,tick:int,clip:Strip)->void:
	var m:={"p":Vector2.ZERO}
	var g:=Travel._state(m,11 if n==111 else n)
	g.grounded=true
	var s:=Reels.phase(n,style,tick,level)
	if s.has("gait"):g=s.gait
	else:s.gait=g
	s.height=0.
	s.x=0.
	actor.state=s
	actor.age=Reels.clock(style,tick)
	actor.id=n
	actor.bones=Rig.solve(n,s,actor.age,Vector2.ZERO,-1.)
	if n in [11,111]:
		var offset:=Rig.twin_offsets(g,-1.)[0 if n==11 else 1]
		for i in actor.bones.size():actor.bones[i].origin-=offset
	clip.add_pose(actor.bones)
	actor.queue_redraw()


func save_page(sheet:Image,size:Vector2i,key:String,page:int)->void:
	var path:=DIR+key+"_%02d.png"%page
	var im:=sheet.get_region(Rect2i(Vector2i.ZERO,size))
	if im.save_png(path)!=OK:push_error("Cannot save "+path)
	sheets+=1


func bake(n:int,style:String,level:int)->void:
	var key:=Reels.name_for(n,style,level)
	var clip:=Strip.new()
	clip.order=PackedStringArray(Rig.rig(n,true).bones)
	clip.unit=2.5 if n in [3,4,8,13] else (2. if n in [5,9,15] else 2.25)
	actor.scale=Vector2.ONE*clip.unit
	clip.ticks=Reels.times(style,n)
	var xy:=Vector2i.ZERO
	var dims:=Vector2i.ZERO
	var sheet:=Image.create(PAGE,PAGE,false,Image.FORMAT_RGBA8)
	var page:=0
	var distinct:={}
	for tick in clip.ticks:
		draw_pose(n,style,level,tick,clip)
		await RenderingServer.frame_post_draw
		var im:=output.get_texture().get_image()
		var box:=im.get_used_rect().grow(EDGE)
		if box.size.x<=2*EDGE or not Rect2i(0,0,EXTENT,EXTENT).encloses(box):
			push_error("Clipped frame %s %d %s"%[key,tick,box])
			get_tree().quit(1)
			return
		if xy.x+box.size.x>PAGE:
			xy=Vector2i(0,dims.y)
		if xy.y+box.size.y>PAGE:
			save_page(sheet,dims,key,page)
			page+=1
			sheet.fill(Color.TRANSPARENT)
			dims=Vector2i.ZERO
			xy=Vector2i.ZERO
		sheet.blit_rect(im,box,xy)
		var pin:=Vector2i.ONE*(EXTENT/2)-box.position
		clip.locations.append_array(PackedInt32Array([page,xy.x,xy.y,box.size.x,box.size.y,pin.x,pin.y]))
		dims=dims.max(xy+box.size)
		xy.x+=box.size.x
		distinct[hash(im.get_region(box).get_data())]=true
	save_page(sheet,dims,key,page)
	var error:=ResourceSaver.save(clip,DIR+key+".res",ResourceSaver.FLAG_COMPRESS)
	if error!=OK:push_error("Cannot save "+key)
	amount+=clip.count
	print("CLIP ",key," frames ",clip.count," distinct ",distinct.size()," pages ",page+1)



## Keep every plate and the complete descending wave on the same exposure.
## Individual cells keep their own sockets when the live worm turns.
func breach()->void:
	var key:="B014_breach"
	var clip:=Strip.new()
	clip.unit=2.
	clip.order.append("skull")
	for j in 24:clip.order.append("vertebra_%02d"%j)
	var sheet:=Image.create(PAGE,PAGE,false,Image.FORMAT_RGBA8)
	var xy:=Vector2i.ZERO
	var dims:=Vector2i.ZERO
	var page:=0
	actor.id=14
	actor.scale=Vector2.ONE*clip.unit
	for tick in range(-60,17):
		if tick< -12 and tick%2!=0:continue
		clip.ticks.append(tick)
		var time:=tick/60.
		var t:=time+1.
		var blow:=clampf(1.-time/.26,0.,1.) if tick>=0 else .0
		var heat:=smoothstep(.02,.76,t) if tick<0 else .37+.63*blow
		var m:={"state":"charge" if tick<0 else "strike","timer":-time if tick<0 else .26-time,
			"plates":[1,1,1,1,1,1],"plate_hp":1.,"flares":[0.,0.,0.,0.,0.,0.]}
		var w:={"_current":m,"_ink":Color.WHITE,"heat":heat,"gap":.038+.048*sin(t*4.7)+heat*.24-.17*blow,
			"turn":posmod(floori(t*31.+26.*minf(t,1.)),16),"spine":[],"vents":[],"owners":[],"_disabled":[]}
		actor.bones.clear()
		actor.bones.append(Transform2D(0.,Vector2.ONE*.211,0.,Vector2(0,-181)))
		for j in 24:
			var p:=Vector2((j%6-2.5)*78.,-86.+floori(j/6.)*85.)
			var frame:=Transform2D(.0,p)
			actor.bones.append(frame)
			w.spine.append(frame)
			w._disabled.append(0)
			w.owners.append(floori(j/4.))
			if j%4==1:w.vents.append(p+Vector2(-7,-13)*.291)
		actor.state=w
		actor.age=t
		actor.queue_redraw()
		await RenderingServer.frame_post_draw
		var im:=output.get_texture().get_image()
		clip.add_pose(actor.bones)
		for slot in 25:
			var origin:=Vector2i.ONE*(EXTENT/2)+Vector2i(actor.bones[slot].origin*2.)
			var area:=Rect2i(origin-Vector2i(77,83),Vector2i(154,166))
			if slot==0:area=Rect2i(origin-Vector2i(186,110),Vector2i(372,212))
			var box:=im.get_region(area).get_used_rect().grow(2)
			box.position+=area.position
			if not area.encloses(box) or box.size.x<=4:
				push_error("Clip "+str([slot,tick,area,box]))
				get_tree().quit(1)
				return
			if xy.x+box.size.x>PAGE:xy=Vector2i(0,dims.y)
			if xy.y+box.size.y>PAGE:
				save_page(sheet,dims,key,page)
				page+=1
				sheet.fill(Color.TRANSPARENT)
				dims=Vector2i.ZERO
				xy=Vector2i.ZERO
			sheet.blit_rect(im,box,xy)
			var pin:=origin-box.position
			clip.locations.append_array(PackedInt32Array([page,xy.x,xy.y,box.size.x,box.size.y,pin.x,pin.y]))
			dims=dims.max(xy+box.size)
			xy.x+=box.size.x
	save_page(sheet,dims,key,page)
	if ResourceSaver.save(clip,DIR+key+".res",ResourceSaver.FLAG_COMPRESS)!=OK:push_error("Cannot save "+key)
	amount+=clip.count
	print("CLIP ",key," frames ",clip.count," plates per frame 24 pages ",page+1)
