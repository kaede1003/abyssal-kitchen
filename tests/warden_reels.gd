extends "res://tests/warden_patterns.gd"
## Verify the imported sheets *and* their recorded contact transforms.
## The authoring path never consults the reels it is being compared with.
const Rig=preload("res://game/world/warden_rig.gd")
const Film=preload("res://game/world/warden_reel.gd")
const Travel=preload("res://game/world/warden_traversal.gd")
var frames:=0
var pages:=0
var clips:=0


func _ready()->void:
	Game.test_mode=true
	for n in [1,2,3,4,5,6,7,8,9,10,11,111,12,13,14,15,16]:
		var action:="fold" if n==2 else ("breach" if n==14 else "cast")
		await audit(n,action,0)
		if n==14:
			await audit(n,"glide",0)
			continue
		await audit(n,"stride",0)
		if Film.Motion.airborne(n):await audit(n,"bound",0)
		for k in (2 if Film.Motion.overhead(n) else 1):await audit(n,"shatter",k)
		for style in Film.STYLES:
			if Film.STYLES[style]!=n:continue
			for level in (3 if n==3 else 1):await audit(n,style,level)
	await Sound.shutdown()
	print("WARDEN REELS · ",clips," clips · ",frames," frames · ",pages," sheets · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))


func audit(n:int,style:String,level:int)->void:
	key=Film.name_for(n,style,level)
	var clip:=Film.reel(key)
	check(clip!=null,"Missing clip")
	if not clip:return
	var cells:=25 if n==14 else 1
	var required:=32 if style=="glide" else (26 if style=="shatter" else (33 if style=="bound" else 36))
	check(clip.count==clip.ticks.size() and clip.count>=required,"Full timeline")
	check(clip.locations.size()==clip.count*7*cells,"Cell addresses")
	check(clip.matrices.size()==clip.count*6*clip.joints,"Recorded pose size")
	check(clip.joints==clip.order.size(),"Joint names")
	var r:=Rig.rig(n,true)
	if n!=14:
		check(PackedStringArray(r.bones)==clip.order,"Rig change requires fresh export")
		check(Film.times(style,n)==clip.ticks,"Timing change requires fresh export")
	var last:=-1
	var sheet:Image
	var distinct:={}
	for i in clip.count:
		var tick:=clip.ticks[i]
		check(i==0 or tick>clip.ticks[i-1],"Frame order")
		check(Film.nearest(clip.ticks,tick)==i,"Frame retrieval")
		var digest:=0
		for cell in cells:
			var j:=(i*cells+cell)*7
			var a:=clip.locations
			if last!=a[j]:
				last=a[j]
				var texture:=Film.texture(key,last)
				check(texture!=null,"Missing page")
				if texture==null:return
				sheet=texture.get_image()
				pages+=1
			var rect:=Rect2i(a[j+1],a[j+2],a[j+3],a[j+4])
			check(Rect2i(Vector2i.ZERO,sheet.get_size()).encloses(rect),"Page address")
			var pic:=sheet.get_region(rect)
			var bounds:=pic.get_used_rect()
			check(bounds.has_area() and Rect2i(Vector2i.ZERO,pic.get_size()).grow(-1).encloses(bounds),"Ink and gutter")
			digest=hash([digest,hash(pic.get_data())])
		distinct[digest]=true
		if n!=14:verify_pose(n,style,tick,level,i,clip)
	check(distinct.size()>=clip.count*.8,"Insufficient distinct poses")
	print(key," ",clip.count," exposures / ",distinct.size()," different images")
	frames+=clip.count
	clips+=1
	await get_tree().process_frame


func verify_pose(n:int,style:String,tick:int,level:int,index:int,clip:Film.Reel)->void:
	var m:={"p":Vector2.ZERO}
	var g:=Travel._state(m,11 if n==111 else n)
	g.grounded=true
	var stage:=Film.phase(n,style,tick,level)
	if stage.has("gait"):g=stage.gait
	else:stage.gait=g
	stage.height=0.
	stage.x=0.
	var original:=Rig.solve(n,stage,Film.clock(style,tick),Vector2.ZERO,-1.)
	stage.take={"style":style,"level":level,"tick":float(tick)}
	var loc:=Film.root(n,stage,Vector2.ZERO,-1.,true)
	var recorded:=clip.read(index,loc)
	var live:=Rig.solve(n,stage,107.,Vector2.ZERO,-1.)
	var r:=Rig.rig(n,true)
	for j in recorded.size():
		check(original[j].is_equal_approx(recorded[j]),"Stale pose "+str([tick,j]))
		if n==3 and style=="shatter" and r.bones[j].begins_with("barb"):continue
		if n==3 and style=="shatter" and r.bones[j].get_slice("_",0) in ["sickle","hook","blade"]:
			# The mine contact solver realigns both blades on the live wall.
			check(live[j].is_finite(),"Articulated blade")
		else:check(live[j].is_equal_approx(recorded[j]),"Restored contact "+str([tick,j]))
	if style in Film.Motion.MODES:return
	if n not in [4,8,15]:return
	# Two different ledges. Check support toes independently of forelimbs
	# that are intentionally raised. Mirroring keeps the attack clock.
	g.feet=[g.floor-5.,g.floor-5.,g.floor,g.floor+6.,g.floor+6.]
	g.angle=.066
	for side in [-1.,1.]:
		var slope:=Rig.solve(n,stage,203.,Vector2.ZERO,side)
		for leg in r.feet:
			if n==8 and r.feet[leg][5]:continue
			if n==4 and r.bones[leg]=="arm":continue
			var toe:int=r.feet[leg][1]
			var sole:Vector2=slope[toe]*r.tip[toe]
			check(absf(sole.y-Rig.Stride.ground(g,sole.x))<.003,"Planted sole "+r.bones[leg])
