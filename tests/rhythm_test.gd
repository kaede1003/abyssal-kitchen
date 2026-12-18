extends Node
## Input-edge and damage checks use real Expedition and Fauna updates.
const Trial=preload("res://tests/combat_lab/trial.gd")
const Rhythm=preload("res://game/world/combat_rhythm.gd")
const STEP:=1.0/60.0
var d
var checks:=0
var errors:=0
var shots:=""


func check(ok:bool,note:String)->void:
	checks+=1
	if ok:return
	errors+=1
	push_error(note)


func _room(gun:String,count:=1,health:=200,range_m:=1.5,alt:=false)->void:
	if is_instance_valid(d):d.free()
	d=Trial.new()
	d.configure({"weapon":gun,"count":count,"level":1,"health":health,"target":"crab",
		"distance":range_m,"alternate":alt,"pilot":"manual"})
	add_child(d)


func _snap(tag:String)->void:
	if shots.is_empty():return
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	check(img.save_png(shots.path_join(tag+".png"))==OK,"Screenshot "+tag)


func _marks(tag:String)->int:
	var n:=0
	for e in d.view._effects:
		if e.kind=="accent" and e.style==tag:n+=1
	return n


func _duel(method:String)->void:
	_room("blade")
	var foe:Dictionary=d.foe
	foe.cool=0
	d.step()
	check(foe.state=="charge","Natural warning")
	var edge:=.24 if method=="early" else .13
	for frame in 90:
		if foe.timer<=edge:break
		d.step()
	check(foe.state=="charge" and foe.timer>0,"Within warning")
	if method=="tap":await _snap("window")
	if method=="held":
		d.strike_cooldown=.024
		d.step({"shot":Vector2.RIGHT})
	if method=="cover":d.cave._put(0,d.room.y,"dense")
	var before:int=foe.hp
	var power:int=d.weapon_stats().power
	d.step({"shot":Vector2.RIGHT,"assist":method=="assist"})
	var loss:=before-int(foe.hp)
	if method=="tap":
		check(foe.state=="stun" and foe.stun>.40,"Melee interrupts committed attack")
		check(loss==power+roundi(power*.4),"One riposte bonus")
		check(_marks("counter")==1,"Counter effect at the impact")
		for i in 4:d.step()
		await _snap("counter")
		for i in 38:d.step()
		check(d.hp==d.hp_max and _marks("counter")==0,"Interrupted attack never hits, accents expire")
	else:
		check(loss==(0 if method=="cover" else power),"Basic damage only "+method)
		check(_marks("counter")==0 and foe.state!="stun","No accidental interrupt "+method)


func _finish()->void:
	_room("lance",3,8,3.5)
	d.jet_fuel=.24
	d.fauna.attack(Vector2.RIGHT,true,false)
	check(d.fauna.mobs.is_empty(),"Piercing volley takes three targets")
	check(is_equal_approx(d.jet_fuel,.24+Rhythm.REFILL) and d.fauna.rhythm.streak==0,"One fuel grant")
	check(_marks("finish")==1,"One finisher")
	for i in 8:d.view.tick(STEP)
	await _snap("trinity")
	_room("lance",2,8,3.5)
	d.fauna.attack(Vector2.RIGHT,true,false)
	check(d.fauna.rhythm.streak==2 and _marks("finish")==0,"No premature reward")
	d.fauna.rhythm.trigger(Vector2.RIGHT,false)
	d.fauna.rhythm.tick(.37)
	d.sync_save()
	var fields:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s.dive.rhythm)))
	var restored=Rhythm.new()
	restored.restore(fields)
	check(restored.held and restored.streak==2 and is_equal_approx(restored.left,Rhythm.GRACE-.37),"Saved input latch and streak")
	restored.tick(Rhythm.GRACE)
	check(restored.streak==0,"No lifetime stacking")
	restored.restore({})
	check(not restored.held and restored.streak==0,"Legacy empty save")
	_room("pulse",3,1,1.0)
	d.jet_fuel=.2
	d.fauna.explode()
	check(d.fauna.rhythm.streak==0 and is_equal_approx(d.jet_fuel,.2),"Supply damage earns no fuel")
	_room("lance",3,8,3.5)
	Game.settings.motion=false
	d.fauna.attack(Vector2.RIGHT,true,false)
	check(d.jet_fuel==d.JET_CAPACITY and d.view._impulse==Vector2.ZERO,"Capped tank and reduced motion")
	Game.settings.motion=true


func _projectiles()->void:
	for gun in ["pulse","scatter","arc"]:
		_room(gun,2,330,3.5 if gun=="arc" else 5.0,true)
		var before:float=d.remaining()
		var shot:=Vector2.RIGHT
		for i in 58:
			if i>0 and gun!="arc":shot=Vector2.ZERO
			d.step({"shot":shot})
			if i==10 or i==0 and gun=="arc":await _snap(gun+"-air")
			if d.remaining()<before:break
		check(d.remaining()<before,"Physical projectile makes contact "+gun)
		if gun=="arc":
			check(not d.projectiles.cord.hit.is_empty(),"Moving lash contact")
		else:
			check(not d.projectiles.bursts.is_empty(),"Detonation "+gun)
			var rim:PackedVector2Array=d.projectiles.bursts.back().rim
			check(rim.size()==(24 if gun=="scatter" else 0),"Only a grenade has an occlusion rim")
			for v in rim:check(v.length()<=36.001,"Clipped rim")
		for j in 5:d.step({"shot":shot})
		await _snap(gun+"-impact")


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	for method in ["tap","held","early","assist","cover"]:await _duel(method)
	await _finish()
	await _projectiles()
	d.free()
	await Sound.shutdown()
	print("RHYTHM · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
