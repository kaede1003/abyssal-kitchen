extends RefCounted
## A rubber stamp on the till slip and transient speech over the speaker.
const UI = preload("res://game/ui/ui.gd")
const Art = preload("res://game/food/counter.gd")


class Stamp extends Control:
	func _draw() -> void:
		var border := Rect2(Vector2.ZERO, size)
		draw_rect(border, Art.OXIDE, false, 3)
		draw_rect(border.grow(-5), Art.OXIDE, false, 1)
		for i in range(8):
			Art.tile(self, posmod(23 * i + 7, int(size.x)), 0 if i % 2 else size.y - 1, 2, 2, Art.PAPER)


class Bubble extends Control:
	func _draw() -> void:
		var points := Rect2(Vector2.ZERO, size)
		var mid := size.x / 2
		Art.cut(self, points.grow(3), Art.BLACK, 10)
		Art.cut(self, points, Art.MILK, 8)
		for i in range(5):
			Art.tile(self, mid - 11 + i * 2, size.y + i * 2, 22 - i * 4, 5, Art.BLACK)
		for i in range(5):
			Art.tile(self, mid - 9 + i * 2, size.y - 2 + i * 2, 18 - i * 4, 4, Art.MILK)


static func stamp(parent: Control, title: String, area: Rect2) -> void:
	var seal := Stamp.new()
	UI.place(parent, seal, area)
	seal.pivot_offset = seal.size * 0.5
	seal.rotation = -0.14
	UI.label(seal, title, Rect2(Vector2.ZERO, area.size), 19, Art.OXIDE, UI.CENTER)


static func bubble(parent: Control, words: String, x: float) -> Control:
	var line := Bubble.new()
	var w := roundi(UI.FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 36)
	UI.place(parent, line, Rect2(x - floori(w * 0.5), 215, w, 44))
	UI.label(line, words, Rect2(Vector2.ZERO, line.size), 19, Art.PRINT, UI.CENTER)
	return line
