extends Node
## Compare identical fully-built loadouts in the same dry corridor. No
## healing, no injected damage. The second pilot uses only game commands.
const Trial=preload("res://tests/combat_lab/trial.gd")
const Hunt=preload("res://game/world/district_hunters.gd")
const Matchups:=[["crab",3],["mole",7],["slime",10],["E026",3],["E058",3],["E092",3],["B010",10]]
var errors:=0
var checks:=0

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(why)


func duel(target:String,theme:int,move:bool)->Dictionary:
	var d:=Trial.new()
	d.configure({"pilot":"manual","target":target,"distance":2.0,"count":1,"seconds":18,
		"weapon":"pulse","armor":4,"level":4,"parts":["ward","overdrive"],"gems":["ember","echo"]})
	add_child(d)
	Game.s.world.district=18
	Game.s.world.theme=theme
	if not target.begins_with("B") and not d.foe.elite:
		var wing:Dictionary=d.fauna.add("bat",d.room)
		wing.p=d.actor+Vector2(-46,-24)
		wing.home=wing.p
		Game.s.site_x=26
		Hunt.pair(d.fauna)
		d.initial_target+=int(wing.hp)
	d.foe.cool=0
	var evade:=0
	var direction:=0
	while d.outcome.is_empty():
		var keys:={"assist":true,"shot":d.fauna.assist(Vector2(d.facing,0)) if d.strike_cooldown<=d.DT else d.aim}
		if move:
			var foe:Dictionary=d.foe
			if foe.state=="resonance":
				var gap:float=d.actor.x-foe.mark_x
				if absf(gap)<43:keys.steer=1 if foe.mark_x<=d.center_of(d.room).x else -1
				evade=0
			elif evade<=0 and foe.state=="charge" and foe.timer<=(.60 if foe.pattern=="spurs" else .41):
				evade=38 if foe.pattern=="spurs" else 27
				direction=0
				if foe.pattern=="arc_lens" or foe.get("fury",-1)==2:
					direction=1 if d.actor.x<d.center_of(d.room).x else -1
			if evade>0:
				keys.winch=direction==0
				keys.steer=direction
				evade-=1
		d.step(keys)
	var result:=d.result()
	d.free()
	return result


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var standing:=0.0
	var mobile:=0.0
	for entry in Matchups:
		var hold:=duel(entry[0],entry[1],false)
		var dodge:=duel(entry[0],entry[1],true)
		check(hold.hp_start==dodge.hp_start and hold.target_start==dodge.target_start and hold.profile==dodge.profile,"Same build and foes")
		check(dodge.outcome=="clear",entry[0]+" can be defeated by reacting")
		print("%s HP=%d target=%d | hold %s %.2fs -%d | react %s %.2fs -%d"%[
			entry[0],hold.hp_start,hold.target_start,hold.outcome,hold.seconds,hold.hp_lost,
			dodge.outcome,dodge.seconds,dodge.hp_lost])
		if entry[0].begins_with("B"):
			check(hold.outcome!="clear" and dodge.hp_lost<hold.hp_lost,"Armour alone cannot solve a guardian")
		if entry[0].begins_with("E"):
			check(hold.hp_lost>0,"A stationary pilot cannot race the entire elite warning")
			standing+=hold.hp_lost
			mobile+=dodge.hp_lost
	check(standing>mobile*2,"Reacting substantially reduces cumulative elite pressure")
	print("Elite total ",standing," vs ",mobile)
	await Sound.shutdown()
	print("DISTRICT DUEL · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
