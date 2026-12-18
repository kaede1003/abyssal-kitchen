extends "res://game/world/dive_view.gd"
## Same projection and sprites as the expedition. No campaign ship in the
## test chamber. Visual overrides never feed into the weapon or enemy RNG.
var emitted := 0
var peak := 0
var flashes := 0

func _target() -> Vector2:
	return dive.center_of(dive.room) - Vector2(240, 198)

func _surface(p: Vector2, _t: float) -> void:
	_box(p, -10, -20, 20, 9, Color("112134"))
	_box(p, -8, -19, 16, 6, Color("47677c"))
	_box(p, -4, -18, 8, 12, Color("182937"))
	_box(p, -3, -15, 6, 5, Color("bd965d"))
	_box(p, -2, -14, 4, 2, Color("ffe89f"))
	for x in [-8, 5]:
		_box(p, x, -17, 3, 2, Color("88ede4"))

func quake(power: float) -> void:
	super.quake(power * dive.cfg.fx.shake)

func burst(p: Vector2, color: Color, count: int, force: float) -> void:
	var n := roundi(count * dive.cfg.fx.sparks)
	emitted += n
	var start := _pieces.size()
	super.burst(p, color, n, force)
	for i in range(start, _pieces.size()):
		_pieces[i].life *= dive.cfg.fx.duration
	peak = maxi(peak, _pieces.size())

func beam(p: Vector2, tip: Vector2, color: Color, width: float, life: float) -> void:
	flashes += 1
	super.beam(p, tip, color, width * dive.cfg.fx.beam_width, life * dive.cfg.fx.duration)

func ring(p: Vector2, color: Color, radius: float, life: float) -> void:
	flashes += 1
	super.ring(p, color, radius, life * dive.cfg.fx.duration)

func slash(p: Vector2, direction: Vector2, radius: float) -> void:
	flashes += 1
	super.slash(p, direction, radius)
	_effects.back().ttl *= dive.cfg.fx.duration


func weapon_fx(gun: Dictionary, direction: Vector2, lines: PackedVector2Array) -> void:
	super.weapon_fx(gun, direction, lines)
	if dive.trace:
		var endpoints := []
		for p in lines: endpoints.append(dive.coords(p))
		dive.mark("rays", {"points": endpoints})
	flashes += 1
	var salvo: Dictionary = _effects.back()
	salvo.ttl *= dive.cfg.fx.duration
	salvo.width = float(dive.cfg.fx.beam_width)

func impact_options()->Dictionary:
	return dive.cfg.fx
