extends Node
## Controlled collision tests, using the actual rhythm edge, the bolt's
## moving tip, real segment length and the projectile's current link.
const King = preload("res://game/world/reef_king.gd")
const Pattern = preload("res://game/world/reef_king_patterns.gd")
const Forge = preload("res://game/world/forge_chapter_dens.gd")
const Rhythm = preload("res://game/world/combat_rhythm.gd")
var failed := 0
var checks := 0


class Bay extends RefCounted:
	var actor := Vector2(72, 131)
	var cam := Vector2.ZERO
	var blocked := false
	var rhythm = Rhythm.new()
	var dive: Bay:
		get: return self
	var hud: Bay:
		get: return self
	var fauna: Bay:
		get: return self
	var view: Bay:
		get: return self

	func _target_visible(_m, _p) -> bool: return not blocked
	func _visible(_a, _b) -> bool: return not blocked
	func burst(_p, _color, _n, _power) -> void: pass
	func ring(_p, _color, _r, _dt) -> void: pass
	func accent(_id, _p, _v, _color, _dt) -> void: pass
	func beam(_a, _b, _color, _r, _dt) -> void: pass
	func float_text(_p, _text, _color) -> void: pass


class Launcher extends King:
	func clear(_d, _p: Vector2) -> bool: return true


func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failed += 1
	push_error(message)


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	_echo()
	for form in ["lance", "storm"]:
		for fraction in [.3, .65, .66, .84, .93, .94]:
			_bolt(form, fraction)
	await Sound.shutdown()
	print("SIDE COUNTERS · ", checks, " checks | ", failed, " failed")
	get_tree().quit(int(failed > 0))


func _echo() -> void:
	var bay := Bay.new()
	var den := Forge.new()
	var m := {"p":Vector2(87, 131), "hunt":"forge", "hp":192, "fins":[0,0], "phase":"echo", "timer":.31}
	den.active = m
	bay.rhythm.trigger(Vector2.RIGHT, false)
	check(not den.parry_echo(bay,m,m.p), "A swing before the flash misses")
	m.timer = .24
	bay.rhythm.trigger(Vector2.RIGHT, false)
	check(not den.parry_echo(bay,m,m.p), "Holding the blade cannot parry")
	bay.rhythm.trigger(Vector2.ZERO, false)
	bay.rhythm.trigger(Vector2.RIGHT, true)
	check(not den.parry_echo(bay,m,m.p), "Assisted swing cannot parry")
	bay.rhythm.trigger(Vector2.ZERO, false)
	bay.rhythm.trigger(Vector2.RIGHT, false)
	bay.blocked = true
	check(not den.parry_echo(bay,m,m.p), "A wall protects the bell")
	bay.blocked = false
	check(den.parry_echo(bay,m,m.p), "A clean manual return catches the second beat")
	check(m.phase == "heart" and m.timer > 1.32 and m.hp == 192, "Earn time, no free damage")
	check(not bay.rhythm.spend_edge(), "Only one counter per press")


func _bolt(form: String, fraction: float) -> void:
	var bay := Bay.new()
	var h := Launcher.new()
	h.anchor = Vector2(100, 135)
	var p := {"form":form, "cut":false, "link":Pattern.LINKS[form]}
	h.task = {"phase":"siege", "pattern":p, "clock":fraction, "duration":1.,
		"side":1, "span":100, "rise":0, "lock_x":27., "lock_y":-4., "age":0., "x":91.}
	var axis: Vector2 = bay.actor.direction_to(Pattern.spear(h))
	check(not Pattern.intercept(h,bay,axis,10.,false), "No interception beyond actual travel")
	bay.blocked = true
	check(not Pattern.intercept(h,bay,axis,145.,false), "Rock blocks a shot")
	bay.blocked = false
	var cut := Pattern.intercept(h,bay,axis,145.,false)
	check(cut == (fraction <= .93) and p.cut == cut, "Tip interception follows its active interval")
	check(p.link.is_empty() == (fraction >= .66 and fraction <= .93), "Only the gold window cancels follow-up")
	check(not Pattern.intercept(h,bay,axis,145.,false), "A cut shot cannot be claimed twice")
