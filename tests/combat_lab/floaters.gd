extends "res://game/world/dive_hud.gd"

func setup(screen) -> void:
	dive = screen
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func tick(dt: float) -> void:
	for i in range(_notes.size() - 1, -1, -1):
		_notes[i].age += dt
		if _notes[i].age >= 1.04:
			_notes.remove_at(i)
	queue_redraw()

func _draw() -> void:
	if dive.cfg.fx.numbers: _floaters()

func drill_held() -> bool:
	return false
