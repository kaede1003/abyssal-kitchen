extends Node
## Controlled 15 m shaft in the actual expedition. Only the shaft and
## its pool are fixtures; flight, tether, impacts and HUD are live.
const Dive=preload("res://game/world/expedition.gd")
const DT:=1.0/60
var d
var errors:=0
var checks:=0
var frames:=0

func check(ok:bool, why:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(why)

func shaft(water:bool,grade:=3)->void:
	if is_instance_valid(d):d.free()
	Game.new_game("story")
	Game.go("base")
	Game.s.protection.jet=grade
	Game.start_dive()
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	d.fauna.mobs.clear()
	var field=d.cave
	for y in range(16):
		for x in range(-1,2):
			var i:int=y*field.width+x+field.half_width
			var filled:=water and y>=11 and y<15
			field._grid[i]="rock" if y==15 else "water" if filled else "air"
			field.physics.liquid.erase(i)
			if filled:field.physics.liquid[i]=240
			field._changed(i)
	d._braked=false
	d._update_position()

func step()->void:
	d.elapsed+=DT
	d._tick_timers(DT)
	d._step_body(DT,0,false,false)
	d._update_position()
	d.view.tick(DT)
	d.hud.tick(DT)

func record(tick:int)->void:
	if not "--film" in OS.get_cmdline_user_args() or tick%5 not in [0,2]:return
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("SHOTS").path_join("jet%04d.png"%frames))
	frames+=1

# Paired visual check. Camera, start position, rope and input schedule
# stay identical. Export every fifth physics step, then play at 12 fps.
func _comparison(folder:String)->void:
	DirAccess.make_dir_recursive_absolute(folder)
	for grade in [0,3]:
		shaft(false,grade)
		for k in 150:step()
		d.jet_held=true
		var n:=0
		for k in 246:
			step()
			if k%5!=0:continue
			await RenderingServer.frame_post_draw
			var frame:=get_viewport().get_texture().get_image()
			check(frame.save_jpg(folder.path_join("jet%d-%02d.jpg"%[grade,n]),.96)==OK,"Flight view")
			n+=1
	d.free()
	await Sound.shutdown()
	print("JET PAIR · ",checks," frames | ",errors," failed")
	get_tree().quit(int(errors>0))


func save_with_inlay()->void:
	var store=preload("res://game/core/storage.gd").new()
	store.folder="user://jet-inlay-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(store.folder)
	for mode in 3:
		Game.new_game("story",42)
		Game.go("base")
		Game.s.protection.jet=3
		var chart:Dictionary=Game.s.world.atlas
		if mode:
			chart.inlays={"14":{"room":"R027","via":"key","depth":111,"day":1,"district":0}}
		if mode==2:
			chart.chapters={"6":{"choice":0,"day":1}}
			Game.Keepsakes.learn(Game.s,6,0)
			chart.tuned_inlay=14
		check(Game.start_dive(),"Deploy rig with ratchet "+str(mode))
		var pilot:=Dive.new()
		add_child(pilot)
		pilot.set_physics_process(false)
		pilot.sync_save()
		var expected:float=[1.5,1.68,1.9][mode]
		check(is_equal_approx(pilot.jet_fuel,expected),"Full rated tank")
		check(store.write(1,Game.s,true),"Write full tank at rated capacity")
		var restored:Dictionary=store.load_slot(1)
		check(is_equal_approx(restored.get("dive",{}).get("jet",-1.),expected),"Read full tank without clamping")
		Game.s.dive.jet=expected+.01
		check(not store._valid(Game.s),"Reject excess fuel")
		pilot.free()
	for file in DirAccess.get_files_at(store.folder):DirAccess.remove_absolute(store.folder.path_join(file))
	DirAccess.remove_absolute(store.folder)


func _ready()->void:
	Game.test_mode=true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--flight=") and DisplayServer.get_name()!="headless":
			await _comparison(arg.trim_prefix("--flight="))
			return
	shaft(false)
	for i in 130:
		step()
		await record(i)
	check(d.grounded and d.hp==60,"15 m dry landing costs 40 HP")
	check(d.flash!=null and d.flash.size==Vector2(1440,810),"Full screen flash")
	var low:float=d.actor.y
	d.jet_held=true
	for i in 90:
		step()
		await record(i)
	check(d.jet_fuel<.001 and low-d.actor.y>150,"Finite thrust lifts the rig")
	d.sync_save()
	check(Game.s.dive.jet<.001,"Save captures empty fuel")
	for i in 35:
		step()
		await record(i)
	check(not d.suspended and d.vel.y>0 and d.jet_fuel<.001,"Empty pack cannot stall or recharge in air")
	for i in 160:
		step()
		await record(i)
	check(d.grounded and d.hp>0 and d.hp<60,"Gravity re-engages after burnout")
	check(d.jet_fuel>1,"Fuel recovers on landing")
	d.hurt(4,d.actor,"测试")
	check(d.flash.modulate.a>.2,"Ordinary hits also flash")
	var hp:float=d.hp
	d.hurt(4,d.actor,"测试")
	check(d.hp==hp,"Invulnerability prevents duplicate damage")
	shaft(true)
	for i in 170:
		step()
		await record(i)
	check(d.hp==d.hp_max and d.wet(),"Water breaks the fall")
	shaft(false)
	d.rope.max_length=130
	for i in 80:step()
	check(d.hp==d.hp_max and not d.grounded,"Taut cable is not a solid landing")
	var previous:=0.
	for level in 4:
		shaft(false,level)
		for tick in 125:step()
		var capacity:float=d.jet_fuel
		var start:float=d.actor.y
		d.jet_held=true
		var burn:=0
		while d.jet_fuel>.0001 and burn<121:
			step()
			burn+=1
		var climb:float=(start-d.actor.y)/20.
		check(absf(burn*DT-capacity)<=DT and absf([.64,.88,1.16,1.50][level]-capacity)<.001,"Rated thrust "+str(level))
		check(climb>previous+1. and climb<=capacity*7.1,"Useful thrust increases with rank")
		previous=climb
		for tick in 180:
			if d.grounded:break
			step()
		check(d.grounded and d.jet_fuel==0.,"A head bump or a skim cannot charge the tank")
		d.sync_save()
		check(is_equal_approx(d.jet_delay,Game.s.dive.jet_delay),"Save landing delay")
		var refill:=0
		while d.jet_fuel<capacity and refill<200:
			step()
			refill+=1
		var seconds:float=d.Outfit.SETTLE[level]+capacity/d.Outfit.CHARGE[level]
		check(absf(refill*DT-seconds)<DT*2,"Grounded recovery with delay")
		print("FLIGHT ",JSON.stringify({"level":level,"tank":capacity,"metres":snappedf(climb,.01),"refill":snappedf(refill*DT,.01)}))
	d.free()
	save_with_inlay()
	await Sound.shutdown()
	print("JET · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
