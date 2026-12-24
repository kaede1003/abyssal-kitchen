extends RefCounted
## Both buttons have fixed bounds. The dock only moves when another row
## of equipment is shown and folds away during an encounter.
const Dial = preload("res://game/world/dive_instruments.gd")
const Art = preload("res://game/field/artwork.gd")
const UI = preload("res://game/ui/ui.gd")
const PIXELS := [
	"         ff   ",
	"      afffg   ",
	"    aagggb b  ",
	"   afffgbbbba ",
	"  afggbbccgba ",
	" affgbaaffgb  ",
	" afgbaffgbba  ",
	"afgbafgbabga  ",
	"afgbagbbbga   ",
	" bgbaaggga    ",
	"  bffgggbbb   ",
	"  abbbcgffgb  ",
	"   acffgabbba ",
	"    ffa       ",
]
const GLASS := {"a":Color("268492"), "f":Color("fff6ba"), "g":Color("f2af57"),
	"b":Color("925343"), "c":Color("7df4e9")}


static func title_lines(label: String) -> PackedStringArray:
	var title := L10n.t(label)
	var lines := PackedStringArray([title])
	if UI.FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x <= 117:return lines
	# Balance long translated names over two lines while keeping the
	# portrait and the hotkey clear of the text.
	var best := INF
	for i in title.length():
		if title[i] != " ":continue
		var a := title.left(i)
		var b := title.substr(i+1)
		var width := maxf(UI.FONT.get_string_size(a,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x,
			UI.FONT.get_string_size(b,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x)
		if width<best:
			lines=PackedStringArray([a,b])
			best=width
	return lines


static func paint(c: CanvasItem, p: Vector2, item, focus: String) -> void:
	var n: int = item.count()
	for i in 2:
		var box := Rect2(p + Vector2(81*i,0),Vector2(204 if i else 79,46))
		var hot := focus == ("conch_target" if i else "conch")
		Dial.cut(c, box, Color("b06012") if hot else Color("7d5830"), 9)
		Dial.cut(c, box.grow(-2), Color("f8eccbf5") if hot else Color("f4e6c7ee"), 8)
	for y in PIXELS.size():
		for x in PIXELS[y].length():
			var ch: String = PIXELS[y][x]
			if ch != " ":
				c.draw_rect(Rect2(p+Vector2(6+2*x,9+2*y),Vector2(2,2)),GLASS[ch] if n else Color("9c8668"))
	Dial.readout(c,p+Vector2(50,24),str(n),21,Color("2b1b0e") if n else Color("8a7054"))
	Dial.readout(c,p+Vector2(68,12),"4",12,Color("61482f"))
	var id := "B%03d" % int(Game.s.get("tide_target",1))
	var icon := Art.texture(id)
	if icon:
		var size := icon.get_size()
		size *= minf(45./size.x,39./size.y)
		c.draw_texture_rect(icon,Rect2((p+Vector2(109,23)-size*.5).round(),size.round()),false)
	var lines := title_lines(item.selection())
	var px := 17 if lines.size()==1 else 13
	for line in lines:px=mini(px,L10n.fit(UI.FONT,line,117,px,10))
	for i in lines.size():
		Dial.readout(c,p+Vector2(189,23 if lines.size()==1 else 15+16*i),lines[i],px,Color("2b1b0e"))
	Dial.readout(c,p+Vector2(272,12),"5",12,Color("61482f"))
	c.draw_polyline(PackedVector2Array([p+Vector2(261,20),p+Vector2(266,25),p+Vector2(261,30)]),Color("9a520d"),2.)
