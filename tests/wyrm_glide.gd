extends "res://tests/wyrm_test.gd"
## The travelling drill never swaps a different length chain into a corner.
## Cover the imported page, mechanical gait, actual drive and save together.
const Shots=preload("res://game/art/wyrm_reel.gd")
const Bore=preload("res://game/world/dive_borer.gd")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0.,0.,0.)
	_sheet()
	_beats()
	_excavate()
	if is_instance_valid(d):d.free()
	await Sound.shutdown()
	print("WYRM GLIDE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _sheet()->void:
	var film:=Shots.Reels.reel(Shots.GLIDE)
	var drill:=Shots.Reels.reel(Shots.KEY)
	if not film or not drill:
		check(false,"Missing B014 sheet")
		return
	check(film.count==32 and film.joints==25 and film.order==drill.order,"Same socket order")
	check(film.locations.size()==film.count*film.joints*7,"All 800 exposures")
	Shots.Reels.texture(Shots.KEY,0)
	var tex:=Shots.Reels.texture(Shots.GLIDE,0)
	if not tex:
		check(false,"Glide sheet missing")
		return
	var page:=tex.get_image()
	var box:=Rect2i(Vector2i.ZERO,page.get_size())
	for slot in film.joints:
		var images:={}
		for frame in film.count:
			var j:=7*(frame*film.joints+slot)
			var f:=film.locations
			var rect:=Rect2i(f[j+1],f[j+2],f[j+3],f[j+4])
			check(f[j]==0 and box.encloses(rect),"Valid page rectangle")
			var im:=page.get_region(rect)
			var used:=im.get_used_rect()
			check(used.has_area() and Rect2i(Vector2i.ZERO,im.get_size()).grow(-1).encloses(used),"No clipping")
			images[hash(im.get_data())]=true
		check(images.size()>=28,"Distinct poses in cell "+str(slot))


func _beats()->void:
	var planted:=Shots.Motion.paw(0.,0,0,true)
	for j in 17:
		var phase:=j/32.
		var tip:=Shots.Motion.paw(phase,0,0,true)+Vector2.RIGHT*Shots.STRIDE*phase
		check(tip.distance_to(planted)<1.5,"Low-speed planted reach")
		check(Shots.Motion.paw(phase,0,0,false).is_equal_approx(Shots.Motion.paw(phase+.5,0,0,true)),"Opposing pairs")
	for j in 24:
		var a:=Shots.Motion.flexion(.99999,j)
		var b:=Shots.Motion.flexion(.00001,j)
		check(a.distance_to(b)<.002,"Loop closes")
	for kind in ["bore","fault","laser","quake"]:
		var span:=1.17 if kind=="bore" else (.62 if kind=="fault" else .26)
		var m:={"p":Vector2.ZERO,"state":"strike","pattern":kind,"duration":span,"timer":span}
		Shots.advance(m,DT)
		check(is_zero_approx(Shots.clock(m)),"Strike starts at contact "+kind)
		m.timer=span-.12
		check(is_equal_approx(Shots.clock(m),.12),"No re-windup "+kind)
		if span>.3:
			m.timer=span-.32
			check(Shots.take(m).stroke<0,"Resume travel during long rush "+kind)
	var crush:={"state":"idle","p":Vector2.ZERO,"crush":{"hit":.18,"clock":0.,"broken":0}}
	Shots.advance(crush,DT)
	check(Shots.take(crush).mix==0.,"Field bite begins on moving body")
	crush.crush.clock=.18
	Shots.advance(crush,DT)
	check(Shots.take(crush).mix==1. and crush.drive.impact>.4,"Interrupted excavation has no contact")
	crush.crush.broken=1
	Shots.advance(crush,DT)
	check(is_zero_approx(crush.drive.impact),"Contact impulse")
	crush.erase("crush")
	Shots.advance(crush,.2)
	var shot:=Shots.take(crush)
	check(shot.mix>0. and shot.mix<1.,"Field release returns to gait")


func _excavate()->void:
	Game.new_game("story",44)
	Game.s.warden="B014"
	Game.go("base")
	Game.s.clues=3
	Game.s.gear.rope=4
	Game.start_dive()
	_mount()
	var f=d.fauna
	var m:Dictionary=f.guardian
	d.rope.center=d.center_of(d.cave.vault)+Vector2(0,-30)
	f.boss_active=true
	Bore.start(f,m)
	var live:={}
	var contacts:=0
	var cuts:int=d.cave._holes.size()
	var loaded:=false
	for tick in 590:
		if tick==130:d.rope.center=d.center_of(d.cave.vault)+Vector2(75,-102)
		if tick==340:d.rope.center=d.center_of(d.cave.vault)+Vector2(-87,-58)
		d.elapsed+=DT
		Bore.tick(f,m,DT)
		d.view.tick(DT)
		var shot:=Shots.take(m)
		check(not shot.is_empty() and shot.stride>=0,"Baked frame in motion")
		if shot.mix<1.:live[shot.stride]=true
		if shot.recoil==0.:contacts+=1
		if not loaded and contacts>0 and shot.recoil>0. and shot.recoil<.14:
			var tip:Vector2=f.wyrm.tip
			var bones:Array=f.wyrm.spine.duplicate()
			_reload()
			f=d.fauna
			m=f.guardian
			var next:=Shots.take(m)
			check(shot.stride==next.stride and shot.stroke==next.stroke and is_equal_approx(shot.recoil,next.recoil),"Retain recoil and stride")
			check(f.wyrm.tip.is_equal_approx(tip),"Restored drill tip")
			for j in bones.size():check(f.wyrm.spine[j].is_equal_approx(bones[j]),"Restored plate")
			loaded=true
	print("Contact pulses ",contacts,", loop frames ",live.size(),", excavated tiles ",d.cave._holes.size()-cuts)
	check(loaded and contacts>=2 and d.cave._holes.size()>cuts,"Roving excavation and live restore")
	check(live.size()>=27,"The travelling body cycles through the sheet")
