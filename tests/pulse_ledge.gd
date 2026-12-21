extends Node
## Shot from below a ledge. Use a real laboratory cave, tether, visibility,
## creature damage and renderer. Only starting positions are fixtures.
const Trial=preload("res://tests/combat_lab/trial.gd")
const Fire=preload("res://game/world/weapon_fire.gd")
const Life=preload("res://game/field/life.gd")
var checks:=0
var failed:=0


func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(note)


func _range_at(side:int,modern:=true):
	var d:=Trial.new()
	d.configure({"weapon":"pulse","target":"mole","pilot":"manual","still":true,"count":1,"seed":42},true)
	add_child(d)
	Game.s.world.atlas={"crosscut":true} if modern else {}
	d.rope.setup(d.cave,Vector2(-70*side,460),24,[[-70*side,571]])
	d.foe.p=Vector2(39*side,533)
	d.foe.home=d.foe.p
	d.view.cam=Vector2(-240,390)
	d.cave._put(-2 if side<0 else 1,27,"bedrock")
	d.sight.visible.resize(d.seen.size())
	d.sight.visible.fill(1)
	return d


func _shot(d,aim:Vector2)->Vector2:
	d.fauna.attack(d.actor.direction_to(aim),true,false)
	var effect:Dictionary=d.view._effects.back()
	check(effect.kind=="salvo" and effect.id=="pulse" and effect.rays.size()==2 and effect.rays[0]==d.actor,"One actual beam from the robot")
	return effect.rays[1]


func _exposed(side:int,modern:bool)->void:
	var d=_range_at(side,modern)
	var center:Vector2=d.foe.p
	var aim:=center+Vector2.UP*4
	var direction:Vector2=d.actor.direction_to(aim)
	check(not d.fauna._visible(d.actor,center) and d.fauna._visible(d.actor,aim),"Only the torso is behind cover")
	var contact:=Fire.intersection(d.actor,direction,d.weapon_stats().reach,center,8.)
	var hp:int=d.foe.hp
	var end:=_shot(d,aim)
	print("Pulse side ",side," modern ",modern," contact ",contact," FX ",d.actor.distance_to(end)," loss ",hp-d.foe.hp)
	check(contact>0. and end.distance_to(d.actor+direction*contact)<.02,"Beam ends on exposed body")
	check(hp-d.foe.hp==d.weapon_stats().power and d.meter.contacts==1,"Single pulse hit at either angle")
	d.free()


func _occlusion(side:int)->void:
	var d=_range_at(side)
	var hp:int=d.foe.hp
	var center:Vector2=d.foe.p
	var aim:=center
	var direction:Vector2=d.actor.direction_to(aim)
	var previous:Vector2=d.fauna._trace(d.actor,direction,d.weapon_stats().reach)
	check(not d.fauna._visible(d.actor,previous),"A corner that the old two-pixel probe missed")
	var tip:=_shot(d,aim)
	# Directly probe the inflated rock face. The visibility test assumes
	# open endpoints and sorts them left-to-right, so it cannot be used
	# with an endpoint deliberately inside the rock in both directions.
	var solid:=Rect2(-40 if side<0 else 20,540,20,20).grow(.499)
	check(d.fauna._visible(d.actor,tip) and not solid.has_point(tip) and solid.has_point(tip+direction*.10),"Clip at first solid corner")
	check(d.foe.hp==hp and tip.x*side<21,"No pulse through bedrock")
	d.cave._put(-2 if side<0 else 1,27,"air")
	d.sight.visible.fill(0)
	_shot(d,center)
	check(d.foe.hp==hp,"Explored but unseen target is not damageable")
	d.sight.visible.fill(1)
	_shot(d,center+Vector2.UP*12)
	check(d.foe.hp==hp,"A real miss stays a miss")
	_shot(d,center)
	check(hp-d.foe.hp==d.weapon_stats().power,"Open center remains damageable")
	d.free()


func _specimen()->void:
	var d=_range_at(-1)
	d.fauna.mobs.clear()
	d.life=Life.new()
	var animal:=Life.Motion.actor({"x":-2,"y":26,"side":1,"phase":0},Life.Data.row("C005"))
	animal.p=Vector2(-39,533)
	animal.awake=true
	d.life.actors.append(animal)
	var state:Dictionary=Game.s.duplicate(true)
	var aim:Vector2=animal.p+Vector2.UP*4
	d.sight.visible.fill(0)
	_shot(d,aim)
	check(d.hud._notes.is_empty(),"No wildlife indicator in fog")
	d.sight.visible.fill(1)
	_shot(d,animal.p)
	check(d.hud._notes.is_empty(),"No wildlife indicator through a solid ledge")
	_shot(d,aim)
	_shot(d,aim)
	check(d.hud._notes.size()==1 and d.hud._notes.front().text=="无伤害 · 靠近按 E 采收","One collection cue on sustained fire")
	check(Game.s==state and d.life.actors.size()==1 and not d.meter.contacts,"No kill, drop or free catalogue credit")
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	_exposed(-1,false)
	_exposed(1,false)
	_exposed(-1,true)
	_exposed(1,true)
	_occlusion(-1)
	_occlusion(1)
	_specimen()
	await Sound.shutdown()
	print("PULSE LEDGE · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed!=0))
