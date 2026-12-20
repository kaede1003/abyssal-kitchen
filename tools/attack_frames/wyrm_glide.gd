extends "res://tools/attack_frames/film.gd"
## Renders just the circular gait in 25 socket-local cells. No attack
## sheet or timing is rewritten. Run res://tools/attack_frames/wyrm_glide.tscn.
const COUNT:=32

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
	await glide()
	print("EXPOSED ",amount," frames on ",sheets," pages")
	await Sound.shutdown()
	get_tree().quit()


func glide()->void:
	var key:="B014_glide"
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
	for tick in COUNT:
		clip.ticks.append(tick)
		var phase:=float(tick)/COUNT
		var t:=phase*TAU
		var heat:=.18+.07*cos(t)
		var m:={"state":"turn","glide_phase":phase,
			"plates":[1,1,1,1,1,1],"plate_hp":1.,"flares":[0.,0.,0.,0.,0.,0.]}
		var w:={"_current":m,"_ink":Color.WHITE,"heat":heat,"gap":.097+.073*sin(t-.6),
			"turn":tick%16,"spine":[],"vents":[],"owners":[],"_disabled":[]}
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
		actor.age=phase/2.8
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
