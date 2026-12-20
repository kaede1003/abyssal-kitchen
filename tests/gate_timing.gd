extends RefCounted
## Observe a real combat input frame. The cooldown can overlap a later
## frame, so count each part of it only once. Damage without a discharge
## (including a falling rock hitting the guardian) earns no firing time.
var boss:Dictionary
var home:Vector2
var started:=0.
var initial:=0
var opening_hp:=0.
var opening_air:=0.
var min_hp:=INF
var min_air:=INF
var meds:=0
var tanks:=0
var shots:=0
var hits:=0
var other:=0
var damage:=0
var travel:=0.
var peak:=0.
var effective:=0.
var last_hit:=-INF
var shields:=0
var pressure:=0.
var _hp:=0
var _wait:=0.
var _cool:=0.
var _position:Vector2


func _init(d)->void:
	boss=d.fauna.guardian
	initial=boss.hp
	started=d.elapsed
	home=d.actor
	opening_hp=d.hp
	opening_air=d.oxygen
	meds=Game.s.consumables.med
	tanks=Game.s.consumables.air


func before(d)->void:
	_hp=boss.hp
	_wait=d.strike_cooldown
	_cool=d.reflector.cooldown
	_position=d.actor


func after(d)->void:
	var loss:=_hp-int(boss.hp)
	if d.strike_cooldown>_wait:
		shots+=1
		if loss>0:
			hits+=1
			effective+=minf(d.strike_interval,d.elapsed-last_hit)
			last_hit=d.elapsed
	else:other+=loss
	if _cool<=0. and d.reflector.cooldown>0:shields+=1
	pressure=maxf(pressure,boss.get("press_age",0.))
	damage+=loss
	min_hp=minf(min_hp,d.hp)
	min_air=minf(min_air,d.oxygen)
	travel+=_position.distance_to(d.actor)
	peak=maxf(peak,home.distance_to(d.actor))


func report(d,stand:=false)->Dictionary:
	return {"warden":Game.s.warden,"fixed":stand,"elapsed":snappedf(d.elapsed-started,.001),
		"damage":damage,"initial":initial,"left":boss.hp,"shots":shots,"hits":hits,"other":other,
		"opening_hp":opening_hp,"hp":d.hp,"hp_min":min_hp,"opening_air":opening_air,
		"oxygen":d.oxygen,"oxygen_min":min_air,"med":meds-Game.s.consumables.med,
		"air":tanks-Game.s.consumables.air,"effective":snappedf(effective,.001),
		"dps":snappedf(damage/maxf(.001,d.elapsed-started),.01),"shields":shields,
		"pressure":pressure,"travel":travel,"peak":peak,"victory":Game.s.boss_dead,
		"core":Game.count("core",true),"cause":d.death_cause}
