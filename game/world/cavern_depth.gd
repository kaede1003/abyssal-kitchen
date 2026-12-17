extends RefCounted
## Full-width distant environments. Parallax, haze, schools, silhouettes
## and hard terrain are composited in this order, in a single 2D viewport.
const Undersky = preload("res://game/world/undersky.gd")
const Veil = preload("res://game/world/undersky_veil.gd")
var atmosphere := Undersky.new()
var survey := Veil.new()


func paint(c: CanvasItem, cam: Vector2, mine, player: Vector2, t: float) -> void:
	atmosphere.paint(c, cam, mine, player, t)
	atmosphere.motes(c, cam, mine, player, t)


func veil(c: CanvasItem, cam: Vector2, mine, player: Vector2) -> void:
	survey.paint(c, cam, mine, player)
