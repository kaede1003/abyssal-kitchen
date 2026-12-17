extends RefCounted
## Faded ink on a receipt and a short remark from the guest at the counter.
const UI = preload("res://game/ui/ui.gd")
const Art = preload("res://game/food/counter.gd")


class Stamp extends Control:
	func _draw() -> void:
		for y in [2, size.y - 3]:
			Art.tile(self, 5, y, size.x - 10, 2, Color(Art.OXIDE, .79))
			Art.tile(self, 19, y, 2, 2, Art.PAPER)
		Art.dot(self, Vector2(3, size.y*.5), Art.OXIDE, 3)
		Art.dot(self, Vector2(size.x-5, size.y*.5), Art.OXIDE, 3)


class Bubble extends Control:
	func _draw() -> void:
		var mid := size.x * .5
		Art.glow(self, size*.5, size*.77, Color("160e27a3"))
		Art.rounded(self,Rect2(0,3,size.x,size.y),Color("160e2744"),17)
		Art.rounded(self,Rect2(Vector2.ZERO,size),Art.PAPER,17)
		draw_colored_polygon(PackedVector2Array([
			Vector2(mid-10,size.y-1),Vector2(mid+9,size.y-1),Vector2(mid-1,size.y+9)
		]),Art.PAPER)


static func stamp(parent: Control, title: String, area: Rect2) -> void:
	var seal := Stamp.new()
	UI.place(parent, seal, area)
	seal.pivot_offset = seal.size * .5
	seal.rotation = -.10
	UI.label(seal, title, Rect2(Vector2.ZERO, area.size), 20, Art.OXIDE, UI.CENTER)


static func bubble(parent: Control, words: String, x: float) -> Control:
	var line := Bubble.new()
	var w := roundi(UI.FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 38)
	UI.place(parent,line,Rect2(x - floori(w*.5),214,w,44))
	UI.label(line,words,Rect2(Vector2.ZERO,line.size),21,Art.PRINT,UI.CENTER)
	return line
