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

func shaft(water:bool)->void:
	if is_instance_valid(d):d.free()
	Game.new_game("story")
	Game.go("base")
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

func _ready()->void:
	Game.test_mode=true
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
	d.free()
	await Sound.shutdown()
	print("JET · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
