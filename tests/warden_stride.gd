extends Node

const Rig=preload("res://game/world/warden_rig.gd")
const Motion=preload("res://game/world/warden_motion.gd")
const Travel=preload("res://game/world/warden_traversal.gd")
const SOLE=Travel.SOLE
const SPAN=Travel.SPAN
const LENGTH=Travel.STRIDE
const GROUND=[1,2,4,8,11,15]
var gait_ids=GROUND
var stage=0
var checks=0
var worst=0.
var failed=0

func _snapshot(n,frame,scale=1.,slope=0.):
	var air=frame in [8,9]
	var action=["idle","walk","walk","walk","walk","walk","walk","walk","leap","fall","land","windup","strike"][frame]
	var stride=LENGTH[n]*scale
	var feet=PackedFloat32Array()
	for i in 5:feet.append(SOLE[n]*scale+slope*(i-2)*SPAN[n]*.5*scale)
	var g={"kind":"walk","speed":0. if frame==0 else 91.,"angle":atan(slope),"phase":frame*TAU/8.,
		"floor":feet[2],"feet":feet,"span":SPAN[n]*scale,"stride":stride,"lift":1. if frame==10 else 0.,
		"grounded":not air,"vy":-230. if frame==8 else (264. if frame==9 else 0.),
		"action":action,"scale":scale,"progress":.95 if frame==11 else .32}
	g.motion=Motion.sample(n,g,frame*.09)
	return {"gait":g,"q":.95 if frame==11 else 0.,"hit":.88 if frame==12 else 0.,
		"spin":0.,"open":0.,"height":0.,"walk":1.}

func _check(ok: bool, msg: String):
	checks+=1
	if ok:return
	if failed<6:push_error(msg)
	failed+=1

func _verify():
	# Both facings and reverse movement, including terrain probe positions
	# between samples. Check the solved toe itself, plus the set of support
	# contacts and the world-space delta between adjacent animation frames.
	for n in range(1,17):
		if n==14:continue
		for id in Rig.group(n):
			var r=Rig.rig(id,true)
			for f in 13:
				var s=_snapshot(n,f)
				var bones=Rig.solve(id,s,.17*f,Vector2.ZERO,-1.)
				for b in bones:_check(b.is_finite(),"Nonfinite joint %d"%id)
				for skin in r.skins:
					for p in Rig.deform(skin,bones):
						_check(p.is_finite() and p.length()<260.,"Unbounded vertex %d"%id)
			if n not in GROUND:continue
			var legs=2 if n==15 else 4
			_check(r.feet.size()==legs and r.skins.size()>legs,"Missing limbs %d"%id)
			for k in [.46,1.]:
				for face in [-1.,1.]:
					for slope in [-.12,.08]:
						for reverse in [-1.,1.]:
							var stride=LENGTH[n]*k
							var anchors={}
							for j in 48:
								var s=_snapshot(n,1,k,slope)
								var g=s.gait
								g.phase=TAU*j/48.
								g.direction=reverse
								g.motion=Motion.sample(n,g,j/48.)
								var dx=face*reverse*stride*j/48.
								var p=Vector2(dx,dx*slope)
								var bones=Rig.solve(id,s,j/48.,p,face)
								var active=0
								for a in r.feet:
									var leg=r.feet[a]
									var u=Rig.Stride.cycle(id,g,leg[3])
									if u>Rig.Stride.SUPPORT[id]:
										anchors.erase(a)
										continue
									active+=1
									var foot=bones[leg[1]]*r.tip[leg[1]]
									var floor_y=p.y+Rig.Stride.ground(g,foot.x-p.x)
									var error=absf(foot.y-floor_y)
									worst=maxf(error,worst)
									_check(error<.001,"Terrain miss %d at %d"%[id,j])
									if anchors.has(a):_check(absf(anchors[a]-foot.x)<.002,"Foot slid %d at %d"%[id,j])
									anchors[a]=foot.x
								_check(active>0,"No support %d at %d"%[id,j])
	print("WARDEN STRIDE · %d checks | %d failed | max terrain error %.6f px"%[checks,failed,worst])

func _ready():
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var shots=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):shots=arg.trim_prefix("--shots=")
	_verify()
	if shots!="":
		DirAccess.make_dir_recursive_absolute(shots)
		for i in 6:
			var node=Node2D.new()
			add_child(node)
			node.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			node.draw.connect(_draw_figure.bind(node,i))
		for group in [GROUND,[3,5,6,7,9,10],[12,13,16]]:
			gait_ids=group
			for j in 13:
				stage=j
				for node in get_children():node.queue_redraw()
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(shots+"/row%d_%02d.png"%[gait_ids[0],j])
	await Sound.shutdown()
	get_tree().quit(int(failed>0))

func _draw_figure(c,i):
	if i>=gait_ids.size():return
	var n=gait_ids[i]
	var offset=Vector2(240+480*(i%3),225+405*(i/3))
	var value=_snapshot(n,stage)
	var k=min(2.9,436./Rig.rig(n).width)
	if n in [4,8,15]:k=2.13
	if n==11:k=2.95
	if n==7:k=2.
	c.position=offset
	c.scale=Vector2.ONE*k
	c.draw_rect(Rect2(Vector2(-240,-223)/k,Vector2(478,401)/k),Color("385571"))
	c.draw_line(Vector2(-220/k,SOLE[n]),Vector2(220/k,SOLE[n]),Color("a2baa5"),1.)
	Rig.paint(c,{"no":n,"face":-1.},Vector2.ZERO,.09*stage,value,Color.WHITE)
