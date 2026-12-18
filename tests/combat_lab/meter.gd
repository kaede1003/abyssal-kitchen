extends "res://game/world/dive_fauna.gd"
## Observe actual HP deltas around production attacks. A shotgun volley can
## contact several creatures, but counts as one discharge for accuracy.
var shots := 0
var landed := 0
var contacts := 0
var hits := 0
var dealt := 0
var weapon_damage := 0
var kills := 0
var first_hit := -1
var broken := 0
var motions := 0
var strikes := 0
var _firing := false



func attack(direction: Vector2, ranged: bool, assisted: bool) -> void:
	var before := dealt
	var old_hp: float = dive.hp
	var taken: float = dive.taken
	shots += 1
	_firing = true
	dive.mark("fire", {"dir": dive.coords(direction), "origin": dive.coords(dive.actor)})
	super.attack(direction, ranged, assisted)
	_firing = false
	if dealt > before: landed += 1
	# If the shot reflected, count only actual repair, never damage prevented.
	dive.healed += maxf(0.0, dive.hp - old_hp + dive.taken - taken)


var _before_flight:=0.0


func flight_start()->void:
	_before_flight=dive.hp+dive.taken
	_firing=true


func flight_end(count_volley:bool)->void:
	if count_volley:landed+=1
	dive.healed+=maxf(0,dive.hp+dive.taken-_before_flight)
	_firing=false


func _damage(m: Dictionary, amount: int, pulse: bool, impact := false, blade := false,
		contact: Vector2 = Vector2.INF, contact_origin := Vector2.INF) -> void:
	var hp_before := int(m.hp)
	var plates: Array = m.get("plates", []).duplicate()
	var section := -2
	if _firing and contact.is_finite() and not plates.is_empty() and wyrm.has_method("section"):
		section = int(wyrm.call("section", contact))
	super._damage(m, amount, pulse, impact, blade, contact, contact_origin)
	var loss := maxi(0, hp_before - int(m.hp))
	if _firing:
		contacts += 1
		weapon_damage += loss
	if loss > 0:
		hits += 1
		dealt += loss
		if first_hit < 0: first_hit = dive.frame
		if int(m.hp) == 0: kills += 1
	for i in plates.size():
		if plates[i] > 0 and m.plates[i] <= 0:
			broken += 1
			dive.mark("break", {"section": i})
	if dive.trace:
		dive.mark("contact", {"source": "weapon" if _firing else ("rock" if impact else "supply"),
			"loss": loss, "target": m.lab_id, "hp": int(m.hp), "section": section,
			"at": dive.coords(contact if contact.is_finite() else m.p)})


func _prepare(m: Dictionary) -> void:
	motions += 1
	super._prepare(m)
	dive.mark("charge", {"pattern": m.pattern})


func _strike(m: Dictionary) -> void:
	strikes += 1
	super._strike(m)
	dive.mark("strike", {"pattern": m.pattern})


func tick(dt: float) -> void:
	if not dive.cfg.still:
		super.tick(dt)
		return
	# Control conditions leave the real hit tests and mitigation alone. Skip
	# only steering, knockback and enemy attacks; freeze boss pose as drawn.
	aftermath.advance(self, dt)
	for m in mobs:
		m.vel = Vector2.ZERO
		m.hurt = maxf(0.0, m.hurt - dt)
