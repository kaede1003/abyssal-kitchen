extends "res://tests/wyrm_showcase.gd"
## Run the deterministic controls at 60 Hz. Pass -- --out=/absolute/dir
## to record only the eight close-ups in the fixed combat room at 24 Hz.
## Use --shots=/absolute/dir at 1440 × 810 for a native contact sheet.
const Trial=preload("res://tests/combat_lab/trial.gd")
const Ink=preload("res://game/ui/breeze.gd")
const CASES:=[
	["blade","热能刃","crab",1.35,1,154],
	["pulse","脉冲枪","golem",7.8,1,155],
	["scatter","霰星铳","mole",3.0,3,86],
	["lance","贯星矛","slime",6.4,3,163],
	["arc","引雷器","bat",3.7,3,82],
	["scatter","爆星榴弹","crab",5.2,3,89],
	["pulse","激光球","golem",6.7,3,96],
	["arc","流光鞭","bat",4.0,4,61]]
var checks:=0
var errors:=0
var stills:=""
var sheet:Image
const CROP:=Rect2i(308,252,824,320)
const SHUTTER:=[12,11,11,11,12,25,28,28]
const ORDER:=[0,2,4,1,6,5,3,7]


func verify(flag:bool,why:String)->void:
	checks+=1
	if not flag:
		errors+=1
		push_error(why)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
		if arg.begins_with("--shots="):stills=arg.trim_prefix("--shots=")
	recording=not output.is_empty() and DisplayServer.get_name()!="headless"
	if not stills.is_empty() and not recording and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(stills)
		sheet=Image.create(CROP.size.x*2+4,CROP.size.y*4+12,false,Image.FORMAT_RGBA8)
		sheet.fill(Color("091222"))
	if recording:
		DirAccess.make_dir_recursive_absolute(output)
		stem="weapons"
		_open_stream()
	else:
		_lab()
		_collisions()
		_curved_cover()
		_sustain()
	if not failed:
		for i in CASES.size():await _cut(i)
	if sheet:
		verify(sheet.save_png(stills.path_join("weapons.png"))==OK,"Save weapon contact sheet")
	if recording and not failed:
		movie.close()
		while OS.is_process_running(encoder.pid):await get_tree().process_frame
		if OS.get_process_exit_code(encoder.pid)!=0:failed=true
		encoder.stderr.close()
	await Sound.shutdown()
	print("FLIGHT · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(failed or errors>0))


func _room(cfg:Dictionary)->void:
	d=Trial.new()
	d.configure(cfg,true)
	add_child(d)


func _lab()->void:
	var desk:=preload("res://tests/combat_lab/deck.gd").new()
	desk.size=Vector2(1440,810)
	add_child(desk)
	desk.build(Trial.Rules.resolve({"pilot":"manual"}))
	var key:=InputEventKey.new()
	key.keycode=KEY_V
	key.pressed=true
	desk._input(key)
	verify(desk.trial.weapon_stats().get("mode")=="激光球" and desk.draft.alternate,"Live V shortcut")
	desk._panel.change("weapon","arc","",false)
	verify(not desk.draft.alternate,"New weapon defaults to primary")
	desk._panel.change("alternate",true,"",false)
	desk._panel.change("power",21,"tuning",false)
	desk._panel.refresh()
	desk._step_once()
	var gun:Dictionary=desk.trial.weapon_stats()
	verify(gun.power==21 and gun.mode=="流光鞭","Tuning applies after alternate mode")
	verify(not Trial.Rules.validate({"weapon":"blade","alternate":true}).is_empty(),"Reject missing mode")
	desk.free()


func _collisions()->void:
	for gun in ["pulse","scatter","arc"]:
		var cfg:={"weapon":gun,"level":3,"still":true,"target":"golem","count":1,"distance":4.8,
			"health":600,"gems":["vine","ember"],"hp_pct":40,"cover":true}
		_room(cfg)
		d.projectiles.toggle(d)
		for i in 100:d.step({"shot":Vector2.RIGHT})
		verify(d.remaining()==600 and d.gem_procs==0,gun+" cannot penetrate cover")
		d.free()
		cfg.cover=false
		_room(cfg)
		var key:=InputEventKey.new()
		key.keycode=KEY_V
		key.pressed=true
		d._unhandled_input(key)
		verify(d.weapon_stats().has("mode") and d.mode_tip().contains("切回"),gun+" alternate trigger")
		d.step({"shot":Vector2.RIGHT})
		if gun!="arc":
			verify(d.remaining()==600 and d.projectiles.flights.size()==1,gun+" time of flight")
			for i in 6:d.step({})
			var ball:Dictionary=d.projectiles.flights.front()
			var pos:Vector2=ball.p
			verify((pos.y<d.actor.y-4)==(gun=="scatter"),"Arc has gravity")
			var packed:Dictionary=JSON.parse_string(JSON.stringify(d.projectiles.packed(),"",false,true))
			d.projectiles.flights.clear()
			d.projectiles.restore(packed)
			verify(d.projectiles.flights.front().p.is_equal_approx(pos),"Trajectory resumes after save")
			d.swap_weapon()
			for i in 40:d.step({})
		else:
			for i in 10:d.step({"shot":Vector2.RIGHT})
		verify(d.meter.landed==1 and d.meter.weapon_damage>0,gun+" confirmed hit")
		verify(d.gem_procs==1,gun+" gem proc once")
		if gun!="pulse":
			verify(Game.s.magazines[gun].loaded==d.Arsenal.Magazines.FEEDS[gun].size-1,gun+" one payment")
		d.free()
	# A shot cannot inherit a hit after a target leaves its flight path.
	_room({"weapon":"pulse","still":true,"count":1,"distance":6.0})
	d.projectiles.toggle(d)
	d.step({"shot":Vector2.RIGHT})
	d.foe.p+=Vector2.UP*83
	for i in 60:d.step({})
	verify(d.meter.dealt==0,"Moving out of the beam avoids all damage")
	d.free()


func _sustain()->void:
	_room({"weapon":"arc","level":3,"still":true,"count":1,"health":800,"distance":4.2})
	d.projectiles.toggle(d)
	d.step({"shot":Vector2.UP})
	verify(d.meter.dealt==0,"Aiming up misses a ground target")
	for i in 26:
		d.step({"shot":Vector2.RIGHT})
		if i==5:
			var path:PackedVector2Array=d.projectiles.cord.path
			verify(path.size()>5 and absf(path[3].x-path[0].x)>absf(path[-1].x-path[-4].x),"Delayed articulated tail")
	verify(d.meter.landed==1 and d.meter.hits==1,"Only one hit in a single charge")
	for i in 98:d.step({"shot":Vector2.RIGHT})
	verify(Game.s.magazines.arc.wait>0 and d.projectiles.cord.is_empty(),"Empty capacitor cuts power")
	verify(d.meter.shots==4 and d.meter.hits==4,"One hit and one charge per pulse")
	for i in 104:d.step({"shot":Vector2.RIGHT})
	verify(d.meter.shots>4 and d.meter.hits>4,"Restarts while held")
	d.step({})
	verify(d.projectiles.cord.is_empty(),"Release stops beam instantly")
	d.projectiles.toggle(d)
	verify(not d.weapon_stats().has("mode"),"Original arc returns")
	d.free()


func _cut(i:int)->void:
	var spec:Array=CASES[i]
	_room({"weapon":spec[0],"level":3,"target":spec[2],"distance":spec[3],"health":spec[5],
		"armor":4,"count":spec[4],"still":true,"seed":37+i*27})
	if i>=5:d.projectiles.toggle(d)
	if i==7:
		var offsets:=[Vector2(94,-6),Vector2(79,-39),Vector2(48,-78),Vector2(7,-90)]
		for j in d.fauna.mobs.size():d.fauna.mobs[j].p=d.actor+offsets[j]
	if i==4:
		for j in d.fauna.mobs.size():d.fauna.mobs[j].p.y-=[26,57,17][j]
	d.scale=Vector2.ONE*1.58
	d.position=Vector2(720,542)-Vector2(720,580)*1.58
	if i==7:d.position+=Vector2(126,47)
	var overlay:=Control.new()
	if recording:
		overlay.size=Vector2(1440,810)
		add_child(overlay)
		Ink.label(overlay,spec[1],Rect2(50,34,580,58),40,Ink.Gold)
		Ink.label(overlay,("战斗试验场" if i<5 else d.Arsenal.LABELS[spec[0]]+"  ·  V 切换"),
			Rect2(50,91,450,38),24,Ink.Aqua)
	elif sheet:
		var scale_factor:float=[1.51,1.17,1.33,1.09,.92,1.16,1.09,.77][i]
		d.scale=Vector2.ONE*scale_factor
		var pan:float=[0,26,0,40,0,36,48,0][i]
		d.position=Vector2(720+pan,500 if i in [4,7] else 432)-Vector2(720,580)*scale_factor
		overlay.size=Vector2(1440,810)
		add_child(overlay)
		Ink.label(overlay,spec[1],Rect2(332,266,280,46),29,d.Arsenal.TINT[spec[0]])
		if i>=5:Ink.label(overlay,d.Arsenal.LABELS[spec[0]]+"  ·  V",Rect2(333,309,250,30),18,Ink.White)
	var saved_discharge:=false
	for k in 150:
		var axis:Vector2=d.actor.direction_to(d.foe.p)
		if i==5:axis=Vector2.RIGHT
		if i==7:axis=Vector2.from_angle(-.81+.78*cos((k-9)*TAU/82))
		if d.outcome.is_empty():d.step({"shot":axis if k>=9 and k<134 else Vector2.ZERO})
		else:d.advance(STEP)
		if recording and floori((i*150+k)*FPS/60.0)>=frame_count:await _sample()
		if sheet and k==SHUTTER[i]:
			await RenderingServer.frame_post_draw
			var image:=get_viewport().get_texture().get_image()
			verify(image.get_size()==Vector2i(1440,810),"Capture at 1440 x 810")
			image.convert(Image.FORMAT_RGBA8)
			var point:=Vector2i(ORDER[i]%2,ORDER[i]/2)*(CROP.size+Vector2i(4,4))
			sheet.blit_rect(image,CROP,point)
			verify(image.save_png(stills.path_join("weapon-%02d.png"%i))==OK,"Save "+spec[1])
		if sheet and not saved_discharge and i in [5,6] and not d.projectiles.bursts.is_empty() and d.projectiles.bursts[0].age>.07:
			await RenderingServer.frame_post_draw
			var shot:=get_viewport().get_texture().get_image()
			verify(shot.save_png(stills.path_join("burst-%02d.png"%i))==OK,"Capture "+spec[1]+" discharge")
			saved_discharge=true
	if sheet and i in [5,6]:verify(saved_discharge,"Alternate discharge "+spec[1])
	verify(d.meter.landed>0 and d.meter.dealt>0,spec[1]+" actual contact")
	print(spec[1]," damage ",d.meter.dealt," shots ",d.meter.shots," hits ",d.meter.hits)
	overlay.free()
	d.free()


func _curved_cover()->void:
	# Same arc and detonation on either side of a one-tile sill. The
	# muzzle-to-target ray is blocked, but the pilot can see over the sill.
	var control:=0
	for scenario in ["open","sill","fog","unseen","offscreen"]:
		_room({"weapon":"scatter","alternate":true,"level":3,"still":true,
			"target":"golem","count":1,"distance":5.8,"health":600,"pilot":"manual"})
		if scenario!="open":d.cave._put(0,28,"bedrock")
		if scenario=="sill":
			verify(not d.fauna._target_visible(d.foe,d.foe.p),"A straight gun is stopped by the sill")
		if scenario=="fog":d.sight.visible.fill(0)
		if scenario=="unseen":d.seen.fill(0)
		if scenario=="offscreen":d.view.cam+=Vector2(900,0)
		d.step({"shot":Vector2(1,-.19).normalized()})
		for i in 70:
			if not d.projectiles.bursts.is_empty():break
			if scenario=="offscreen":d.view.cam=Vector2(900,0)
			d.step({})
		verify(not d.projectiles.bursts.is_empty(),"Grenade detonated")
		if not d.projectiles.bursts.is_empty():
			var p:Vector2=d.projectiles.bursts[0].p
			var rim:PackedVector2Array=d.projectiles.bursts[0].rim
			verify(rim.size()==24,"Complete clipped blast rim")
			for j in rim.size():
				var end:Vector2=d.fauna._trace(p,Vector2.from_angle(j*TAU/rim.size()),d.projectiles.BLAST_RADIUS)
				verify(end.is_equal_approx(p+rim[j]),"Blast art stops on the traced cover")
			verify(p.distance_to(d.foe.p)<36 and d.fauna._visible(p,d.foe.p),"Blast has a clear path")
			if scenario=="open":control=d.meter.dealt
			if scenario in ["open","sill"]:
				verify(control>0 and d.meter.dealt==control,"Arc clears low cover without losing damage")
			else:
				verify(d.meter.dealt==0,scenario+" must not take damage")
		d.free()
	# Repeat with the campaign sight solver. Elevated eyes see over this
	# lip while a straight muzzle ray cannot. A second course hides the foe.
	for high in [false,true]:
		_room({"weapon":"scatter","alternate":true,"level":3,"still":true,
			"target":"golem","count":1,"distance":5.8,"health":600,"pilot":"manual"})
		d.cave._put(-1,28,"bedrock")
		if high:d.cave._put(-1,27,"bedrock")
		d.sight.visible.fill(0)
		d.seen.fill(0)
		d.sight.scan(d.cave,d.tile_at(d.actor),d.seen,false,0.0)
		verify(not d.fauna._target_visible(d.foe,d.foe.p),"Sill stops direct targeting")
		verify(d.fauna._target_exposed(d.foe,d.foe.p)!=high,"Overhead view stops at high wall")
		d.step({"shot":Vector2(1,-.32).normalized()})
		for i in 50:d.step({})
		verify((d.meter.dealt>0)!=high,"Only the lob over a low wall hits")
		d.free()
	# A visible enemy behind rock cannot be hit through that rock by
	# area damage or split lasers even if an earlier sweep was clear.
	for id in ["scatter","pulse"]:
		_room({"weapon":id,"alternate":true,"level":3,"still":true,
			"target":"golem","count":1,"distance":2.5,"health":600})
		d.cave._put(0,28,"bedrock")
		var gun:Dictionary=d.weapon_stats()
		var ball:Dictionary=d.projectiles._ball(gun,Vector2(-4,571),Vector2.RIGHT,1,false)
		d.projectiles._detonate(d,ball,{},id=="scatter")
		verify(d.meter.dealt==0 and d.projectiles.bursts.back().ends.is_empty(),id+" wall stops explosion at source")
		ball.p=Vector2(27,551)
		d.projectiles._detonate(d,ball,{},id=="scatter")
		verify(d.meter.dealt>0,id+" clear detonation reaches target beyond sill")
		d.free()
	# No hidden or offscreen target can be found by sweeping the whip.
	_room({"weapon":"arc","alternate":true,"level":3,"still":true,
		"target":"golem","count":1,"distance":3.5,"health":600})
	d.sight.visible.fill(0)
	for i in 20:d.step({"shot":Vector2.RIGHT})
	verify(d.meter.dealt==0,"Whip cannot hit an unlit creature")
	d.sight.visible.fill(1)
	for i in 4:d.step({"shot":Vector2.RIGHT})
	verify(d.meter.dealt>0,"Sweeping a visible creature registers")
	d.free()
