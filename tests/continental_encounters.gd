extends Node
## Steer every encounter from an actual surface stop. Equipment and clues
## are fixtures here; movement, terrain, attack reach and loot stay live.
const Dive=preload("res://game/world/expedition.gd")
const Pilot=preload("res://tests/hunt_inputs.gd")
const Elites=preload("res://game/world/dive_elites.gd")
const DT:=1.0/60
var d
var checks:=0
var failures:=0
var shots:=""
var _stored:={}


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var only:=0
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--depth="):only=int(s.trim_prefix("--depth="))
		if s.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=s.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	for test in [[26,-20,2,1,1],[58,40,3,3,2],[92,-60,3,5,3],[144,0,4,7,4]]:
		if only==0 or only==test[0]:await _run(test)
	if is_instance_valid(d):d.free()
	await Sound.shutdown()
	print("CONTINENTAL FIGHTS · %d checks | %d failed"%[checks,failures])
	get_tree().quit(1 if failures else 0)


func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(note)


func _capture(label:String)->void:
	if shots.is_empty() or _stored.has(label):return
	_stored[label]=true
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(shots.path_join(label+".png"))==OK,"Save actual gameplay frame")


func _run(job:Array)->void:
	if is_instance_valid(d): d.free()
	Game.new_game("story",42)
	var goal:=int(job[0])
	var boss:=goal==144
	Game.s.protection={"bit":job[3],"rod":job[4],"mask":job[4],"lamp":job[4],"shell":job[4]}
	Game.s.gear.rope=job[2]
	Game.s.gear.drill=job[4]
	Game.s.gear.armor=job[2]
	Game.s.gear.oxygen=job[2]
	Game.s.gear.pulse=job[4]
	Game.s.weapon="pulse"
	Game.s.site_x = Dive.Caverns.vault_column(Game.s.seed_id,true) if boss else job[1]
	if boss:Game.s.clues=3
	Game.go("base")
	check(Game.start_dive(),"Enter from a normal day")
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	check(d.cave.stops.has(Game.s.site_x),"Pilot used a surface landing site")
	await fight(goal)

# Reuse the same inputs when recording a journey from an earlier checkpoint.
func fight(goal:int,frame_hook:=Callable())->void:
	var boss:=goal==144
	var unit:Dictionary={}
	if not boss:
		for m in d.fauna.mobs:
			if m.elite==goal:unit=m
		check(not unit.is_empty(),"Elite spawned at %d m"%goal)
		if unit.is_empty():return
	var stared:=false
	var farthest:=0.0
	var start:Vector2=d.actor
	var seen:=false
	var fired:=false
	var last:=0
	for frame in (Pilot.Gate.LIMIT if boss else 5200):
		if d.hp<=0 or not d.card.is_empty() or Game.s.boss_dead:break
		if not boss and Game.s.world.elites.has(str(goal)):break
		farthest=maxf(farthest,absf(d.actor.x-start.x))
		if d.hp<d.hp_max*0.48 and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<24 and Game.s.consumables.air>0:d.use_supply("air")
		if not shots.is_empty():
			if boss and d.fauna.boss_active and not d.fauna.guardian.is_empty():
				var g:Dictionary=d.fauna.guardian
				var mark:=str(g.plates.count(0))+"-broken"
				if g.state=="resonance" or g.state=="rebound":mark=g.state
				await _capture("144-"+mark)
			elif not boss and d.depth>=goal-3 and unit.hp>0:
				var point:Vector2=unit.p-Vector2(0,4)
				if d.fauna._target_visible(unit,point):
					await _capture(str(goal)+"-"+unit.state)
		if d.fauna.boss_active:
			seen=true
			Pilot.run(d,DT)
		elif not boss and d.depth>=goal-3:
			var at:Vector2=unit.p-Vector2(0,4)
			var delta:Vector2=at-d.actor
			var visible:bool=d.fauna._target_visible(unit,at)
			var dir:=int(signf(delta.x)) if absf(delta.x)>(74 if visible else 8) else 0
			if visible:
				seen=true
				if not stared:
					print("Contact ",goal," m from ",d.actor," unit ",unit.p)
					stared=true
			if "--trace" in OS.get_cmdline_user_args() and frame%120==0:
				print("F ",frame," actor ",d.actor," foe ",unit.p," hp ",unit.hp," ",unit.state," visible ",visible," delta ",delta," clear ",d.fauna._visible(d.actor,at)," floor ",d.cave.fluid_at(unit.p)," hold ",d.suspended," shots ",d.strike_cooldown)
			if unit.has("snare"):dir=1 if delta.x>=0. else -1
			var need_rise:bool=(unit.state=="charge" and unit.pattern=="breaker") or d.exposure=="lava"
			var pull:bool=need_rise and d.actor.y>unit.p.y-51
			var fire:Vector2=delta.normalized() if visible else Vector2.ZERO
			var dig:=delta.normalized() if not visible else Vector2.ZERO
			if not visible and d.grounded and delta.y< -12 and d.find_tile(dig)==d.NONE:
				var jump:=InputEventKey.new()
				jump.keycode=KEY_SPACE
				jump.pressed=true
				d._unhandled_input(jump)
			fired=fired or not fire.is_zero_approx()
			d.advance(DT,dir,not need_rise and delta.y>22,pull,dig,fire)
		else:
			var attack:=Vector2.ZERO
			if d.fauna.combat and d.exposure!="lava":
				for foe in d.fauna.mobs:
					if foe.kind=="boss" or foe.elite or not foe.wake:continue
					if foe.p.distance_to(d.actor)<=107 and d.fauna._target_visible(foe,foe.p):
						attack=(foe.p-d.actor).normalized()
						break
			var drill:=Vector2.DOWN if attack.is_zero_approx() else Vector2.ZERO
			d.advance(DT,0,true,false,drill,attack)
		if frame_hook.is_valid():await frame_hook.call(seen)
		if frame%360==359:
			print("Route ",goal," f",frame," p ",d.actor," hp ",d.hp," drill ",d.drill_cell," at ",d.cave.tile(d.drill_cell.x,d.drill_cell.y)," live ",d.fauna.combat," ",d.hint_text)
		if d.depth>last+29:
			last=d.depth
			print("Descent ",goal," · ",d.depth," hp ",d.hp," O2 ",int(d.oxygen))
	if not shots.is_empty() and (Game.s.boss_dead or (not boss and unit.hp<=0)):
		for i in 14:
			d.advance(DT)
			if i in [3,10]: await _capture("%d-aftermath-%02d"%[goal,i])
	print("Station ",Game.s.site_x," goal ",goal," hp ",d.hp," p ",d.actor," deep ",d.deepest,
		" time ",snappedf(d.elapsed,0.1)," distance ",snappedf(farthest,0.1)," hint ",d.hint_text," cause ",d.death_cause)
	check(d.hp>0 and seen,"Found a live, visible target %d m after the approach"%goal)
	if boss:
		check(Game.s.boss_dead,"Finish the physical deep guardian")
		var count:=Game.count("core",true)
		for box in d.caches:count+=int(box.items.get("core",0))
		check(count==1,"The unique core can be recovered")
	else:
		check(fired and unit.hp==0 and Game.count("carapace")==1,"Reach and defeat guardian %d"%goal)
		check(Game.count(Game.PARTS[goal])==1,"Recover the appropriate ship component at %d m"%goal)
