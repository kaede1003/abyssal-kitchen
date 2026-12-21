extends Node
## Combat fixtures, independent of exploration pilots. Stage the approach
## with a deep tether and bit. From the trigger onward use only actual
## cooldowns, aim assist, collision and AI. No heals or movement inputs.
const Dive=preload("res://game/world/expedition.gd")
const Ruin=preload("res://tests/warden_ruin.gd")
const DT:=1./60.
const LIMIT:=600
var checks:=0
var failures:=0
var before:=false
var rows:=[]


class Meter extends "res://game/world/dive_fauna.gd":
	var losses:=[]
	var impacts:=0
	var start:=0.
	func _damage(m:Dictionary,amount:int,pulse:bool,impact:=false,blade:=false,
			contact:=Vector2.INF,contact_origin:=Vector2.INF)->void:
		var hp:=int(m.hp)
		super._damage(m,amount,pulse,impact,blade,contact,contact_origin)
		if m.kind=="boss" and (blade or pulse) and m.hp<hp:
			losses.append([roundi((dive.elapsed-start)*60),hp-m.hp])
		if m.kind=="boss" and impact:impacts+=hp-int(m.hp)


func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(note)


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.storage.folder="user://guard-loadouts-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var output:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--json="):output=arg.trim_prefix("--json=")
		if arg=="--before":before=true
	for gate in [false,true]:
		for weapon in ["pulse","blade"]:_run(gate,weapon)
	if not output.is_empty() and failures==0:
		var file:=FileAccess.open(output,FileAccess.WRITE)
		check(file!=null,"Write report")
		if file:file.store_string(JSON.stringify({"before":before,"fps":60,"frames":LIMIT,"cases":rows},"\t")+"\n")
	await Sound.shutdown()
	print("GUARD LOADOUTS · %d checks · %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))


func _gate(d:Dive)->bool:
	var door:=d.cave.gate
	for y in door.y:
		if d.cave.solid(door.x,y):d.cave.dig(door.x,y)
	var p:=Dive.center_of(door+Vector2i.UP)
	d.rope.setup(d.cave,d.rope.anchor,Game.attr("rope"),[[p.x,p.y]])
	d._update_position()
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	for t in 180:
		if d.fauna.boss_active:return true
		d.advance(DT,0,true,false,Vector2.DOWN)
	return false


func _hall(d:Dive)->bool:
	if not Ruin.enter(d):return false
	d._reveal(Dive.tile_at(d.actor))
	d.fauna.free_guard.tick(d.fauna,DT,false)
	Game.s.tide_target=14
	return d.summon_guard()


func _ordinary(d:Dive)->int:
	var p:=Vector2i(Game.s.site_x,1)
	for x in 3:d.cave._put(p.x+x,p.y,"air")
	d.rope.setup(d.cave,Dive.center_of(p),Game.attr("rope"),[])
	d._update_position()
	d._reveal(p)
	var mob:=d.fauna.add("crab",p+Vector2i.RIGHT)
	var hp:=int(mob.hp)
	d.fauna.attack(Vector2.RIGHT,d.weapon_stats().ranged,false)
	d.fauna.mobs.erase(mob)
	return hp-int(mob.hp)


func _run(gate:bool,weapon:String)->void:
	Game.new_game("story" if gate else "endless",42 if gate else 43)
	Game.s.site_x=Dive.Caverns.vault_column(Game.cave_seed(),true) if gate else -10
	Game.s.clues=3 if gate else 0
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3}
	Game.s.gear.rope=4
	Dive.Arsenal.fit(Game.s,weapon,[],1)
	Game.go("base")
	check(Game.start_dive(),"Launch")
	var d:=Dive.new()
	var f:=Meter.new()
	d.fauna=f
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	var gun:=d.weapon_stats()
	var ordinary:=_ordinary(d)
	check(ordinary==(15 if weapon=="blade" else 9),"Ordinary target receives original damage")
	d.rope.setup(d.cave,Vector2((Game.s.site_x+.5)*Dive.TILE,-Dive.FOOT.y),Game.attr("rope"),[])
	var triggered:=_gate(d) if gate else _hall(d)
	check(triggered and d.depth>=80,"Open the deep encounter")
	if not triggered:
		d.free()
		return
	var m:Dictionary=f.guardian if gate else f.free_guard.active
	check(gun.level==1 and Game.s.modules.is_empty() and gun.gems.is_empty(),"Starter loadout")
	# Rockfall can hit a segment as the gate opens. Separate the physical
	# impacts and count only weapon damage in the timed comparison.
	var initial:=int(m.hp)
	var early:=f.impacts
	var depth:=d.depth
	var start_hp:=d.hp
	f.start=d.elapsed
	var shots:=0
	var frames:=0
	for t in LIMIT:
		if d.hp<=0 or m.hp<=0 or not d.card.is_empty():break
		var wait:=d.strike_cooldown
		var shot:=f.assist(Vector2(d.facing,0)) if wait<=DT else Vector2.ZERO
		d.advance(DT,0,false,false,Vector2.ZERO,shot,true)
		if d.strike_cooldown>wait:shots+=1
		frames+=1
	var dealt:=0
	for hit in f.losses:dealt+=hit[1]
	var row:={"encounter":"gate" if gate else "ruin","seed":Game.s.world.continent.relief,
		"guardian":m.get("warden","B014"),"depth":depth,"weapon":weapon,"rank":gun.level,
		"ordinary":ordinary,"frames":frames,"shots":shots,"hits":f.losses.size(),
		"damage":dealt,"hit_frame_damage":f.losses,"enemy_max":m.total,"enemy_start":initial,"enemy_end":m.hp,
		"impact_before":early,"impact_during":f.impacts-early,
		"player_start":start_hp,"player_end":d.hp,"cause":d.death_cause,"boss_killed":m.hp<=0}
	print("STAND ",JSON.stringify(row))
	rows.append(row)
	check(frames==LIMIT or d.hp<=0 or m.hp<=0,"Complete window")
	check(shots>0 and f.losses.size()<=shots and initial-m.hp==dealt+f.impacts-early,"Trace reconciles with actual HP")
	if not before:
		check(m.hp>0,"Starter cannot clear by standing")
		for rank in range(1,5):
			f.set("volley_rank",rank)
			var scales:=[32,65,90,100] if gate else [26,58,85,100]
			check(f.call("_pierce",m,100,gate)==scales[rank-1],"Penetration rank %d"%rank)
	d.free()
