extends RefCounted
## Animated characters in art pixels. Call during the canvas' _draw(), using
## the feet as anchor. 't' is a continuous clock in seconds. Tool aim is a
## local angle in radians measured clockwise from the facing direction.

const Weapons = preload("res://game/art/weapon_art.gd")
const Rig = preload("res://game/art/cast_rig.gd")
const Robot = preload("res://game/art/robot.gd")
const Guests = preload("res://game/art/cast_diners.gd")
const Beasts = preload("res://game/art/cast_beasts.gd")
const IconAtlas = preload("res://game/art/cast/icons_layout.gd")
const ICONS_HD: Texture2D = preload("res://game/art/cast/icons_hd.png")
static var _icons_sheet: Texture2D
const V23_DISHES := {
	"moss_salad": preload("res://game/art/v23/dishes/moss_salad.png"),
	"spore_chowder": preload("res://game/art/v23/dishes/spore_chowder.png"),
	"tide_sashimi": preload("res://game/art/v23/dishes/tide_sashimi.png"),
	"pearl_stew": preload("res://game/art/v23/dishes/pearl_stew.png"),
	"crystal_skewers": preload("res://game/art/v23/dishes/crystal_skewers.png"),
	"amber_broth": preload("res://game/art/v23/dishes/amber_broth.png"),
	"magma_steak": preload("res://game/art/v23/dishes/magma_steak.png"),
	"volt_noodles": preload("res://game/art/v23/dishes/volt_noodles.png"),
	"starlight_souffle": preload("res://game/art/v23/dishes/starlight_souffle.png"),
	"abyssal_banquet": preload("res://game/art/v23/dishes/abyssal_banquet.png"),
}
const ICON_ALIASES := {
	"credits": "coin", "bag": "pack", "sword": "blade", "health": "heart",
	"cup": "achievement", "settings": "options", "wrench": "repair",
	"bowl": "dinner", "shop": "stove", "quest": "journal", "clue": "signal",
}


static func _icon_sheet() -> Texture2D:
	if _icons_sheet != null:
		return _icons_sheet
	if Vector2i(ICONS_HD.get_size()) == IconAtlas.SIZE:
		_icons_sheet = ICONS_HD
	else:
		var img := Image.new()
		if img.load("res://game/art/cast/icons_hd.png") == OK and img.get_size() == IconAtlas.SIZE:
			_icons_sheet = ImageTexture.create_from_image(img)
		else:
			_icons_sheet = ICONS_HD
	return _icons_sheet


static func item(c: CanvasItem, p: Vector2, id: String, size: float = 1.0, tint: Color = Color.WHITE) -> void:
	if V23_DISHES.has(id):
		var span := Vector2.ONE * (14.5 * size)
		var origin := (p - span * 0.5).round()
		c.draw_texture_rect(V23_DISHES[id], Rect2(origin, span), false, tint)
		return
	if id in Weapons.TOOLS or id in Weapons.MODULES:
		Weapons.icon(c,p,id,size*12.0)
		return
	var key: String = ICON_ALIASES.get(id, id)
	if not Rig.Icons.DATA.has(key):
		key = "star"
	if IconAtlas.REGIONS.has(key):
		var span := Vector2.ONE * (12.0 * size)
		var origin := (p - span * 0.5).round()
		c.draw_texture_rect_region(_icon_sheet(), Rect2(origin, span), IconAtlas.REGIONS[key], tint)
		return
	var r := Rig.new(c, p, 1, size)
	r.sprite(key, Vector2(-6, -6))
	r.finish()


static func guest(c: CanvasItem, p: Vector2, t: float, kind: String, facing: int = 1, action: String = "idle", size: float = 1.0, settle := 0.0) -> void:
	var r := Rig.new(c, p, facing, size)
	# The diner atlas is articulated at 4x density. Preserve subpixel steps
	# across the ramp instead of snapping the whole rig to a projected grid.
	r.basis.origin = p
	Guests.pose(r, t, kind, action, settle)
	r.finish()


static func beast(c: CanvasItem, p: Vector2, t: float, kind: String, facing: int = 1, action: String = "idle", size: float = 1.0) -> void:
	var r := Rig.new(c, p, facing, size)
	Beasts.pose(r, t, kind, action)
	r.finish()


static func chef(c: CanvasItem, p: Vector2, t: float, facing: int = 1, action: String = "idle", gear: String = "drill", size: float = 1.0, aim: float = 0.0, clip_phase: float = -1.0) -> void:
	Robot.draw(c, p, t, facing, action, gear, size, aim, Robot.current_look(c), -1.0, clip_phase)
