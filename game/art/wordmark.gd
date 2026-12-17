extends Control
## Letterpress title. The face is set four times at stepped offsets to
## catch the same light and coral underside as the restaurant hull.
const Face=preload("res://game/assets/fonts/ArkPixel12.ttf")

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(556,160)

func _draw() -> void:
	var baseline:=Vector2(0,120)
	var layers:=[
		[0,16,24,"11162e"],[0,8,23,"11162e"],[0,0,22,"11162e"],
		[0,14,15,"8c3446"],[0,10,12,"e35435"],[0,6,11,"ff963c"],
		[0,1,10,"ffd178"],[0,0,6,"fff5cd"]
	]
	for layer in layers:
		for i in range(4):
			var p:=baseline+Vector2(i*140+layer[0],[0,-5,0,4][i]+layer[1])
			var letter: String="深渊厨房"[i]
			draw_string_outline(Face,p,letter,0,-1,132,layer[2],Color(layer[3]))
	for i in range(4):
		var p:=baseline+Vector2(i*140,[0,-5,0,4][i])
		draw_string(Face,p,"深渊厨房"[i],0,-1,132,Color("fff1bb"))
	for p in [Vector2(-16,98),Vector2(395,-12),Vector2(564,49)]:
		draw_rect(Rect2(p-Vector2(9,3),Vector2(18,6)),Color("ffe078"))
		draw_rect(Rect2(p-Vector2(3,11),Vector2(6,22)),Color("ffe078"))
		draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),Color.WHITE)
