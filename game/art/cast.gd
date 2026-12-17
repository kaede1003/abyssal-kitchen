extends RefCounted
## Animated characters in art pixels. Call during the canvas' _draw(), using
## the feet as anchor. 't' is a continuous clock in seconds. Tool aim is a
## local angle in radians measured clockwise from the facing direction.

const Weapons = preload("res://game/art/weapon_art.gd")
const Rig = preload("res://game/art/cast_rig.gd")
const Robot = preload("res://game/art/robot.gd")
const Guests = preload("res://game/art/cast_diners.gd")
const Beasts = preload("res://game/art/cast_beasts.gd")
const ICON_ALIASES := {
	"credits": "coin", "bag": "pack", "sword": "blade", "health": "heart",
	"cup": "achievement", "settings": "options", "wrench": "repair",
	"bowl": "dinner", "shop": "stove", "quest": "journal", "clue": "signal",
}


static func item(c: CanvasItem, p: Vector2, id: String, size: float = 1.0) -> void:
	if id in Weapons.TOOLS or id in Weapons.MODULES:
		Weapons.icon(c,p,id,size*12.0)
		return
	var key: String = ICON_ALIASES.get(id, id)
	if not Rig.Icons.DATA.has(key):
		key = "star"
	var r := Rig.new(c, p, 1, size)
	r.sprite(key, Vector2(-6, -6))
	r.finish()


static func guest(c: CanvasItem, p: Vector2, t: float, kind: String, facing: int = 1, action: String = "idle", size: float = 1.0) -> void:
	var r := Rig.new(c, p, facing, size)
	Guests.pose(r, t, kind, action)
	r.finish()


static func beast(c: CanvasItem, p: Vector2, t: float, kind: String, facing: int = 1, action: String = "idle", size: float = 1.0) -> void:
	var r := Rig.new(c, p, facing, size)
	Beasts.pose(r, t, kind, action)
	r.finish()


static func chef(c: CanvasItem, p: Vector2, t: float, facing: int = 1, action: String = "idle", gear: String = "drill", size: float = 1.0, aim: float = 0.0) -> void:
	Robot.draw(c, p, t, facing, action, gear, size, aim, Robot.current_look(c))
