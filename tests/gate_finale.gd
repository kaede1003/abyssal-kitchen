extends "res://tests/wyrm_test.gd"
## Read-only visual proof. Reuse the actual vault and the last pose of each
## resident. This is a controlled lethal-frame fixture, not a recorded fight.
## --proof=/absolute/path produces a contact sheet per beat on a display.
## Add --sweep to exercise all 16 layered drawings between the key poses.
const Film=preload("res://game/world/gate_remains.gd")
const UI=preload("res://game/ui/ui.gd")
var proof:=""
var views:Array[Control]=[]
var moment:=0.


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof=") and DisplayServer.get_name()!="headless":
			proof=arg.trim_prefix("--proof=")
			DirAccess.make_dir_recursive_absolute(proof)
	Game.new_scenario("endless",43)
	Game.s.clues=3
	Game.s.gear.rope=3
	Game.s.warden="B001"
	Game.s.site_x=-10
	Game.go("base")
	check(Game.start_dive(),"Enter the test vault")
	_mount()
	d.hide()
	d.rope.center=Dive.center_of(d.cave.vault+Vector2i(1,-1))
	d._update_position()
	d.view.cam=d.view._target()
	var tracks:={}
	for n in range(1,17):
		var event:=_fall(n,true)
		var track:=PackedVector2Array()
		for i in 31:
			var u:=i/30.
			var p:=Film.center(event,u)
			check(p.is_finite() and p.distance_to(event.p)<=116.,"Bounded movement "+str(n))
			track.append(p-event.p)
			if n==14:continue
			var rig:=Film.Pose.body(event,p,u)
			for piece in Film.Rig._bake(n,event.id):
				var at:=rig*Film.Pose.joint(event,piece[2],piece[1],u)
				check(at.is_finite() and absf(at.determinant())>.005,"Non-degenerate bone "+str(n))
		check(not tracks.has(hash(track)),"Unique death path "+str(n))
		tracks[hash(track)]=n
		if not proof.is_empty():_stage(n,event)
		_fall(n,false)
	Game.settings.motion=true
	if not proof.is_empty():
		var markers:=[0,11,23,34,43,50,59,66,74,82,94]
		var sweep:bool="--sweep" in OS.get_cmdline_user_args()
		for step in (range(101) if sweep else markers):
			moment=step*.01
			for view in views:view.queue_redraw()
			await RenderingServer.frame_post_draw
			if step not in markers:continue
			var image:=get_viewport().get_texture().get_image()
			if step==0:_verify_centers(image)
			check(image.save_png(proof.path_join("%02d.png"%step))==OK,"Render phase "+str(step))
	d.free()
	await Sound.shutdown()
	print("GATE FINALE · %d checks | %d failed | %d poses"%[checks,failures,tracks.size()])
	get_tree().quit(int(failures>0))


func _fall(n:int,moving:bool)->Dictionary:
	Game.settings.motion=moving
	var f=d.fauna
	f.clear_aftermath()
	f.mobs.clear()
	Game.s.warden="B%03d"%n
	Game.s.bag.clear()
	Game.s.boss_dead=false
	d.caches.clear()
	f.wyrm=f.Wyrm.new() if n==14 else f.Wardens.new(Game.s.warden)
	var m:Dictionary=f.add("boss",d.cave.vault)
	f.guardian=m
	f.tick(DT)
	f.wyrm.pose(d,m,DT)
	# Exclude the preceding wake burst from the terminal-frame budget.
	d.view._effects.clear()
	d.view._pieces.clear()
	d.view._shake=0.
	m.hp=0
	f._defeat(m)
	var event:Dictionary=f.aftermath.events.back()
	var test:="B%03d "%n
	check(Game.count("core",true)==1 and f.guardian.is_empty() and f.packed().is_empty(),test+"instant drop, no corpse in save")
	var loot:Dictionary=Game.s.bag.duplicate(true)
	f._defeat(m)
	check(f.aftermath.events.size()==1 and loot==Game.s.bag,test+"idempotent payout")
	check(event.code==n and event.quiet!=moving and event.life==(Film.SPAN[n] if moving else 1.48),test+"correct duration")
	check(Film.center(event,0.).is_equal_approx(event.p),test+"continuous first position")
	var shots:Array=Film.SCORE[n]
	for cue in shots:check(cue in Sound.EFFECTS,test+"sound "+cue)
	var markers:Array[float]=[.16,event.burst-.155,event.burst,.76]
	var cursor:=0.
	for i in 4:
		f.aftermath.advance(f,(markers[i]-cursor-.001)*event.life)
		check(event.phase==(i if moving else 0),test+"timing before cue "+str(i))
		f.aftermath.advance(f,.002*event.life)
		check(event.phase==(i+1 if moving else 0),test+"timing after cue "+str(i))
		cursor=markers[i]+.001
	if not moving:
		check(d.view._shake==0 and Film.center(event,.47)==event.p,test+"no motion, quake or delayed sound")
	var snapshot:=event.duplicate(true)
	f.aftermath.advance(f,event.life*(1.-cursor)+.01)
	check(f.aftermath.events.is_empty() and f.aftermath.focus==0 and loot==Game.s.bag,test+"no late effects on loot")
	check(d.view._effects.is_empty() and d.view._pieces.is_empty(),test+"no generic hit barrage")
	return snapshot


func _stage(n:int,event:Dictionary)->void:
	var col:=(n-1)%4
	var row:=(n-1)/4
	var tile:=UI.layer(self,Rect2(360*col,202*row,359,201))
	tile.clip_contents=true
	tile.draw.connect(_image.bind(tile,event))
	views.append(tile)


func _image(tile:Control,event:Dictionary)->void:
	tile.draw_rect(Rect2(0,0,360,202),Color("152239"))
	var at:=Vector2(180,110)
	var cam:Vector2=event.p-at
	tile.draw_rect(Rect2(0,event.floor-cam.y,360,55),Color("3c4c66"))
	Film.paint(tile,event,cam,moment)


func _verify_centers(image:Image)->void:
	# Check texture coverage on the first frame before the particle layers
	# arrive. An incorrect atlas origin leaves only a quarter of each limb.
	var scale:=Vector2(image.get_size())/UI.RECT.size
	for i in 16:
		var center:=Vector2((i%4)*360+180,(i/4)*202+100)
		var occupied:=0
		for x in range(-56,56,3):
			for y in range(-42,43,3):
				var pixel:=Vector2i((center+Vector2(x,y))*scale)
				var tone:=image.get_pixelv(pixel)
				if maxf(tone.r,maxf(tone.g,tone.b))>.32:occupied+=1
		check(occupied>(90 if i==13 else 330),"Visible first-frame atlas at B%03d"%(i+1))
