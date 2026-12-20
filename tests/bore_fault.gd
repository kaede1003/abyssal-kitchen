extends "res://tests/warden_patterns.gd"
## Repeat a locked attack with and without a platform. The ground
## disappears through the normal support API between warning and strike.
const Drill=preload("res://game/world/dive_borer.gd")
const Hud=preload("res://game/world/dive_hud.gd")

class Shaft extends Arena:
	var half_width:=48
	var depth:=80


func _ready()->void:
	Game.test_mode=true
	Game.new_scenario("story",42)
	Sound.set_levels(0,0,0)
	key="B014"
	for side in [-1,1]:
		for reaction in ["stay","drill","dodge","parry","tunnel"]:
			_pulse(side,reaction)
	_check_reach()
	_hit_notes()
	await Sound.shutdown()
	print("BORE FAULT · %d checks | %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))


func _pulse(side:int,reaction:String)->void:
	var d:=Shaft.new()
	var f:=Fauna.new()
	f.dive=d
	var m:={"round":1,"damage_scale":1.,"plates":[0,0,0,10,10,10]}
	var cell:=Vector2i(10*side,51)
	d.gate.x=cell.x
	d.vault.x=cell.x
	d.actor=d.center_of(cell+Vector2i.UP)
	d.shell[cell]=true
	check(not Drill.Fault.prepare(f,m),"No new cast in small legacy worlds")
	m.gate_pool=126000
	check(Drill.Fault.prepare(f,m) and m.faults.size()==3,"Three locked pillars")
	check(m.target==Vector2(cell*20)+Vector2(10,-8),"Mark follows the rock surface")
	# As on disk, all anchor cells are numbers rather than object references.
	m.faults=JSON.parse_string(JSON.stringify(m.faults))
	match reaction:
		"drill":d.break_support(cell)
		"dodge":d.actor.y-=60.
		"parry":m.brace=true
		"tunnel":d.shell[cell+Vector2i(0,-2)]=true
	Drill.Fault.fire(f,m)
	check(d.impacts==int(reaction=="stay"),"Locked ground response "+reaction)
	check(m.faults.size()==(2 if reaction in ["drill","tunnel"] else 3),"Only valid vents animate")
	check(m.state=="strike" and m.timer>0.,"Strike resolves once")
	d.finish()


func _check_reach()->void:
	var m:={"round":1,"gate_pool":126000,"plates":[10,10,10,10,10,10]}
	var intact:=Drill._reach(m)
	m.plates.fill(0)
	check(Drill._reach(m)<intact-100,"A shorter chain can turn inside weapon range")
	m.round=4
	check(Drill._reach(m)==intact,"Periodic long pass")


func _hit_notes()->void:
	var d:=Shaft.new()
	var hud:=Hud.new()
	hud.dive=d
	hud.float_text(d.actor,"断甲",Color.WHITE)
	for i in 4:hud.guardian_hit(d.actor,23,"击穿 ",Color.WHITE)
	check(hud._notes.size()==2 and hud._notes.back().total==92,"Coalesce automatic fire but keep armour notice")
	hud.guardian_hit(d.actor,19,"",Color.WHITE)
	check(hud._notes.size()==2 and hud._notes.back().text=="19","A different impact starts another count")
	hud._notes.back().age=.38
	hud.guardian_hit(d.actor,22,"",Color.WHITE)
	check(hud._notes.back().total==22,"A long gap resets the burst")
	hud.free()
	d.finish()
