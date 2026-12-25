extends Control
## Retired guestbook stub: guest seat reservation has been completely removed.
## Kept as a safe no-op stub only so legacy preloads never break at parse time;
## zero runtime UI is ever spawned.
signal closed
const Guests = preload("res://game/food/regulars.gd")


static func tag(_host: Control, _area: Rect2, _open: Callable, _letters: Array = []) -> void:
	pass


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	call_deferred("emit_signal", "closed")


func handle_back() -> bool:
	return false
