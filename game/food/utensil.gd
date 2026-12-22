extends Control
## The main control sits on a low, warm pool of light. Secondary controls
## share a backplate and retain independent mouse and tooltip regions.
const UI = preload("res://game/ui/ui.gd")
const Art = preload("res://game/food/counter.gd")
var kind: String
var button: Button
var caption: Label
var figure: Control
var on := false


func make(parent: Control, id: String, title: String, area: Rect2, callback: Callable, description: String = "") -> Control:
	kind = id
	UI.place(parent,self,area)
	button = UI.button(self,"",Rect2(Vector2.ZERO,size),callback,"bare")
	if not description.is_empty():
		UI.tip(button,description)
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	button.button_down.connect(queue_redraw)
	button.button_up.connect(queue_redraw)
	button.accessibility_name = title if not title.is_empty() else description.get_slice(" ",0)
	match kind:
		"open","serve","close":
			caption = Art.soft(UI.label(self,title,Rect2(104,11,112,64),31,Art.MILK,UI.CENTER))
			var symbol: String = {"open":"bell", "serve":"dinner", "close":"sun"}[id]
			figure = UI.icon(self,symbol,Vector2(65,43),5.05)
		"policy":
			caption = Art.soft(UI.label(self,title,Rect2(87,0,145,55),23,Art.MILK,UI.CENTER))
		"tea","speed":
			caption = Art.soft(UI.label(self,title,Rect2(52,0,65,55),25,Art.MILK,UI.CENTER))
		"help":
			figure = UI.icon(self,"journal",Vector2(24,24),2.95)
	return self


func update(title: String, inactive: bool, lit: bool = false) -> void:
	var changed := button.disabled != inactive or on != lit
	button.disabled = inactive
	button.mouse_default_cursor_shape = CURSOR_ARROW if inactive else CURSOR_POINTING_HAND
	on = lit
	if caption:
		caption.text = title
		caption.modulate = Color("b4aaba") if inactive else Color.WHITE
	if figure:
		figure.modulate = Color("8e8491") if inactive else Color.WHITE
	if changed:
		queue_redraw()


func _tea(hover: bool) -> void:
	var y := -2 if hover else 1
	var glaze := Art.DIM if button.disabled else Art.GLASS
	Art.rounded(self,Rect2(36,y+20,15,15),glaze,6)
	Art.rounded(self,Rect2(36,y+23,11,9),Art.BLACK,5)
	Art.rounded(self,Rect2(9,y+15,33,26),glaze,7)
	Art.rounded(self,Rect2(12,y+17,27,6),Art.COPPER,3)
	Art.tile(self,16,y+17,18,2,Art.BRIGHT)
	Art.tile(self,14,y+24,3,8,Art.MILK)
	Art.rounded(self,Rect2(6,y+41,40,3),Art.MILK,2)
	if not button.disabled:
		for x in [20,30]:
			Art.tile(self,x,y+8,3,4,Art.MILK)
			Art.tile(self,x+2,y+3,3,5,Art.MILK)


func _draw() -> void:
	var hover := button.is_hovered() and not button.disabled
	var bright := Art.BRIGHT if hover else Art.MILK
	if hover:
		Art.glow(self,size*.5,size*.74,Color("ffc6733d"))
	match kind:
		"open","serve","close":
			var active := not button.disabled
			var lift := 3 if button.button_pressed else -3 if hover else 0
			if active:
				var tint := Color("ffc5516e") if hover else Color("ffa84240")
				Art.glow(self,Vector2(119,45),Vector2(152,72),tint)
				Art.dot(self,Vector2(40,18+lift),Art.BRIGHT,3)
			var half := 92 if hover else 78
			var stripe := Art.BRIGHT if active else Color("8a7580")
			Art.rounded(self,Rect2(123-half,81+lift,half*2,4),stripe,2)
			figure.position.y = 43 + lift - figure.size.y * .5
			caption.position.y = 11 + lift
			caption.self_modulate = bright
		"policy":
			var tone := Art.GLASS if on else Color("af8990")
			Art.rounded(self,Rect2(21,14,58,27),Color(tone,.36),14)
			Art.rounded(self,Rect2(54 if on else 23,16,23,23),tone,12)
			caption.self_modulate = bright
		"tea":
			_tea(hover)
			caption.self_modulate = bright
		"speed":
			for x in [11,29]:
				var points := PackedVector2Array([Vector2(x,16),Vector2(x+13,28),Vector2(x,40)])
				draw_polyline(points,Art.GLASS if on else Art.BRIGHT,5,true)
			caption.self_modulate = Art.GLASS if on else bright
		"help":
			figure.modulate = bright
			figure.position.y = 4 if hover else 6
		"pause":
			var c := size * 0.5
			var r_out := 11.5
			var r_in := 8.2
			for i in 8:
				var a := float(i) * TAU / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * (r_in - 0.5), c + Vector2(cos(a), sin(a)) * r_out, bright, 3.2, true)
			draw_arc(c, r_in, 0.0, TAU, 24, bright, 2.8, true)
			draw_circle(c, 3.4, Color("0a1728"))
			draw_arc(c, 3.4, 0.0, TAU, 16, bright, 1.4, true)
