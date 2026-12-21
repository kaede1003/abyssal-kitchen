extends Control
## Letterpress title. The face is set multiple times at stepped offsets to
## catch the same light and coral underside as the restaurant hull.
const Face=preload("res://game/assets/fonts/ArkPixel12.ttf")
const UI=preload("res://game/ui/ui.gd")

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(556,160)
	if not L10n.changed.is_connected(_on_locale):
		L10n.changed.connect(_on_locale)

func _exit_tree() -> void:
	if L10n.changed.is_connected(_on_locale):
		L10n.changed.disconnect(_on_locale)

func _on_locale(_code:String) -> void:
	queue_redraw()

func _sparkle(p:Vector2) -> void:
	draw_rect(Rect2(p-Vector2(9,3),Vector2(18,6)),Color("ffe078"))
	draw_rect(Rect2(p-Vector2(3,11),Vector2(6,22)),Color("ffe078"))
	draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),Color.WHITE)

func _draw() -> void:
	var text:=L10n.t("深渊厨房")
	var layers:=[
		[0,16,24,"11162e"],[0,8,23,"11162e"],[0,0,22,"11162e"],
		[0,14,15,"8c3446"],[0,10,12,"e35435"],[0,6,11,"ff963c"],
		[0,1,10,"ffd178"],[0,0,6,"fff5cd"]
	]
	if L10n.current in ["zh_CN","zh_TW"] and text.length()==4:
		var baseline:=Vector2(0,120)
		for layer in layers:
			for i in range(4):
				var p:=baseline+Vector2(i*140+layer[0],[0,-5,0,4][i]+layer[1])
				draw_string_outline(Face,p,text[i],0,-1,132,layer[2],Color(layer[3]))
		for i in range(4):
			var p:=baseline+Vector2(i*140,[0,-5,0,4][i])
			draw_string(Face,p,text[i],0,-1,132,Color("fff1bb"))
		for p in [Vector2(-16,98),Vector2(395,-12),Vector2(564,49)]:
			_sparkle(p)
		return
	var font:Font=Face if L10n.current in ["ja","en","fr","de","es","pt_BR"] else UI.FONT
	var px:=L10n.fit(font,text,530.0,92,42)
	var w:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var s:=clampf(float(px)/132.0,0.52,1.0)
	var origin:=Vector2(roundf((556.0-w)*0.5),114.0)
	for layer in layers:
		var p:=origin+Vector2(layer[0]*s,layer[1]*s)
		draw_string_outline(font,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,maxi(2,roundi(layer[2]*s)),Color(layer[3]))
	draw_string(font,origin,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("fff1bb"))
	for p in [Vector2(origin.x-18.0,92.0),Vector2(clampf(origin.x+w*0.72,40.0,535.0),14.0),Vector2(minf(564.0,origin.x+w+14.0),58.0)]:
		_sparkle(p)
