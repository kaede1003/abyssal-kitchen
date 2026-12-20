extends "res://tests/warden_pursuit.gd"
## Simulate overlapping, separated, parried and airborne contacts with
## the actual shell controller on both facings and in both health phases.
const Shell=preload("res://game/world/warden_shell.gd")
const Frames=preload("res://game/world/warden_shell_frames.gd")
const Rig=preload("res://game/world/warden_rig.gd")

func _ready()->void:
	Game.test_mode=true
	Game.new_scenario("endless",43)
	Game.s.clues=3
	Sound.set_levels(0,0,0)
	_views()
	for side:int in [-1,1]:
		_tuck(side)
		for later in [false,true]:
			for mode in ["held","ride","evade","parry"]:_roll(side,later,mode)
	await Sound.shutdown()
	print("B002 SHELL · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))


func _views()->void:
	var f=_setup(2,-1)
	var d=f.dive
	var origin:Vector2=f.wyrm.origin
	var atlas:Image=Rig.CarapaceArt.TILES.get_image()
	var size:=Vector2i(Rig.CarapaceArt.SIZE)
	var unique:={}
	var widest:=0.
	var narrowest:=INF
	for i in Frames.SILHOUETTES.size():
		var frame:=atlas.get_region(Rect2i(Vector2i(i%10,floori(i/10.))*size,size))
		unique[hash(frame.get_data())]=true
		var used:=frame.get_used_rect()
		var row:Array=Frames.SILHOUETTES[i]
		check(absf(used.end.y-124-row[0])<=2 and absf(124-used.position.y-row[1])<=2,
			"Rock crown and bottom match film frame %d"%i)
		widest=maxf(widest,used.size.x)
		narrowest=minf(narrowest,used.size.x)
		for side:float in [-1.,1.]:
			var run:={"angle":-side*i*TAU/80.,"face":side,"scale":1.,"dir":1.}
			check(Frames.frame(run)==i,"Y rotation selects the correct view")
			var reach:=Frames.extent(row,1.,side)
			var edge:=used.end.x-176 if side<0 else 176-used.position.x
			check(absf(reach-edge*Frames.PIXEL)<1.,"The real silhouette is the stopping distance")
			var from:=origin+Vector2(170.-reach-2.,-39.)
			var hit:=Shell._wall(d,from,from.x+3.,run,row)
			check(hit.hit and absf(hit.x-from.x-2.)<.01,"The rim stops at the bank")
			check(not Shell._wall(d,from,from.x+1.5,run,row).hit,"Open space does not cause a bounce")
			check(Shell._clearance(hit.at-Vector2(hit.x,from.y),run,row)<.05,"The contact point belongs to the displayed shell")
			check(Shell._clearance(Vector2(reach+5.,0.),run,row)>3.,"The air beyond the rim stays safe")
	check(unique.size()==80 and widest-narrowest>100.,"Distinct silhouettes on a full turn")
	d.finish()


func _tuck(side:int)->void:
	var rig:=Rig.rig(2,true)
	var order:=[]
	var home:={}
	for i in 101:
		var fold:=i*.01
		var s:={"gait":{"scale":1.,"angle":0.},"spin":0.,"q":fold,"walk":0.,"open":0.,"hit":0.,
			"carapace":{"fold":fold,"face":side,"scale":1.,"angle":0.}}
		var bones:=Rig.solve(2,s,0.,Vector2.ZERO,side)
		for bone in bones:
			check(absf(bone.determinant()+side)<.0001 and is_equal_approx(bone.x.length(),1.),
				"Retraction preserves every bone's scale")
		for upper in rig.feet:
			var leg:Array=rig.feet[upper]
			var lower:int=leg[0]
			var toe:int=leg[1]
			var joint:=rig.pivot[lower]
			var ankle:=rig.pivot[toe]
			var base:=bones[toe]*rig.tip[toe]
			check((bones[upper]*joint).distance_to(bones[lower]*joint)<.001 and (bones[lower]*ankle).distance_to(bones[toe]*ankle)<.001,
				"Both joints remain attached")
			if not i:check(is_equal_approx(base.y,39.),"All paws begin planted")
			if base.y<37. and rig.bones[upper] not in order:order.append(rig.bones[upper])
		var neck:=rig.bones.find("neck")
		var head:=bones[neck]*rig.pivot[neck]
		if not i:home.eye=head
		if (home.eye.x-head.x)*side>7. and "neck" not in order:order.append("neck")
	check(order==["foot_back","haunch","foot_far","shoulder","neck"],"Rear pair first, then the forelegs and finally the head")


func _roll(side:int,later:bool,mode:String)->void:
	var f=_setup(2,side)
	var b=f.wyrm
	var d=f.dive
	var m:Dictionary=f.guardian
	d.actor=b.origin+Vector2(0,-10)
	m.p=b.origin+Vector2(92*side,-39)
	m.ward=2 if later else 0
	m.hp=roundi(m.total*(.3 if later else 1.))
	m.phase2=later
	f._prepare(m)
	var limit:=4 if later else 3
	check(m.lanes.is_empty() and m.carapace.limit==limit,"Only physical contact attacks")
	m.timer=m.duration*.084
	b.pose(d,m,DT)
	var s:=Rig.cues(b,m)
	var r:=Rig.skeleton(2,s)
	check(Rig.CarapaceArt.sealed(s) and r.feet.size()==4 and r.skins.size()==7,"All four feet and head retreat into a separate carapace")
	m.brace=mode=="parry"
	f._strike(m)
	var previous:=Vector2(m.p)
	var restored:=false
	var travel:=0.
	var hp:float=d.hp
	var phase:=0
	var watched:=0.
	while m.timer>0. and watched<6.:
		if mode=="ride":d.actor=m.p
		if mode=="evade":d.actor=b.origin+Vector2.UP*123.
		m.timer-=DT
		watched+=DT
		b.resolve(f,m)
		b.pose(d,m,DT)
		s=Rig.cues(b,m)
		check(s.spin==0. and not m.has("tell"),"No portrait rotation or warning glyph")
		var step:=previous.distance_to(m.p)
		check(step<7.,"Continuous movement")
		travel+=step
		previous=m.p
		if hp>d.hp:
			check(absf(d.vel.x)>=200. and d.vel.y<=-150.,"A real blow launches the pilot")
			check(int(m.carapace.hits)&(1<<int(m.carapace.pass_no))!=0,"Pass owns its own hit bit")
			hp=d.hp
		if m.carapace.bounce>phase:
			phase=m.carapace.bounce
			var rim:=Frames.extent(Frames.edges(m.carapace),-m.carapace.dir,m.carapace.face)
			# The following half step can already be moving off the bank.
			check(absf(absf(m.p.x-b.origin.x)+rim-170.)<5. and m.carapace.vy<0.,"Contact reflects only at the real bank")
		if not restored and phase>0:
			restored=true
			var data:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(f.packed()[0],"",false,true)))
			for k in ["p","target","vel","home"]:data[k]=Vector2(data[k][0],data[k][1])
			m=data
			f.mobs[0]=m
			f.guardian=m
			b.pose(d,m,0.)
			b.resolve(f,m)
			check(d.hp==hp and previous.is_equal_approx(m.p),"Reload does not advance or duplicate contact")
	check(travel>limit*206. and phase==limit,"Each wall return travels across the basin")
	check(m.carapace.fold==0. and is_equal_approx(m.p.y,b.origin.y-39.),"Shell lands and opens before returning control")
	if mode=="held":check(d.impacts==limit and int(m.carapace.hits)==(1<<limit)-1,"All separated crossings hit")
	elif mode=="ride":check(d.impacts==1,"Persistent overlap cannot grind down the pilot")
	else:check(d.impacts==0,"Clearing or parrying the shell prevents damage")
	print("B002 ",side," ",mode," bounces ",phase," hits ",d.impacts," travelled ",roundi(travel))
	b.finish(f,m)
	d.finish()
